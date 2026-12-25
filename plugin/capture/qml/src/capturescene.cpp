// Mainteneur : tom-jm69 (https://github.com/tom-jm69)

#include "capturescene.h"

#include <QtGui/QOpenGLContext>
#include <QtGui/QOpenGLFunctions>
#include <QtQuick/QQuickWindow>
#include <QtQuick/QSGSimpleTextureNode>
#include <QtQuick/QSGTexture>
#include <QtCore/QMetaObject>

#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <poll.h>
#include <sys/eventfd.h>
#include <unistd.h>
#include <vector>
#include <wayland-client.h>

#include "lickintosh-capture-v1-client-protocol.h"

namespace {
const uint64_t kModInvalid = 0x00ffffffffffffffULL;

PFNEGLCREATEIMAGEKHRPROC pCreateImage = nullptr;
PFNEGLDESTROYIMAGEKHRPROC pDestroyImage = nullptr;
PFNGLEGLIMAGETARGETTEXTURE2DOESPROC pImageTarget = nullptr;

bool loadEgl()
{
    if (pCreateImage)
        return true;
    pCreateImage = reinterpret_cast<PFNEGLCREATEIMAGEKHRPROC>(eglGetProcAddress("eglCreateImageKHR"));
    pDestroyImage = reinterpret_cast<PFNEGLDESTROYIMAGEKHRPROC>(eglGetProcAddress("eglDestroyImageKHR"));
    pImageTarget = reinterpret_cast<PFNGLEGLIMAGETARGETTEXTURE2DOESPROC>(eglGetProcAddress("glEGLImageTargetTexture2DOES"));
    return pCreateImage && pDestroyImage && pImageTarget;
}

// GL imports (texture + EGLImage) of items removed from their window: releaseResources() runs on the
// GUI thread with no current context, so they are freed at the next updatePaintNode in the same context.
struct PendingGl {
    QOpenGLContext *ctx;
    unsigned tex;
    void *image;
};
std::mutex g_pendingMx;
std::vector<PendingGl> g_pending;

void drainPending(QOpenGLContext *ctx)
{
    std::lock_guard<std::mutex> l(g_pendingMx);
    for (auto it = g_pending.begin(); it != g_pending.end();) {
        if (it->ctx != ctx) {
            ++it;
            continue;
        }
        if (it->tex)
            ctx->functions()->glDeleteTextures(1, &it->tex);
        if (it->image && pDestroyImage)
            pDestroyImage(eglGetCurrentDisplay(), static_cast<EGLImageKHR>(it->image));
        it = g_pending.erase(it);
    }
}

struct Reg {
    lickintosh_capture_manager_v1 *mgr = nullptr;
};

void regGlobal(void *data, wl_registry *reg, uint32_t name, const char *iface, uint32_t)
{
    if (strcmp(iface, lickintosh_capture_manager_v1_interface.name) == 0)
        static_cast<Reg *>(data)->mgr = static_cast<lickintosh_capture_manager_v1 *>(
            wl_registry_bind(reg, name, &lickintosh_capture_manager_v1_interface, 1));
}
void regRemove(void *, wl_registry *, uint32_t) {}
const wl_registry_listener kRegListener = {regGlobal, regRemove};
} // namespace

CaptureScene::CaptureScene(QQuickItem *parent) : QQuickItem(parent)
{
    setFlag(ItemHasContents, true);
    m_wake = eventfd(0, EFD_CLOEXEC | EFD_NONBLOCK);
}

CaptureScene::~CaptureScene()
{
    stop();
    if (m_wake >= 0)
        close(m_wake);
}

void CaptureScene::setOutput(const QString &v)
{
    if (v == m_output)
        return;
    m_output = v;
    emit outputChanged();
    restart();
}
void CaptureScene::setLevel(const QString &v)
{
    if (v == m_level)
        return;
    m_level = v;
    emit levelChanged();
    restart();
}
void CaptureScene::setActive(bool v)
{
    if (v == m_active)
        return;
    m_active = v;
    emit activeChanged();
    restart();
}
void CaptureScene::setAvailable(bool v)
{
    if (v == m_available)
        return;
    m_available = v;
    emit availableChanged();
}
void CaptureScene::setError(const QString &e)
{
    if (e == m_error)
        return;
    m_error = e;
    emit errorChanged();
}

