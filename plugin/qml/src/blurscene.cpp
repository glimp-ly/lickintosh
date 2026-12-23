#include "blurscene.h"

#include <QtCore/QMetaObject>
#include <QtCore/QRunnable>
#include <QtGui/QOpenGLContext>
#include <QtGui/QOpenGLFunctions>
#include <QtQuick/QQuickWindow>
#include <QtQuick/QSGSimpleTextureNode>
#include <QtQuick/QSGTexture>

#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <chrono>
#include <cstring>
#include <poll.h>
#include <string_view>
#include <sys/eventfd.h>
#include <unistd.h>
#include <utility>
#include <vector>
#include <wayland-client.h>

#include "lickintosh-blur-v1-client-protocol.h"

namespace {
const uint64_t kModInvalid = 0x00ffffffffffffffULL;

std::mutex g_eglMx;
PFNEGLCREATEIMAGEKHRPROC pCreateImage = nullptr;
PFNEGLDESTROYIMAGEKHRPROC pDestroyImage = nullptr;
PFNGLEGLIMAGETARGETTEXTURE2DOESPROC pImageTarget = nullptr;

bool loadEgl()
{
    std::lock_guard<std::mutex> l(g_eglMx);
    if (pCreateImage && pDestroyImage && pImageTarget)
        return true;
    pCreateImage = reinterpret_cast<PFNEGLCREATEIMAGEKHRPROC>(eglGetProcAddress("eglCreateImageKHR"));
    pDestroyImage = reinterpret_cast<PFNEGLDESTROYIMAGEKHRPROC>(eglGetProcAddress("eglDestroyImageKHR"));
    pImageTarget = reinterpret_cast<PFNGLEGLIMAGETARGETTEXTURE2DOESPROC>(eglGetProcAddress("glEGLImageTargetTexture2DOES"));
    return pCreateImage && pDestroyImage && pImageTarget;
}

bool hasEglExt(EGLDisplay dpy, std::string_view name)
{
    const char *exts = eglQueryString(dpy, EGL_EXTENSIONS);
    if (!exts)
        return false;
    std::string_view sv(exts);
    size_t pos = 0;
    while (pos < sv.size()) {
        size_t end = sv.find(' ', pos);
        if (end == std::string_view::npos)
            end = sv.size();
        if (sv.substr(pos, end - pos) == name)
            return true;
        pos = end + 1;
    }
    return false;
}

class GlCleanupJob : public QRunnable
{
public:
    GlCleanupJob(std::vector<std::pair<GLuint, void *>> items, EGLDisplay dpy)
        : m_items(std::move(items)), m_dpy(dpy)
    {
        setAutoDelete(true);
    }

    void run() override
    {
        auto *ctx = QOpenGLContext::currentContext();
        EGLDisplay dpy = m_dpy != EGL_NO_DISPLAY ? m_dpy : eglGetCurrentDisplay();
        for (auto &it : m_items) {
            if (it.first && ctx)
                ctx->functions()->glDeleteTextures(1, &it.first);
            if (it.second && pDestroyImage && dpy != EGL_NO_DISPLAY)
                pDestroyImage(dpy, static_cast<EGLImageKHR>(it.second));
        }
    }

private:
    std::vector<std::pair<GLuint, void *>> m_items;
    EGLDisplay m_dpy;
};

struct Reg {
    lickintosh_blur_manager_v1 *mgr = nullptr;
};

void regGlobal(void *data, wl_registry *reg, uint32_t name, const char *iface, uint32_t)
{
    if (strcmp(iface, lickintosh_blur_manager_v1_interface.name) == 0)
        static_cast<Reg *>(data)->mgr = static_cast<lickintosh_blur_manager_v1 *>(
            wl_registry_bind(reg, name, &lickintosh_blur_manager_v1_interface, 1));
}
void regRemove(void *, wl_registry *, uint32_t) {}
const wl_registry_listener kRegListener = {regGlobal, regRemove};
} // namespace

