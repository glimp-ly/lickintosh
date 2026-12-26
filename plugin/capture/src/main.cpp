// lickintosh_capture : expose aux clients autorisés la scène rendue par Hyprland à un niveau
// de layer-shell donné, sous forme de buffers dmabuf.
//
// Mainteneur : tom-jm69 (https://github.com/tom-jm69)
//
#include <chrono>
#include <map>
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/desktop/view/LayerSurface.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/Context.hpp>
#include <hyprland/src/render/Framebuffer.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/gl/GLFramebuffer.hpp>
#include <hyprland/src/render/pass/PassElement.hpp>
#include <hyprland/src/event/EventBus.hpp>

extern "C" {
#include <lua.h>
#include <lauxlib.h>
}

#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES3/gl3.h>
#include <GLES2/gl2ext.h>
#include <wayland-server-core.h>
#include <gbm.h>
#include <drm_fourcc.h>
#include <dlfcn.h>
#include <unistd.h>
#include <time.h>
#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <set>
#include <string>
#include <string_view>
#include <vector>

#include "lickintosh-capture-v1-server.h"
#include "common.h"

using namespace Hyprutils::Memory;

static HANDLE PHANDLE = nullptr;

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

// ---------------------------------------------------------------------------------------
// Journal
// ---------------------------------------------------------------------------------------
#define BLOG(...) LOG(Log::INFO, "[lickintosh_capture] " __VA_ARGS__)
#define BERR(...) LOG(Log::ERR, "[lickintosh_capture] " __VA_ARGS__)

// ---------------------------------------------------------------------------------------
// Contrôle d'accès : réservé aux processus de la liste (par défaut « quickshell »).
// Le contrôle est fait ici, côté compositeur, à chaque get_scene.
// ---------------------------------------------------------------------------------------
static std::set<std::string> g_allowed;

static std::string trimWhitespace(std::string s) {
    auto isSpace = [](unsigned char c) { return c == ' ' || c == '\t' || c == '\r' || c == '\n'; };
    while (!s.empty() && isSpace((unsigned char)s.front()))
        s.erase(s.begin());
    while (!s.empty() && isSpace((unsigned char)s.back()))
        s.pop_back();
    return s;
}

static std::string normalizeName(std::string s) {
    while (!s.empty() && s.front() == '.')
        s.erase(0, 1);
    constexpr std::string_view SUFFIX = "-wrapped";
    if (s.size() > SUFFIX.size() && s.ends_with(SUFFIX))
        s.erase(s.size() - SUFFIX.size());
    return s;
}

static std::string normalizeAllowEntry(std::string s) {
    s = trimWhitespace(std::move(s));
    if (s.empty())
        return s;
    if (s.starts_with('/')) {
        std::error_code ec;
        auto            canon = std::filesystem::weakly_canonical(s, ec);
        return (!ec && !canon.empty()) ? canon.string() : s;
    }
    return normalizeName(std::move(s));
}

static void loadDefaultAllowList() {
    g_allowed.clear();
    std::string list = "quickshell,lickintosh-fxd";
    if (const char* e = getenv("LICKINTOSH_CAPTURE_ALLOW"); e && *e)
        list = e;
    size_t pos = 0;
    while (pos <= list.size()) {
        auto next = list.find(',', pos);
        auto tok  = normalizeAllowEntry(list.substr(pos, next == std::string::npos ? std::string::npos : next - pos));
        if (!tok.empty())
            g_allowed.insert(tok);
        if (next == std::string::npos)
            break;
        pos = next + 1;
    }
}

static std::string readExePath(pid_t pid) {
    char              buf[4096];
    const std::string linkPath = "/proc/" + std::to_string(pid) + "/exe";
    ssize_t           n        = readlink(linkPath.c_str(), buf, sizeof(buf) - 1);
    if (n <= 0 || (size_t)n >= sizeof(buf) - 1)
        return "";
    buf[n] = '\0';
    std::string s(buf, (size_t)n);
    // un exécutable remplacé sur disque apparaît avec le suffixe " (deleted)"
    constexpr std::string_view DELETED = " (deleted)";
    if (s.ends_with(DELETED))
        s.erase(s.size() - DELETED.size());
    if (s.empty() || s.front() != '/')
        return "";
    std::error_code ec;
    auto            canon = std::filesystem::weakly_canonical(s, ec);
    std::string     out   = (!ec && !canon.empty()) ? canon.string() : s;
    if (out.empty() || out.front() != '/' || out.contains("/../") || out.ends_with("/.."))
        return "";
    return out;
}

static std::string baseName(const std::string& path) {
    if (const auto p = path.rfind('/'); p != std::string::npos)
        return path.substr(p + 1);
    return path;
}