void CaptureScene::restart()
{
    stop();
    setAvailable(false);
    if (!m_active || m_output.isEmpty())
        return;
    setError({});
    m_quit = false;
    m_thread = std::thread([this] { loop(); });
}

void CaptureScene::stop()
{
    if (!m_thread.joinable())
        return;
    m_quit = true;
    uint64_t one = 1;
    (void)!write(m_wake, &one, sizeof one);
    m_thread.join();
    std::lock_guard<std::mutex> l(m_mx);
    for (auto &b : m_buf) {
        if (b.fd >= 0)
            close(b.fd);
        b.fd = -1;
        b.gen = 0;
    }
    m_gen++;
    m_latest = m_current = -1;
    m_releaseMask = 0;
    m_resetPending = true;
}

// ---- thread Wayland -------------------------------------------------------

void CaptureScene::onReset(void *d, lickintosh_capture_scene_v1 *)
{
    auto *s = static_cast<CaptureScene *>(d);
    std::lock_guard<std::mutex> l(s->m_mx);
    for (auto &b : s->m_buf) {
        if (b.fd >= 0)
            close(b.fd);
        b.fd = -1;
    }
    s->m_gen++;
    s->m_latest = s->m_current = -1;
    s->m_releaseMask = 0;
    s->m_resetPending = true;
}

void CaptureScene::onBuffer(void *d, lickintosh_capture_scene_v1 *, uint32_t idx, int32_t fd, uint32_t w, uint32_t h,
                         uint32_t stride, uint32_t offset, uint32_t format, uint32_t modHi, uint32_t modLo,
                         uint32_t flags)
{
    auto *s = static_cast<CaptureScene *>(d);
    if (idx >= uint32_t(kMaxBufs)) {
        close(fd);
        return;
    }
    std::lock_guard<std::mutex> l(s->m_mx);
    Buf &b = s->m_buf[idx];
    if (b.fd >= 0)
        close(b.fd);
    b.fd = fd;
    b.w = w;
    b.h = h;
    b.stride = stride;
    b.offset = offset;
    b.format = format;
    b.flags = flags;
    b.modifier = (uint64_t(modHi) << 32) | modLo;
    b.gen = ++s->m_gen;
}

void CaptureScene::onFrame(void *d, lickintosh_capture_scene_v1 *, uint32_t idx, uint32_t, uint32_t, uint32_t, uint32_t)
{
    auto *s = static_cast<CaptureScene *>(d);
    if (idx >= uint32_t(kMaxBufs))
        return;
    {
        std::lock_guard<std::mutex> l(s->m_mx);
        if (s->m_latest >= 0 && s->m_latest != int(idx))
            s->m_releaseMask |= 1u << s->m_latest; // image jamais affichée : rendre le buffer
        s->m_latest = int(idx);
    }
    QMetaObject::invokeMethod(s, [s] {
        s->setError({});
        s->setAvailable(true);
        s->m_frames++;
        emit s->framesChanged();
        s->update();
    }, Qt::QueuedConnection);
}

void CaptureScene::onFailed(void *d, lickintosh_capture_scene_v1 *, uint32_t reason)
{
    auto *s = static_cast<CaptureScene *>(d);
    static const char *names[] = {"unsupported", "output_removed", "plugin_unloaded", "gpu_error"};
    s->m_failed = true;
    s->m_failMsg = QStringLiteral("failed: %1").arg(reason < 4 ? names[reason] : "?");
}

// Reconnexion automatique : plugin absent au démarrage, déchargé puis rechargé, scène terminée.
// Tant que la scène n'est pas disponible, `available` reste faux et `error` dit pourquoi ;
// le client peut donc basculer sur un repli et revenir dès que le plugin est là.
void CaptureScene::loop()
{
    while (!m_quit) {
        m_retryMs = 1000;
        {
            std::lock_guard<std::mutex> l(m_mx);
            for (auto &b : m_buf) {
                if (b.fd >= 0)
                    close(b.fd);
                b.fd = -1;
                b.gen = 0;
            }
            m_gen++;
            m_latest = m_current = -1;
            m_releaseMask = 0;
            m_resetPending = true;
        }
        QMetaObject::invokeMethod(this, [this] { update(); }, Qt::QueuedConnection);
        run();
        if (m_quit)
            break;
        pollfd p = {m_wake, POLLIN, 0};
        poll(&p, 1, m_retryMs);
        if (p.revents & POLLIN) {
            uint64_t v;
            (void)!read(m_wake, &v, sizeof v);
        }
    }
}