BlurScene::BlurScene(QQuickItem *parent) : QQuickItem(parent)
{
    setFlag(ItemHasContents, true);
    m_wake = eventfd(0, EFD_CLOEXEC | EFD_NONBLOCK);
}

BlurScene::~BlurScene()
{
    updateWindowConnection(nullptr);
    stop();
    std::lock_guard<std::mutex> l(m_mx);
    if (m_wake >= 0) {
        close(m_wake);
        m_wake = -1;
    }
}

void BlurScene::setOutput(const QString &v)
{
    if (v == m_output)
        return;
    stop();
    m_output = v;
    emit outputChanged();
    restart();
}
void BlurScene::setLevel(const QString &v)
{
    if (v == m_level)
        return;
    stop();
    m_level = v;
    emit levelChanged();
    restart();
}
void BlurScene::setActive(bool v)
{
    if (v == m_active)
        return;
    m_active = v;
    emit activeChanged();
    restart();
}
void BlurScene::setAvailable(bool v)
{
    if (v == m_available)
        return;
    m_available = v;
    emit availableChanged();
}
void BlurScene::setError(const QString &e)
{
    if (e == m_error)
        return;
    m_error = e;
    emit errorChanged();
}

void BlurScene::wakeLocked()
{
    if (m_wake >= 0) {
        uint64_t one = 1;
        (void)!write(m_wake, &one, sizeof one);
    }
}

void BlurScene::updateWindowConnection(QQuickWindow *win)
{
    if (m_connectedWindow == win)
        return;
    if (m_afterFrameConn) {
        disconnect(m_afterFrameConn);
        m_afterFrameConn = {};
    }
    m_connectedWindow = win;
    if (win) {
        m_afterFrameConn = connect(win, &QQuickWindow::afterFrameEnd, this, &BlurScene::onAfterFrameEnd, Qt::DirectConnection);
    }
}

void BlurScene::onAfterFrameEnd()
{
    std::lock_guard<std::mutex> l(m_mx);
    if (m_deferredReleaseMask) {
        m_releaseMask |= m_deferredReleaseMask;
        m_deferredReleaseMask = 0;
        wakeLocked();
    }
}

void BlurScene::restart()
{
    stop();
    setAvailable(false);
    if (!m_active || m_output.isEmpty())
        return;
    setError({});
    m_quit = false;
    QString outCopy;
    QString lvlCopy;
    {
        std::lock_guard<std::mutex> l(m_mx);
        outCopy = m_output;
        lvlCopy = m_level;
    }
    m_thread = std::thread([this, outCopy, lvlCopy] { loop(outCopy, lvlCopy); });
}

void BlurScene::stop()
{
    if (!m_thread.joinable())
        return;
    m_quit = true;
    {
        std::lock_guard<std::mutex> l(m_mx);
        wakeLocked();
    }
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
    m_deferredReleaseMask = 0;
    m_releaseMask = 0;
    m_resetPending = true;
}

// ---- thread Wayland -------------------------------------------------------

void BlurScene::onReset(void *d, lickintosh_blur_scene_v1 *)
{
    auto *s = static_cast<BlurScene *>(d);
    std::lock_guard<std::mutex> l(s->m_mx);
    for (auto &b : s->m_buf) {
        if (b.fd >= 0)
            close(b.fd);
        b.fd = -1;
    }
    s->m_gen++;
    s->m_latest = s->m_current = -1;
    s->m_deferredReleaseMask = 0;
    s->m_releaseMask = 0;
    s->m_resetPending = true;
}