static bool isTrustedPrefix(const std::string& exePath) {
    static const std::vector<std::string> PREFIXES = [] {
        std::vector<std::string> p = {
            "/usr/bin/",
            "/usr/local/bin/",
            "/bin/",
            "/nix/store/",
            "/run/current-system/sw/bin/",
            "/etc/profiles/",
        };
        auto addDir = [&](const std::string& raw) {
            if (raw.empty() || raw.front() != '/')
                return;
            std::string dir = raw.ends_with('/') ? raw : (raw + "/");
            p.push_back(dir);
            std::error_code ec;
            auto            canon = std::filesystem::weakly_canonical(dir, ec);
            if (!ec && !canon.empty()) {
                std::string resolved = canon.string();
                if (!resolved.ends_with('/'))
                    resolved += '/';
                if (resolved != dir)
                    p.push_back(std::move(resolved));
            }
        };
        if (const char* home = getenv("HOME"); home && *home == '/') {
            const std::string h(home);
            addDir(h + "/.nix-profile/bin");
            addDir(h + "/.local/bin");
            addDir(h + "/.local/share/lickintosh/bin");
            addDir(h + "/.local/share/lickintosh-dev/bin");
        }
        if (const char* xdg = getenv("XDG_DATA_HOME"); xdg && *xdg == '/') {
            const std::string d(xdg);
            addDir(d + "/lickintosh/bin");
            addDir(d + "/lickintosh-dev/bin");
        }
        if (const char* ldata = getenv("LICKINTOSH_DATA"); ldata && *ldata == '/')
            addDir(std::string(ldata) + "/bin");
        return p;
    }();
    for (const auto& prefix : PREFIXES) {
        if (exePath.starts_with(prefix))
            return true;
    }
    return false;
}

bool clientAuthorized(wl_client* client) {
    pid_t pid = 0;
    uid_t uid = 0;
    gid_t gid = 0;
    wl_client_get_credentials(client, &pid, &uid, &gid);
    if (pid <= 0 || uid != getuid())
        return false;
    const auto EXE_PATH = readExePath(pid);
    if (EXE_PATH.empty())
        return false;
    if (g_allowed.contains(EXE_PATH))
        return true;
    if (!isTrustedPrefix(EXE_PATH))
        return false;
    const auto BASENAME = normalizeName(baseName(EXE_PATH));
    return !BASENAME.empty() && g_allowed.contains(BASENAME);
}

static bool isSessionLocked() {
    return g_pSessionLockManager && g_pSessionLockManager->isSessionLocked();
}

// ---------------------------------------------------------------------------------------
// Scènes
// ---------------------------------------------------------------------------------------
// Exportable buffer: allocated by GBM (linear when the driver accepts it, single plane), imported in GL to copy the scene into.
// Fonctionne avec tout pilote qui sait importer/exporter du dmabuf (pas seulement Mesa).
struct SExportBuf {
    gbm_bo*     bo   = nullptr;
    GLuint      tex  = 0;
    GLuint      fbo  = 0;
    EGLImageKHR img  = EGL_NO_IMAGE_KHR;
    int         fd   = -1;
    bool        held = false;
};

// Nombre de buffers exportés par flux. Trois : le compositeur écrit dans l'un, le client lit le
// deuxième et garde le troisième jusqu'à la frame suivante, sans qu'une image soit sautée à 60 Hz.
constexpr int BUF_COUNT = 3;

struct SScene {
    wl_resource* res    = nullptr;
    wl_client*   client = nullptr;
    std::string  monitor;
    uint32_t     level  = 0;
    int          w = 0, h = 0;
    SExportBuf   bufs[BUF_COUNT];
    bool         announced = false;
    bool         dead      = false;
    uint32_t     serial    = 0;
};

static std::vector<UP<SScene>>  g_scenes;
static std::vector<SExportBuf>  g_graveyard; // ressources GL à libérer quand le contexte est courant
static wl_global*               g_global = nullptr;
static bool                     g_loaded = false;
static constexpr const char*    INSTANCE_ENV = "LICKINTOSH_CAPTURE_INSTANCE";
static bool                     g_syncFinish = false; // LICKINTOSH_CAPTURE_SYNC=finish ou Lua sync("finish")

static PFNEGLCREATEIMAGEKHRPROC               pEglCreateImage  = nullptr;
static PFNEGLDESTROYIMAGEKHRPROC              pEglDestroyImage = nullptr;
static PFNGLEGLIMAGETARGETTEXTURE2DOESPROC    pImageTarget     = nullptr;
static gbm_device*                            g_gbm            = nullptr;

static int g_scale  = 1;
static int g_maxFps = 0;

// La première ligne de mémoire du buffer exporté est-elle le bas de l'image ? (à confirmer par test D4)
static constexpr bool FB_Y_INVERTED = false;

static bool hasExtension(const char* exts, std::string_view name) {
    if (!exts)
        return false;
    std::string_view sv(exts);
    size_t           pos = 0;
    while (pos < sv.size()) {
        auto end = sv.find(' ', pos);
        if (end == std::string_view::npos)
            end = sv.size();
        if (sv.substr(pos, end - pos) == name)
            return true;
        pos = end + 1;
    }
    return false;
}

static bool supportsSrgbWriteControl() {
    static int cached = -1;
    if (cached >= 0)
        return cached != 0;
    cached = hasExtension(reinterpret_cast<const char*>(glGetString(GL_EXTENSIONS)), "GL_EXT_sRGB_write_control") ? 1 : 0;
    return cached != 0;
}

static bool loadEglFunctions() {
    if (pEglCreateImage)
        return pEglDestroyImage && pImageTarget;
    pEglCreateImage  = (PFNEGLCREATEIMAGEKHRPROC)eglGetProcAddress("eglCreateImageKHR");
    pEglDestroyImage = (PFNEGLDESTROYIMAGEKHRPROC)eglGetProcAddress("eglDestroyImageKHR");
    pImageTarget     = (PFNGLEGLIMAGETARGETTEXTURE2DOESPROC)eglGetProcAddress("glEGLImageTargetTexture2DOES");
    return pEglCreateImage && pEglDestroyImage && pImageTarget;
}