void CaptureScene::run()
{
    wl_display *dpy = wl_display_connect(nullptr);
    auto fail = [this](const QString &m) {
        QMetaObject::invokeMethod(this, [this, m] { setAvailable(false); setError(m); }, Qt::QueuedConnection);
    };
    if (!dpy) {
        fail(QStringLiteral("connexion Wayland impossible"));
        return;
    }
    Reg reg;
    wl_registry *registry = wl_display_get_registry(dpy);
    wl_registry_add_listener(registry, &kRegListener, &reg);
    wl_display_roundtrip(dpy);
    if (!reg.mgr) {
        fail(QStringLiteral("plugin lickintosh_capture absent du compositeur"));
        wl_registry_destroy(registry);
        wl_display_disconnect(dpy);
        return;
    }
    static const lickintosh_capture_scene_v1_listener lst = {onReset, onBuffer, onFrame, onFailed};
    uint32_t lvl = m_level == QLatin1String("bottom") ? 0 : m_level == QLatin1String("overlay") ? 2 : 1;
    lickintosh_capture_scene_v1 *scene = lickintosh_capture_manager_v1_get_scene(reg.mgr, m_output.toUtf8().constData(), lvl);
    lickintosh_capture_scene_v1_add_listener(scene, &lst, this);
    m_failed = false;
    wl_display_flush(dpy);

    bool sceneDead = false;
    while (!m_quit) {
        while (wl_display_prepare_read(dpy) != 0)
            wl_display_dispatch_pending(dpy);
        wl_display_flush(dpy);
        pollfd fds[2] = {{wl_display_get_fd(dpy), POLLIN, 0}, {m_wake, POLLIN, 0}};
        poll(fds, 2, -1);
        if (fds[0].revents & POLLIN)
            wl_display_read_events(dpy);
        else
            wl_display_cancel_read(dpy);
        if (fds[1].revents & POLLIN) {
            uint64_t v;
            (void)!read(m_wake, &v, sizeof v);
        }
        if (wl_display_dispatch_pending(dpy) < 0) {
            int err = wl_display_get_error(dpy);
            if (err == EPROTO)
                m_retryMs = 5000;
            fail(err == EPROTO ? QStringLiteral("erreur de protocole (processus non autorisé ?)")
                               : QStringLiteral("connexion Wayland perdue"));
            break;
        }
        if (m_failed && !sceneDead) {
            sceneDead = true;
            fail(m_failMsg);
            break; // loop() retente dans une seconde
        }
        uint32_t mask;
        {
            std::lock_guard<std::mutex> l(m_mx);
            mask = m_releaseMask;
            m_releaseMask = 0;
        }
        if (!sceneDead) {
            for (uint32_t i = 0; i < uint32_t(kMaxBufs); i++)
                if (mask & (1u << i))
                    lickintosh_capture_scene_v1_release(scene, i);
        }
    }
    if (!sceneDead || true)
        lickintosh_capture_scene_v1_destroy(scene);
    lickintosh_capture_manager_v1_destroy(reg.mgr);
    wl_registry_destroy(registry);
    wl_display_flush(dpy);
    wl_display_disconnect(dpy);
}

// ---- thread de rendu ------------------------------------------------------

void CaptureScene::freeGl(Buf &b)
{
    auto *ctx = QOpenGLContext::currentContext();
    if (b.tex && ctx)
        ctx->functions()->glDeleteTextures(1, &b.tex);
    if (b.image && pDestroyImage)
        pDestroyImage(eglGetCurrentDisplay(), static_cast<EGLImageKHR>(b.image));
    b.tex = 0;
    b.image = nullptr;
    b.texGen = ~0u;
}