void BlurScene::onBuffer(void *d, lickintosh_blur_scene_v1 *, uint32_t idx, int32_t fd, uint32_t w, uint32_t h,
                         uint32_t stride, uint32_t offset, uint32_t format, uint32_t modHi, uint32_t modLo,
                         uint32_t flags)
{
    auto *s = static_cast<BlurScene *>(d);
    if (idx >= uint32_t(kMaxBufs)) {
        if (fd >= 0)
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

void BlurScene::onFrame(void *d, lickintosh_blur_scene_v1 *, uint32_t idx, uint32_t, uint32_t, uint32_t, uint32_t)
{
    auto *s = static_cast<BlurScene *>(d);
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

void BlurScene::onFailed(void *d, lickintosh_blur_scene_v1 *, uint32_t reason)
{
    auto *s = static_cast<BlurScene *>(d);
    static const char *names[] = {"unsupported", "output_removed", "plugin_unloaded", "gpu_error"};
    s->m_failed = true;
    s->m_failMsg = QStringLiteral("failed: %1").arg(reason < 4 ? names[reason] : "?");
}

// Reconnexion automatique : plugin absent au démarrage, déchargé puis rechargé, scène terminée.
// Tant que la scène n'est pas disponible, `available` reste faux et `error` dit pourquoi ;
// le client peut donc basculer sur un repli et revenir dès que le plugin est là.
void BlurScene::loop(QString output, QString level)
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
            m_deferredReleaseMask = 0;
            m_releaseMask = 0;
            m_resetPending = true;
        }
        QMetaObject::invokeMethod(this, [this] { update(); }, Qt::QueuedConnection);
        run(output, level);
        if (m_quit)
            break;
        if (m_wake >= 0) {
            pollfd p = {m_wake, POLLIN, 0};
            poll(&p, 1, m_retryMs);
            if (p.revents & POLLIN) {
                uint64_t v;
                (void)!read(m_wake, &v, sizeof v);
            }
        } else {
            int slept = 0;
            while (!m_quit && slept < m_retryMs) {
                std::this_thread::sleep_for(std::chrono::milliseconds(50));
                slept += 50;
            }
        }
    }
}

void BlurScene::run(const QString &output, const QString &level)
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
    if (!registry) {
        fail(QStringLiteral("registre Wayland indisponible"));
        wl_display_disconnect(dpy);
        return;
    }
    wl_registry_add_listener(registry, &kRegListener, &reg);
    wl_display_roundtrip(dpy);
    if (!reg.mgr) {
        fail(QStringLiteral("plugin lickintosh_blur absent du compositeur"));
        wl_registry_destroy(registry);
        wl_display_disconnect(dpy);
        return;
    }
    static const lickintosh_blur_scene_v1_listener lst = {onReset, onBuffer, onFrame, onFailed};
    uint32_t lvl = level == QLatin1String("bottom") ? 0 : level == QLatin1String("overlay") ? 2 : 1;
    const QByteArray outUtf8 = output.toUtf8();
    lickintosh_blur_scene_v1 *scene = lickintosh_blur_manager_v1_get_scene(reg.mgr, outUtf8.constData(), lvl);
    if (!scene) {
        fail(QStringLiteral("création du flux de scène impossible"));
        lickintosh_blur_manager_v1_destroy(reg.mgr);
        wl_registry_destroy(registry);
        wl_display_disconnect(dpy);
        return;
    }
    lickintosh_blur_scene_v1_add_listener(scene, &lst, this);
    m_failed = false;
    wl_display_flush(dpy);

    while (!m_quit) {
        while (wl_display_prepare_read(dpy) != 0)
            wl_display_dispatch_pending(dpy);
        wl_display_flush(dpy);
        pollfd fds[2] = {{wl_display_get_fd(dpy), POLLIN, 0}, {m_wake, POLLIN, 0}};
        nfds_t nfds = m_wake >= 0 ? 2 : 1;
        int pr = poll(fds, nfds, m_wake >= 0 ? -1 : 100);
        if (pr < 0) {
            wl_display_cancel_read(dpy);
            if (errno == EINTR)
                continue;
            fail(QStringLiteral("erreur poll Wayland"));
            break;
        }
        if (fds[0].revents & (POLLERR | POLLHUP | POLLNVAL)) {
            wl_display_cancel_read(dpy);
            fail(QStringLiteral("connexion Wayland fermée"));
            break;
        }
        if (fds[0].revents & POLLIN)
            wl_display_read_events(dpy);
        else
            wl_display_cancel_read(dpy);
        if (nfds == 2 && (fds[1].revents & POLLIN)) {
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
        if (m_failed) {
            fail(m_failMsg);
            break; // loop() retente dans une seconde
        }
        uint32_t mask;
        {
            std::lock_guard<std::mutex> l(m_mx);
            mask = m_releaseMask;
            m_releaseMask = 0;
        }
        for (uint32_t i = 0; i < uint32_t(kMaxBufs); i++)
            if (mask & (1u << i))
                lickintosh_blur_scene_v1_release(scene, i);
    }
    lickintosh_blur_scene_v1_destroy(scene);
    lickintosh_blur_manager_v1_destroy(reg.mgr);
    wl_registry_destroy(registry);
    wl_display_flush(dpy);
    wl_display_disconnect(dpy);
}