static bool ensureGbm() {
    if (g_gbm)
        return true;
    const auto ALLOC = g_pCompositor->m_aqBackend ? g_pCompositor->m_aqBackend->primaryAllocator : nullptr;
    if (!ALLOC || ALLOC->drmFD() < 0) {
        BERR("aucun allocateur DRM disponible");
        return false;
    }
    g_gbm = gbm_create_device(ALLOC->drmFD());
    if (!g_gbm)
        BERR("gbm_create_device a échoué");
    return g_gbm != nullptr;
}

static void freeBuf(SExportBuf& b) {
    // doit être appelé avec le contexte GL courant
    if (b.img != EGL_NO_IMAGE_KHR && pEglDestroyImage)
        pEglDestroyImage(eglGetCurrentDisplay(), b.img);
    if (b.fbo)
        glDeleteFramebuffers(1, &b.fbo);
    if (b.tex)
        glDeleteTextures(1, &b.tex);
    if (b.fd >= 0)
        close(b.fd);
    if (b.bo)
        gbm_bo_destroy(b.bo);
    b = {};
}

static void flushGraveyard() {
    for (auto& b : g_graveyard)
        freeBuf(b);
    g_graveyard.clear();
}

static void retireBuffers(SScene& s) {
    for (auto& b : s.bufs) {
        if (b.tex || b.fbo || b.img != EGL_NO_IMAGE_KHR || b.fd >= 0 || b.bo)
            g_graveyard.emplace_back(b);
        b = {};
    }
}

static void failScene(SScene& s, uint32_t reason) {
    if (s.dead)
        return;
    s.dead = true;
    retireBuffers(s);
    if (s.res)
        lickintosh_capture_scene_v1_send_failed(s.res, reason);
    BERR("scène (moniteur {}, niveau {}) terminée, raison {}", s.monitor, s.level, reason);
}

static PHLMONITOR findMonitor(const std::string& name) {
    for (const auto& m : State::monitorState()->monitors()) {
        if (m && m->m_name == name)
            return m;
    }
    return nullptr;
}

// Alloue (ou réalloue) les deux buffers exportables. Contexte GL courant requis.
static bool allocBufs(SScene& s, int w, int h, EGLDisplay dpy, uint32_t flags, bool hasModifiers);

static bool ensureBuffers(SScene& s, int w, int h) {
    if (s.announced && s.w == w && s.h == h)
        return true;

    EGLDisplay dpy = eglGetCurrentDisplay();
    if (dpy == EGL_NO_DISPLAY || !loadEglFunctions() || !ensureGbm()) {
        failScene(s, LICKINTOSH_CAPTURE_SCENE_V1_FAILURE_UNSUPPORTED);
        return false;
    }

    if (s.announced) {
        if (s.res)
            lickintosh_capture_scene_v1_send_reset(s.res);
        for (auto& b : s.bufs)
            freeBuf(b);
        s.announced = false;
    }

    const bool hasModifiers = hasExtension(eglQueryString(dpy, EGL_EXTENSIONS), "EGL_EXT_image_dma_buf_import_modifiers");

    GLint      prevTex = 0, prevActive = 0, prevRead = 0, prevDraw = 0;
    glGetIntegerv(GL_ACTIVE_TEXTURE, &prevActive);
    glActiveTexture(GL_TEXTURE0);
    glGetIntegerv(GL_TEXTURE_BINDING_2D, &prevTex);
    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &prevRead);
    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &prevDraw);

    // Linear first (CPU-readable); otherwise let the driver pick the modifier (NVIDIA refuses to render into linear)
    const bool LINEAR = allocBufs(s, w, h, dpy, GBM_BO_USE_RENDERING | GBM_BO_USE_LINEAR, hasModifiers);
    const bool ok     = LINEAR || allocBufs(s, w, h, dpy, GBM_BO_USE_RENDERING, hasModifiers);

    glBindFramebuffer(GL_READ_FRAMEBUFFER, prevRead);
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER, prevDraw);
    glBindTexture(GL_TEXTURE_2D, prevTex);
    glActiveTexture(prevActive);

    if (!ok) {
        failScene(s, LICKINTOSH_CAPTURE_SCENE_V1_FAILURE_GPU_ERROR);
        return false;
    }
    if (s.res) {
        for (int i = 0; i < BUF_COUNT; i++) {
            auto&          b        = s.bufs[i];
            const uint64_t MODIFIER = gbm_bo_get_modifier(b.bo);
            // y_inverted : voir FB_Y_INVERTED, déterminé par le test D4
            lickintosh_capture_scene_v1_send_buffer(s.res, i, b.fd, w, h, gbm_bo_get_stride(b.bo), gbm_bo_get_offset(b.bo, 0), gbm_bo_get_format(b.bo), (uint32_t)(MODIFIER >> 32),
                                                    (uint32_t)(MODIFIER & 0xffffffff), FB_Y_INVERTED ? LICKINTOSH_CAPTURE_SCENE_V1_FLAGS_Y_INVERTED : 0);
        }
    }
    s.w         = w;
    s.h         = h;
    s.announced = true;
    BLOG("scène {} niveau {} : buffers {}x{} annoncés ({})", s.monitor, s.level, w, h, LINEAR ? "linear" : "driver modifier");
    return true;
}