QSGNode *CaptureScene::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    auto *node = static_cast<QSGSimpleTextureNode *>(old);
    auto *ctx = QOpenGLContext::currentContext();
    if (!ctx || !loadEgl() || !window()) {
        delete node;
        return nullptr;
    }
    drainPending(ctx);
    std::lock_guard<std::mutex> l(m_mx);
    m_glCtx = ctx;
    if (m_resetPending) {
        for (auto &b : m_buf)
            freeGl(b);
        m_resetPending = false;
        delete node;
        node = nullptr;
    }
    int idx = m_latest;
    if (idx >= 0) {
        Buf &b = m_buf[idx];
        if (b.fd >= 0 && b.texGen != b.gen) {
            freeGl(b);
            EGLint attr[32];
            int n = 0;
            auto put = [&](EGLint k, EGLint v) { attr[n++] = k; attr[n++] = v; };
            put(EGL_WIDTH, EGLint(b.w));
            put(EGL_HEIGHT, EGLint(b.h));
            put(EGL_LINUX_DRM_FOURCC_EXT, EGLint(b.format));
            put(EGL_DMA_BUF_PLANE0_FD_EXT, b.fd);
            put(EGL_DMA_BUF_PLANE0_OFFSET_EXT, EGLint(b.offset));
            put(EGL_DMA_BUF_PLANE0_PITCH_EXT, EGLint(b.stride));
            if (b.modifier != kModInvalid) {
                put(EGL_DMA_BUF_PLANE0_MODIFIER_LO_EXT, EGLint(b.modifier & 0xffffffffu));
                put(EGL_DMA_BUF_PLANE0_MODIFIER_HI_EXT, EGLint(b.modifier >> 32));
            }
            attr[n++] = EGL_NONE;
            EGLImageKHR img = pCreateImage(eglGetCurrentDisplay(), EGL_NO_CONTEXT, EGL_LINUX_DMA_BUF_EXT, nullptr, attr);
            if (img == EGL_NO_IMAGE_KHR) {
                qWarning("CaptureScene: eglCreateImageKHR a échoué (0x%x)", eglGetError());
            } else {
                auto *f = ctx->functions();
                GLuint tex = 0;
                f->glGenTextures(1, &tex);
                f->glBindTexture(GL_TEXTURE_2D, tex);
                pImageTarget(GL_TEXTURE_2D, img);
                f->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
                f->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
                f->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
                f->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
                b.image = img;
                b.tex = tex;
                b.texGen = b.gen;
            }
        }
        if (b.tex) {
            if (m_current >= 0 && m_current != idx)
                m_releaseMask |= 1u << m_current;
            if (m_current != idx || !node) {
                m_current = idx;
                auto *tex = QNativeInterface::QSGOpenGLTexture::fromNative(b.tex, window(), QSize(int(b.w), int(b.h)));
                if (!node)
                    node = new QSGSimpleTextureNode;
                node->setOwnsTexture(true);
                node->setTexture(tex);
                node->setTextureCoordinatesTransform((b.flags & 1) ? QSGSimpleTextureNode::MirrorVertically
                                                                    : QSGSimpleTextureNode::NoTransform);
            }
            m_latest = -1;
            uint64_t one = 1;
            if (m_releaseMask)
                (void)!write(m_wake, &one, sizeof one);
        }
    }
    if (node)
        node->setRect(boundingRect());
    return node;
}

void CaptureScene::releaseResources()
{
    // Item removed from its window (hidden popup, inactive Loader, destruction): without this every
    // instance left its dmabuf imports in video memory (~20 MB per buffer at 3440x1440).
    {
        std::lock_guard<std::mutex> l(m_mx);
        std::lock_guard<std::mutex> g(g_pendingMx);
        for (auto &b : m_buf) {
            if (m_glCtx && (b.tex || b.image))
                g_pending.push_back({m_glCtx, b.tex, b.image});
            b.tex = 0;
            b.image = nullptr;
            b.texGen = ~0u;
        }
        if (m_current >= 0) {
            m_releaseMask |= 1u << m_current;
            uint64_t one = 1;
            (void)!write(m_wake, &one, sizeof one);
        }
        m_current = -1;
    }
    QQuickItem::releaseResources();
}