// ---- thread de rendu ------------------------------------------------------

void BlurScene::freeGl(Buf &b)
{
    auto *ctx = QOpenGLContext::currentContext();
    EGLDisplay dpy = eglGetCurrentDisplay();
    if (b.tex && ctx)
        ctx->functions()->glDeleteTextures(1, &b.tex);
    if (b.image && pDestroyImage && dpy != EGL_NO_DISPLAY)
        pDestroyImage(dpy, static_cast<EGLImageKHR>(b.image));
    b.tex = 0;
    b.image = nullptr;
    b.texGen = ~0u;
}

QSGNode *BlurScene::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    auto *node = static_cast<QSGSimpleTextureNode *>(old);
    auto *ctx = QOpenGLContext::currentContext();
    if (!ctx) {
        QMetaObject::invokeMethod(this, [this] {
            setError(QStringLiteral("backend OpenGL requis (QSG_RHI_BACKEND=opengl)"));
        }, Qt::QueuedConnection);
        delete node;
        return nullptr;
    }
    if (!loadEgl() || !window()) {
        delete node;
        return nullptr;
    }
    updateWindowConnection(window());

    EGLDisplay dpy = eglGetCurrentDisplay();
    if (dpy == EGL_NO_DISPLAY) {
        delete node;
        return nullptr;
    }

    auto *f = ctx->functions();
    GLint prevActive = GL_TEXTURE0;
    GLint prevTex = 0;
    bool glSaved = false;
    auto saveGl = [&] {
        if (glSaved)
            return;
        f->glGetIntegerv(GL_ACTIVE_TEXTURE, &prevActive);
        f->glActiveTexture(GL_TEXTURE0);
        f->glGetIntegerv(GL_TEXTURE_BINDING_2D, &prevTex);
        glSaved = true;
    };
    auto restoreGl = [&] {
        if (!glSaved)
            return;
        f->glBindTexture(GL_TEXTURE_2D, GLuint(prevTex));
        f->glActiveTexture(GLenum(prevActive));
        glSaved = false;
    };

    std::lock_guard<std::mutex> l(m_mx);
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
        bool recreated = false;
        bool failed = false;
        if (b.fd >= 0 && b.texGen != b.gen) {
            freeGl(b);
            recreated = true;
            EGLint attr[32];
            int n = 0;
            auto put = [&](EGLint k, EGLint v) { attr[n++] = k; attr[n++] = v; };
            put(EGL_WIDTH, EGLint(b.w));
            put(EGL_HEIGHT, EGLint(b.h));
            put(EGL_LINUX_DRM_FOURCC_EXT, EGLint(b.format));
            put(EGL_DMA_BUF_PLANE0_FD_EXT, b.fd);
            put(EGL_DMA_BUF_PLANE0_OFFSET_EXT, EGLint(b.offset));
            put(EGL_DMA_BUF_PLANE0_PITCH_EXT, EGLint(b.stride));
            if (b.modifier != kModInvalid && hasEglExt(dpy, "EGL_EXT_image_dma_buf_import_modifiers")) {
                put(EGL_DMA_BUF_PLANE0_MODIFIER_LO_EXT, EGLint(b.modifier & 0xffffffffu));
                put(EGL_DMA_BUF_PLANE0_MODIFIER_HI_EXT, EGLint(b.modifier >> 32));
            }
            attr[n++] = EGL_NONE;
            EGLImageKHR img = pCreateImage(dpy, EGL_NO_CONTEXT, EGL_LINUX_DMA_BUF_EXT, nullptr, attr);
            if (img == EGL_NO_IMAGE_KHR) {
                qWarning("BlurScene: eglCreateImageKHR a échoué (0x%x)", eglGetError());
                failed = true;
            } else {
                saveGl();
                while (f->glGetError() != GL_NO_ERROR) {}
                GLuint tex = 0;
                f->glGenTextures(1, &tex);
                f->glBindTexture(GL_TEXTURE_2D, tex);
                pImageTarget(GL_TEXTURE_2D, img);
                const GLenum targetErr = f->glGetError();
                if (targetErr != GL_NO_ERROR) {
                    qWarning("BlurScene: glEGLImageTargetTexture2DOES a échoué (0x%x)", targetErr);
                    f->glDeleteTextures(1, &tex);
                    pDestroyImage(dpy, img);
                    restoreGl();
                    failed = true;
                } else {
                    f->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
                    f->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
                    f->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
                    f->glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
                    restoreGl();
                    b.image = img;
                    b.tex = tex;
                    b.texGen = b.gen;
                }
            }
        }
        if (failed) {
            if (m_current >= 0 && m_current != idx)
                m_deferredReleaseMask |= 1u << m_current;
            delete node;
            node = nullptr;
            m_current = -1;
            m_releaseMask |= 1u << idx;
            m_latest = -1;
            wakeLocked();
        } else if (b.tex) {
            if (m_current >= 0 && m_current != idx)
                m_deferredReleaseMask |= 1u << m_current;
            if (m_current != idx || !node || recreated) {
                auto *tex = QNativeInterface::QSGOpenGLTexture::fromNative(
                    b.tex, window(), QSize(int(b.w), int(b.h)), QQuickWindow::TextureIsOpaque);
                if (!tex) {
                    if (m_current >= 0 && m_current != idx)
                        m_deferredReleaseMask |= 1u << m_current;
                    delete node;
                    node = nullptr;
                    m_current = -1;
                    m_releaseMask |= 1u << idx;
                    m_latest = -1;
                    wakeLocked();
                } else {
                    m_current = idx;
                    if (!node)
                        node = new QSGSimpleTextureNode;
                    node->setOwnsTexture(true);
                    node->setFiltering(QSGTexture::Linear);
                    node->setTexture(tex);
                    node->setTextureCoordinatesTransform((b.flags & 1) ? QSGSimpleTextureNode::MirrorVertically
                                                                        : QSGSimpleTextureNode::NoTransform);
                    m_latest = -1;
                }
            } else {
                m_latest = -1;
            }
        }
    }
    if (node)
        node->setRect(boundingRect());
    return node;
}

void BlurScene::releaseResources()
{
    updateWindowConnection(nullptr);
    std::vector<std::pair<GLuint, void *>> toFree;
    {
        std::lock_guard<std::mutex> l(m_mx);
        for (auto &b : m_buf) {
            if (b.tex || b.image) {
                toFree.emplace_back(b.tex, b.image);
                b.tex = 0;
                b.image = nullptr;
                b.texGen = ~0u;
            }
        }
    }
    if (!toFree.empty()) {
        if (QOpenGLContext::currentContext()) {
            EGLDisplay dpy = eglGetCurrentDisplay();
            auto *ctx = QOpenGLContext::currentContext();
            for (auto &it : toFree) {
                if (it.first)
                    ctx->functions()->glDeleteTextures(1, &it.first);
                if (it.second && pDestroyImage && dpy != EGL_NO_DISPLAY)
                    pDestroyImage(dpy, static_cast<EGLImageKHR>(it.second));
            }
        } else if (window()) {
            window()->scheduleRenderJob(new GlCleanupJob(std::move(toFree), EGL_NO_DISPLAY),
                                        QQuickWindow::BeforeSynchronizingStage);
        }
    }
    QQuickItem::releaseResources();
}