// Allocates and imports the BUF_COUNT buffers with these GBM flags; frees everything on failure.
// Requires a current GL context (active texture: GL_TEXTURE0, FBO bindings restored by the caller).
static bool allocBufs(SScene& s, int w, int h, EGLDisplay dpy, uint32_t flags, bool hasModifiers) {
    const GLboolean prevScissor  = glIsEnabled(GL_SCISSOR_TEST);
    GLfloat         prevClear[4] = {0.0f, 0.0f, 0.0f, 0.0f};
    glGetFloatv(GL_COLOR_CLEAR_VALUE, prevClear);

    bool ok = true;
    for (int i = 0; i < BUF_COUNT && ok; i++) {
        auto& b = s.bufs[i];
        b.bo    = gbm_bo_create(g_gbm, w, h, GBM_FORMAT_XRGB8888, flags);
        if (!b.bo) {
            BERR("gbm_bo_create {}x{} a échoué", w, h);
            ok = false;
            break;
        }
        if (gbm_bo_get_plane_count(b.bo) != 1) {
            BERR("{} plans : seul un plan est géré", gbm_bo_get_plane_count(b.bo));
            ok = false;
            break;
        }
        b.fd = gbm_bo_get_fd(b.bo);
        const uint32_t STRIDE   = gbm_bo_get_stride(b.bo);
        const uint32_t OFFSET   = gbm_bo_get_offset(b.bo, 0);
        const uint32_t FOURCC   = gbm_bo_get_format(b.bo);
        const uint64_t MODIFIER = gbm_bo_get_modifier(b.bo);
        if (b.fd < 0) {
            BERR("gbm_bo_get_fd a échoué");
            ok = false;
            break;
        }

        std::vector<EGLint> attrs = {EGL_WIDTH, w, EGL_HEIGHT, h, EGL_LINUX_DRM_FOURCC_EXT, (EGLint)FOURCC, EGL_DMA_BUF_PLANE0_FD_EXT, b.fd, EGL_DMA_BUF_PLANE0_OFFSET_EXT,
                                     (EGLint)OFFSET, EGL_DMA_BUF_PLANE0_PITCH_EXT, (EGLint)STRIDE};
        if (hasModifiers && MODIFIER != DRM_FORMAT_MOD_INVALID) {
            attrs.insert(attrs.end(), {EGL_DMA_BUF_PLANE0_MODIFIER_LO_EXT, (EGLint)(MODIFIER & 0xffffffff), EGL_DMA_BUF_PLANE0_MODIFIER_HI_EXT, (EGLint)(MODIFIER >> 32)});
        }
        attrs.push_back(EGL_NONE);
        b.img = pEglCreateImage(dpy, EGL_NO_CONTEXT, EGL_LINUX_DMA_BUF_EXT, nullptr, attrs.data());
        if (b.img == EGL_NO_IMAGE_KHR) {
            BERR("import EGL du dmabuf impossible (0x{:x})", eglGetError());
            ok = false;
            break;
        }

        glGenTextures(1, &b.tex);
        glBindTexture(GL_TEXTURE_2D, b.tex);
        pImageTarget(GL_TEXTURE_2D, (GLeglImageOES)b.img);

        glGenFramebuffers(1, &b.fbo);
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER, b.fbo);
        glFramebufferTexture2D(GL_DRAW_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, b.tex, 0);
        const bool COMPLETE = glCheckFramebufferStatus(GL_DRAW_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
        if (!COMPLETE) {
            BERR("framebuffer incomplet ({}x{})", w, h);
            ok = false;
            break;
        }

        // Initialisation à (0,0,0,1) pour ne jamais exposer de VRAM non initialisée
        if (prevScissor)
            glDisable(GL_SCISSOR_TEST);
        glClearColor(0.0f, 0.0f, 0.0f, 1.0f);
        glClear(GL_COLOR_BUFFER_BIT);
        glClearColor(prevClear[0], prevClear[1], prevClear[2], prevClear[3]);
        if (prevScissor)
            glEnable(GL_SCISSOR_TEST);
    }
    if (!ok)
        for (auto& b : s.bufs)
            freeBuf(b);
    return ok;
}

// Copie plein cadre du framebuffer courant vers un buffer libre. Contexte GL courant requis.
static void captureScene(SScene& s, Render::CRenderContext& ctx) {
    if (s.dead || isSessionLocked())
        return;
    if (!g_pHyprRenderer || g_pHyprRenderer->type() != Render::IHyprRenderer::RT_GL)
        return;
    const auto FB = ctx.m_data.currentFB;
    if (!FB || !FB->isAllocated())
        return;
    const int W = (int)FB->m_size.x, H = (int)FB->m_size.y;
    if (W <= 0 || H <= 0)
        return;
    const int w = std::max(1, W / g_scale), h = std::max(1, H / g_scale);
    if (!ensureBuffers(s, w, h))
        return;

    int idx = -1;
    for (int i = 0; i < BUF_COUNT; i++) {
        if (!s.bufs[i].held) {
            idx = i;
            break;
        }
    }
    if (idx < 0)
        return; // client en retard : image sautée, la suivante est complète de toute façon

    const GLuint SRC = static_cast<Render::GL::CGLFramebuffer*>(FB.get())->getFBID();

    GLint           prevRead = 0, prevDraw = 0;
    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &prevRead);
    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &prevDraw);
    const GLboolean SCISSOR  = glIsEnabled(GL_SCISSOR_TEST);
    const bool      HAS_SRGB = supportsSrgbWriteControl();
    const GLboolean SRGB     = HAS_SRGB ? glIsEnabled(GL_FRAMEBUFFER_SRGB_EXT) : GL_FALSE;
    if (SCISSOR)
        glDisable(GL_SCISSOR_TEST);
    if (SRGB)
        glDisable(GL_FRAMEBUFFER_SRGB_EXT);

    while (glGetError() != GL_NO_ERROR) {}
    glBindFramebuffer(GL_READ_FRAMEBUFFER, SRC);
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER, s.bufs[idx].fbo);
    glBlitFramebuffer(0, 0, W, H, 0, 0, w, h, GL_COLOR_BUFFER_BIT, g_scale > 1 ? GL_LINEAR : GL_NEAREST);
    const GLenum blitErr = glGetError();
    if (blitErr == GL_NO_ERROR) {
        // Synchronisation : par défaut implicite (flush). Le noyau attache la fence d'écriture au dmabuf,
        // le lecteur (autre processus) attend sa fin sans bloquer le compositeur. `finish` (attente CPU)
        // reste disponible pour les pilotes sans synchronisation implicite (activé par défaut sur NVIDIA/mGPU).
        if (g_syncFinish)
            glFinish();
        else
            glFlush();
    } else {
        BERR("glBlitFramebuffer a échoué (0x{:x})", blitErr);
    }

    if (SRGB)
        glEnable(GL_FRAMEBUFFER_SRGB_EXT);
    if (SCISSOR)
        glEnable(GL_SCISSOR_TEST);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, prevRead);
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER, prevDraw);

    if (blitErr != GL_NO_ERROR)
        return;

    s.bufs[idx].held = true;
    s.serial++;
    timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    if (s.res)
        lickintosh_capture_scene_v1_send_frame(s.res, idx, s.serial, (uint32_t)((uint64_t)ts.tv_sec >> 32), (uint32_t)(ts.tv_sec & 0xffffffff), (uint32_t)ts.tv_nsec);
}

// ---------------------------------------------------------------------------------------
// Élément de passe : exécuté dans l'ordre du rendu, au niveau voulu.
// requiresFullDamage + disableSimplification garantissent une scène complète à ce point.
// ---------------------------------------------------------------------------------------
class CCaptureElement : public IPassElement {
  public:
    CCaptureElement(std::string mon, uint32_t level) : m_monitor(std::move(mon)), m_level(level) {}
    virtual ~CCaptureElement() = default;

    virtual std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override {
        flushGraveyard();
        for (auto& s : g_scenes) {
            if (s->level == m_level && s->monitor == m_monitor)
                captureScene(*s, ctx);
        }
        return {};
    }
    virtual bool                needsLiveBlur(Render::CRenderContext& ctx) override { return false; }
    virtual bool                needsPrecomputeBlur(Render::CRenderContext& ctx) override { return false; }
    virtual const char*         passName() override { return "CLickintoshCapture"; }
    virtual ePassElementType    type() override { return EK_CUSTOM; }
    virtual bool                undiscardable(Render::CRenderContext& ctx) override { return true; }
    virtual bool                disableSimplification(Render::CRenderContext& ctx) override { return true; }
    virtual bool                requiresFullDamage(Render::CRenderContext& ctx) override { return true; }

  private:
    std::string m_monitor;
    uint32_t    m_level;
};

static bool hasScenes(const std::string& mon, uint32_t level) {
    return std::ranges::any_of(g_scenes, [&](const auto& s) {
        if (s->dead || s->level != level || s->monitor != mon)
            return false;
        if (!s->announced)
            return true;
        for (const auto& b : s->bufs) {
            if (!b.held)
                return true;
        }
        return false;
    });
}

// (moniteur, niveau) déjà servis pendant l'image en cours
static std::set<std::pair<std::string, uint32_t>> g_servedThisFrame;

static std::map<std::pair<std::string, uint32_t>, std::chrono::steady_clock::time_point> g_lastCapture;
static std::set<std::string>                                                             g_wakeMonitors;
static wl_event_source*                                                                  g_wakeTimer = nullptr;

static void wakeMonitor(const std::string& name) {
    if (const auto MON = findMonitor(name)) {
        g_pHyprRenderer->damageMonitor(MON);
        MON->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_DAMAGE);
    }
}

static int onWakeTimer(void*) {
    const auto MONS = std::move(g_wakeMonitors);
    g_wakeMonitors.clear();
    for (const auto& m : MONS)
        wakeMonitor(m);
    return 0;
}

static bool throttled(const std::string& mon, uint32_t level) {
    if (g_maxFps <= 0)
        return false;
    const auto NOW    = std::chrono::steady_clock::now();
    const auto PERIOD = std::chrono::steady_clock::duration(std::chrono::seconds(1)) / g_maxFps;
    auto&      last   = g_lastCapture[{mon, level}];
    if (NOW - last >= PERIOD) {
        last = NOW;
        return false;
    }
    if (!g_wakeTimer)
        g_wakeTimer = wl_event_loop_add_timer(g_pCompositor->m_wlEventLoop, onWakeTimer, nullptr);
    const bool ARMED = !g_wakeMonitors.empty();
    g_wakeMonitors.insert(mon);
    if (g_wakeTimer && !ARMED)
        wl_event_source_timer_update(g_wakeTimer, std::max<int>(1, std::chrono::ceil<std::chrono::milliseconds>(last + PERIOD - NOW).count()));
    return true;
}

static void queueCapture(Render::CRenderContext& ctx, const PHLMONITOR& mon, uint32_t level) {
    if (!mon || !hasScenes(mon->m_name, level))
        return;
    if (!g_servedThisFrame.insert({mon->m_name, level}).second)
        return;
    if (throttled(mon->m_name, level))
        return;
    Render::IHyprRenderer::addPassElement(ctx, makeUnique<CCaptureElement>(mon->m_name, level));
}

// ---------------------------------------------------------------------------------------
// Protocole
// ---------------------------------------------------------------------------------------
static void sceneRelease(wl_client*, wl_resource* res, uint32_t index) {
    auto* s = (SScene*)wl_resource_get_user_data(res);
    if (s && s->announced && index < (uint32_t)BUF_COUNT && s->bufs[index].held)
        s->bufs[index].held = false;
}

static void sceneDestroyReq(wl_client*, wl_resource* res) {
    wl_resource_destroy(res);
}

static const struct lickintosh_capture_scene_v1_interface SCENE_IMPL = {
    .destroy = sceneDestroyReq,
    .release = sceneRelease,
};

static void sceneResourceDestroyed(wl_resource* res) {
    auto* s = (SScene*)wl_resource_get_user_data(res);
    if (!s)
        return;
    s->res = nullptr;
    retireBuffers(*s);
    std::erase_if(g_scenes, [s](const auto& p) { return p.get() == s; });
}

static void managerDestroyReq(wl_client*, wl_resource* res) {
    wl_resource_destroy(res);
}

constexpr size_t MAX_SCENES_PER_CLIENT = 12;
constexpr size_t MAX_SCENES_GLOBAL     = 24;

static void managerGetScene(wl_client* client, wl_resource* mgr, uint32_t id, const char* output, uint32_t level) {
    if (!clientAuthorized(client)) {
        pid_t pid = 0;
        uid_t uid = 0;
        gid_t gid = 0;
        wl_client_get_credentials(client, &pid, &uid, &gid);
        BERR("client refusé (pid {}) : processus non autorisé", pid);
        wl_resource_post_error(mgr, LICKINTOSH_CAPTURE_MANAGER_V1_ERROR_UNAUTHORIZED, "processus non autorisé");
        return;
    }
    if (!g_loaded) {
        // plugin déchargé : le client garde un manager valide, mais ne reçoit que `failed`
        auto* res = wl_resource_create(client, &lickintosh_capture_scene_v1_interface, wl_resource_get_version(mgr), id);
        if (res) {
            wl_resource_set_implementation(res, &SCENE_IMPL, nullptr, nullptr);
            lickintosh_capture_scene_v1_send_failed(res, LICKINTOSH_CAPTURE_SCENE_V1_FAILURE_PLUGIN_UNLOADED);
        }
        return;
    }
    size_t clientScenes = 0;
    for (const auto& s : g_scenes) {
        if (s->client == client)
            clientScenes++;
    }
    if (clientScenes >= MAX_SCENES_PER_CLIENT || g_scenes.size() >= MAX_SCENES_GLOBAL) {
        wl_resource_post_error(mgr, LICKINTOSH_CAPTURE_MANAGER_V1_ERROR_UNAUTHORIZED, "trop de scènes actives");
        return;
    }
    if (level > LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_OVERLAY) {
        wl_resource_post_error(mgr, LICKINTOSH_CAPTURE_MANAGER_V1_ERROR_INVALID_LEVEL, "niveau %u inconnu", level);
        return;
    }
    const auto MON = findMonitor(output ? output : "");
    if (!MON) {
        wl_resource_post_error(mgr, LICKINTOSH_CAPTURE_MANAGER_V1_ERROR_UNKNOWN_OUTPUT, "moniteur inconnu");
        return;
    }

    auto* res = wl_resource_create(client, &lickintosh_capture_scene_v1_interface, wl_resource_get_version(mgr), id);
    if (!res) {
        wl_client_post_no_memory(client);
        return;
    }
    auto  scene    = makeUnique<SScene>();
    scene->res     = res;
    scene->client  = client;
    scene->monitor = MON->m_name;
    scene->level   = level;
    auto* raw      = scene.get();
    g_scenes.emplace_back(std::move(scene));
    wl_resource_set_implementation(res, &SCENE_IMPL, raw, sceneResourceDestroyed);

    BLOG("scène demandée : moniteur {}, niveau {}", MON->m_name, level);
    // première image sans attendre un changement à l'écran
    g_pHyprRenderer->damageMonitor(MON);
    MON->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_DAMAGE);
}

static const struct lickintosh_capture_manager_v1_interface MANAGER_IMPL = {
    .destroy   = managerDestroyReq,
    .get_scene = managerGetScene,
};

static void bindManager(wl_client* client, void* data, uint32_t version, uint32_t id) {
    auto* res = wl_resource_create(client, &lickintosh_capture_manager_v1_interface, std::min(version, 1u), id);
    if (!res) {
        wl_client_post_no_memory(client);
        return;
    }
    wl_resource_set_implementation(res, &MANAGER_IMPL, nullptr, nullptr);
    if (!clientAuthorized(client)) {
        pid_t pid = 0;
        uid_t uid = 0;
        gid_t gid = 0;
        wl_client_get_credentials(client, &pid, &uid, &gid);
        BERR("client refusé au bind (pid {}) : processus non autorisé", pid);
        wl_resource_post_error(res, LICKINTOSH_CAPTURE_MANAGER_V1_ERROR_UNAUTHORIZED, "processus non autorisé");
    }
}

// ---------------------------------------------------------------------------------------
// Accroches de rendu
// ---------------------------------------------------------------------------------------
static CHyprSignalListener g_stageListener;
static CFunctionHook*      g_renderLayerHook = nullptr;

static void                onRenderStage(const Event::SRenderStageEvent& e) {
    if (e.stage == RENDER_BEGIN)
        flushGraveyard(); // contexte GL courant : libère les buffers des scènes disparues
    if (g_scenes.empty() || !e.monitor)
        return;

    switch (e.stage) {
        case RENDER_BEGIN: {
            std::erase_if(g_servedThisFrame, [&](const auto& k) { return k.first == e.monitor->m_name; });
            // moniteurs disparus
            for (auto& s : g_scenes) {
                if (!s->dead && !findMonitor(s->monitor))
                    failScene(*s, LICKINTOSH_CAPTURE_SCENE_V1_FAILURE_OUTPUT_REMOVED);
            }
            break;
        }
        case RENDER_POST_WALLPAPER:
            if (!isSessionLocked() && e.context && e.context->get().m_mode == Render::RENDER_MODE_NORMAL)
                queueCapture(e.context->get(), e.monitor, LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_BOTTOM);
            break;
        case RENDER_POST_WINDOWS:
            if (!isSessionLocked() && e.context && e.context->get().m_mode == Render::RENDER_MODE_NORMAL)
                queueCapture(e.context->get(), e.monitor, LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_TOP);
            break;
        case RENDER_LAST_MOMENT:
            // repli du niveau overlay quand aucun layer overlay n'a déclenché la capture
            if (!isSessionLocked() && e.context && e.context->get().m_mode == Render::RENDER_MODE_NORMAL)
                queueCapture(e.context->get(), e.monitor, LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_OVERLAY);
            break;
        default: break;
    }
}

using renderLayerFn = void (*)(void*, Render::CRenderContext&, PHLLS, PHLMONITOR, const Time::steady_tp&, bool, bool, bool);

static void hkRenderLayer(void* self, Render::CRenderContext& ctx, PHLLS ls, PHLMONITOR mon, const Time::steady_tp& time, bool popups, bool lockscreen, bool workspaceScene) {
    // juste avant le premier layer overlay : la scène derrière overlay est complète
    if (!isSessionLocked() && ls && !popups && !lockscreen && !workspaceScene && (uint32_t)ls->m_layer == 3 /* overlay (wlr-layer-shell) */ &&
        ctx.m_mode == Render::RENDER_MODE_NORMAL)
        queueCapture(ctx, mon, LICKINTOSH_CAPTURE_MANAGER_V1_LEVEL_OVERLAY);
    (*(renderLayerFn)g_renderLayerHook->m_original)(self, ctx, ls, mon, time, popups, lockscreen, workspaceScene);
}

// ---------------------------------------------------------------------------------------
// Lua : hl.plugin.lickintosh_capture.{allow,deny,status}
// ---------------------------------------------------------------------------------------
static int luaAllow(lua_State* L) {
    const auto entry = normalizeAllowEntry(luaL_checkstring(L, 1));
    if (!entry.empty())
        g_allowed.insert(entry);
    return 0;
}
static int luaDeny(lua_State* L) {
    const auto entry = normalizeAllowEntry(luaL_checkstring(L, 1));
    if (!entry.empty())
        g_allowed.erase(entry);
    return 0;
}
static int luaSync(lua_State* L) {
    g_syncFinish = lua_isstring(L, 1) && std::string_view(lua_tostring(L, 1)) == "finish";
    return 0;
}

static int luaScale(lua_State* L) {
    g_scale = std::clamp((int)lua_tonumber(L, 1), 1, 8);
    for (auto& s : g_scenes)
        wakeMonitor(s->monitor);
    return 0;
}

static int luaMaxFps(lua_State* L) {
    g_maxFps = std::clamp((int)lua_tonumber(L, 1), 0, 240);
    for (auto& s : g_scenes)
        wakeMonitor(s->monitor);
    return 0;
}

static int luaStatus(lua_State* L) {
    std::string out = std::format("scenes={} allowed=", g_scenes.size());
    for (const auto& a : g_allowed)
        out += a + ",";
    out += std::format(" overlay_hook={} buffers={} sync={}", g_renderLayerHook ? "oui" : "non", BUF_COUNT, g_syncFinish ? "finish" : "flush");
    lua_pushstring(L, out.c_str());
    return 1;
}

// ---------------------------------------------------------------------------------------
// Cycle de vie
// ---------------------------------------------------------------------------------------
APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    const std::string HASH        = __hyprland_api_get_hash();
    const std::string CLIENT_HASH = __hyprland_api_get_client_hash();
    if (HASH != CLIENT_HASH) {
        HyprlandAPI::addNotification(PHANDLE, "[lickintosh_capture] version de Hyprland différente de celle de compilation, plugin refusé", CHyprColor{1.0, 0.2, 0.2, 1.0}, 8000);
        throw std::runtime_error(std::format("[lickintosh_capture] ABI différente (Hyprland {} / plugin {})", HASH, CLIENT_HASH));
    }

    const std::string PID = std::to_string(getpid());
    if (const char* owner = getenv(INSTANCE_ENV); owner && PID == owner)
        throw std::runtime_error("[lickintosh_capture] déjà chargé dans ce Hyprland depuis un autre chemin, seconde copie refusée");

    // Épingle le code du plugin en mémoire : des ressources Wayland de clients peuvent survivre
    // au déchargement (elles pointent vers nos fonctions de requête). Sans cela, un `destroy`
    // tardif d'un client appellerait du code déchargé.
    Dl_info info;
    if (dladdr((void*)&PLUGIN_API_VERSION, &info) && info.dli_fname)
        dlopen(info.dli_fname, RTLD_NOW | RTLD_NODELETE);

    loadDefaultAllowList();
    if (const char* e = getenv("LICKINTOSH_CAPTURE_SYNC"); e)
        g_syncFinish = std::string_view(e) == "finish";
    else if (g_pHyprRenderer && (g_pHyprRenderer->isNvidia() || g_pHyprRenderer->isMgpu()))
        g_syncFinish = true;
    g_loaded = true;
    setenv(INSTANCE_ENV, PID.c_str(), 1);

    if (!g_pCompositor || !g_pCompositor->m_wlDisplay)
        throw std::runtime_error("[lickintosh_capture] g_pCompositor indisponible");
    g_global = wl_global_create(g_pCompositor->m_wlDisplay, &lickintosh_capture_manager_v1_interface, 1, nullptr, bindManager);
    if (!g_global)
        throw std::runtime_error("[lickintosh_capture] wl_global_create a échoué");

    windowFxInit();

    g_stageListener = Event::bus()->m_events.render.stage.listen([](Event::SRenderStageEvent e) { onRenderStage(e); });

    // niveau overlay : accroche juste avant le premier layer overlay
    for (const auto& m : HyprlandAPI::findFunctionsByName(PHANDLE, "renderLayer")) {
        if (!m.demangled.contains("IHyprRenderer::renderLayer"))
            continue;
        g_renderLayerHook = HyprlandAPI::createFunctionHook(PHANDLE, m.address, (void*)&hkRenderLayer);
        if (g_renderLayerHook && g_renderLayerHook->hook())
            break;
        g_renderLayerHook = nullptr;
    }
    if (!g_renderLayerHook)
        BERR("accroche renderLayer introuvable : le niveau overlay sert la scène complète sans popups (repli RENDER_LAST_MOMENT)");

    HyprlandAPI::addLuaFunction(PHANDLE, "lickintosh_capture", "allow", luaAllow);
    HyprlandAPI::addLuaFunction(PHANDLE, "lickintosh_capture", "deny", luaDeny);
    HyprlandAPI::addLuaFunction(PHANDLE, "lickintosh_capture", "sync", luaSync);
    HyprlandAPI::addLuaFunction(PHANDLE, "lickintosh_capture", "scale", luaScale);
    HyprlandAPI::addLuaFunction(PHANDLE, "lickintosh_capture", "max_fps", luaMaxFps);
    HyprlandAPI::addLuaFunction(PHANDLE, "lickintosh_capture", "status", luaStatus);

    BLOG("chargé (ABI {})", HASH);
    return {"lickintosh_capture", "Expose la scène rendue derrière chaque niveau de layer aux clients autorisés (dmabuf)", "kelian-4", "0.1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    windowFxExit();
    g_stageListener.reset();
    if (g_wakeTimer) {
        wl_event_source_remove(g_wakeTimer);
        g_wakeTimer = nullptr;
    }

    if (g_renderLayerHook) {
        g_renderLayerHook->unhook();
        g_renderLayerHook = nullptr;
    }

    // prévenir les clients, puis libérer les ressources GL contexte courant
    for (auto& s : g_scenes)
        failScene(*s, LICKINTOSH_CAPTURE_SCENE_V1_FAILURE_PLUGIN_UNLOADED);

    if (g_global) {
        wl_global_destroy(g_global);
        g_global = nullptr;
    }

    if (Render::GL::g_pHyprOpenGL)
        Render::GL::g_pHyprOpenGL->makeEGLCurrent();
    flushGraveyard();
    for (auto& s : g_scenes) {
        for (auto& b : s->bufs)
            freeBuf(b);
        // Les ressources Wayland restent à leurs clients (ils ont reçu `failed`) et doivent
        // pouvoir envoyer `destroy` sans erreur « invalid object » : on les détache du SScene
        // qui va être libéré. Le code reste en mémoire grâce à RTLD_NODELETE (voir PLUGIN_INIT).
        if (s->res)
            wl_resource_set_user_data(s->res, nullptr);
    }
    g_scenes.clear();
    g_servedThisFrame.clear();
    if (g_gbm) {
        gbm_device_destroy(g_gbm);
        g_gbm = nullptr;
    }
    g_loaded = false;
    unsetenv(INSTANCE_ENV);
    BLOG("déchargé");
}
