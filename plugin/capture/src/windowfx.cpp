#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowEffectsController.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/Context.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/Framebuffer.hpp>
#include <hyprland/src/render/pass/ClearPassElement.hpp>
#include <hyprland/src/render/transformer/Transformer.hpp>
#include <hyprland/src/render/transformer/TransformerList.hpp>
#include <hyprland/src/animation/AnimationManager.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopTimer.hpp>

#include <GLES3/gl3.h>
#include <wayland-server-core.h>
#include <chrono>
#include <cmath>
#include <cstring>
#include <cstdlib>
#include <fstream>
#include <map>
#include <memory>
#include <string>
#include <vector>

#include "common.h"
#include "lickintosh-window-fx-v1-server.h"

using namespace Render;
using Clock = std::chrono::steady_clock;

enum class EState { HOLD, RUN, DONE };

struct SFx {
    PHLWINDOWREF       window;
    wl_resource*       res = nullptr;
    EState             state = EState::HOLD;
    std::string        vertex, fragment;
    uint32_t           cols = 0, rows = 0;
    float              params[16] = {};
    double             margins[4] = {};
    Clock::time_point  t0, deadline;
    uint32_t           durationMs = 0;
    bool               reverse    = false;
    bool               programReady = false;
    bool               sent         = false;
    bool               hidden       = false;
};

struct SProgram {
    GLuint prog = 0;
    GLint  uTex = -1, uProgress = -1, uTime = -1, uSize = -1, uWindow = -1, uCanvas = -1, uTexrect = -1, uParams = -1;
};

struct SMesh {
    GLuint vao = 0, vbo = 0, ebo = 0;
    GLsizei count = 0;
};

static std::map<std::string, SProgram>                 g_programs;
static std::map<uint32_t, SMesh>                       g_meshes;
static std::vector<std::shared_ptr<SFx>>               g_fx;
static std::vector<wl_resource*>                       g_watchers;
static wl_global*                                      g_fxGlobal = nullptr;
static CHyprSignalListener                             g_tickL, g_openL, g_moveL;
static SP<CEventLoopTimer>                             g_holdTimer;
static constexpr int                                   HOLD_MS = 150;

static const char* VPRE = R"(#version 300 es
precision highp float;
layout(location = 0) in vec2 a_uv;
uniform sampler2D u_tex;
uniform float u_progress;
uniform float u_time;
uniform vec2 u_size;
uniform vec4 u_window;
uniform vec4 u_canvas;
uniform vec4 u_texrect;
uniform vec4 u_params[4];
vec4 lk_clip(vec2 p) { vec2 n = p / u_size * 2.0 - 1.0; return vec4(n.x, n.y, 0.0, 1.0); }
vec2 lk_texuv(vec2 uv) { return mix(u_texrect.xy, u_texrect.zw, uv); }
)";

static const char* FPRE = R"(#version 300 es
precision highp float;
uniform sampler2D u_tex;
uniform float u_progress;
uniform float u_time;
uniform vec2 u_size;
uniform vec4 u_window;
uniform vec4 u_canvas;
uniform vec4 u_texrect;
uniform vec4 u_params[4];
vec2 lk_texuv(vec2 uv) { return mix(u_texrect.xy, u_texrect.zw, uv); }
layout(location = 0) out vec4 fragColor;
)";

static void sendFinished(const SFx& fx) {
    if (!fx.res)
        return;
    lickintosh_window_fx_v1_send_finished(fx.res);
    wl_client_flush(wl_resource_get_client(fx.res));
}

static void trace(const SFx& fx, const char* what) {
    static const char* dir = std::getenv("XDG_RUNTIME_DIR");
    if (!dir)
        return;
    const auto    w  = fx.window.lock();
    const auto    ms = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::system_clock::now().time_since_epoch()).count();
    std::ofstream out(std::string(dir) + "/lickintosh-fx.log", std::ios::app);
    out << ms << ' ' << (w ? std::format("0x{:x}", rc<uintptr_t>(w.get())) : "-") << (fx.reverse ? " reduire " : " ouvrir ") << what;
    if (w && w->m_workspace)
        out << " visible=" << w->m_workspace->visible();
    out << '\n';
}

static void fail(SFx& fx, uint32_t reason, const std::string& msg) {
    if (fx.res)
        lickintosh_window_fx_v1_send_failed(fx.res, reason, msg.c_str());
    fx.state = EState::DONE;
}

static GLuint compile(GLenum type, const std::string& src, std::string& err) {
    GLuint s = glCreateShader(type);
    const char* p = src.c_str();
    glShaderSource(s, 1, &p, nullptr);
    glCompileShader(s);
    GLint ok = 0;
    glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        char buf[1024] = {};
        glGetShaderInfoLog(s, sizeof buf - 1, nullptr, buf);
        err = buf;
        glDeleteShader(s);
        return 0;
    }
    return s;
}

static const SProgram* getProgram(SFx& fx, std::string& err) {
    const std::string key = fx.vertex + '\0' + fx.fragment;
    if (auto it = g_programs.find(key); it != g_programs.end())
        return it->second.prog ? &it->second : nullptr;
    SProgram p;
    GLuint   vs = compile(GL_VERTEX_SHADER, std::string(VPRE) + fx.vertex, err);
    GLuint   fs = vs ? compile(GL_FRAGMENT_SHADER, std::string(FPRE) + fx.fragment, err) : 0;
    if (vs && fs) {
        p.prog = glCreateProgram();
        glAttachShader(p.prog, vs);
        glAttachShader(p.prog, fs);
        glLinkProgram(p.prog);
        GLint ok = 0;
        glGetProgramiv(p.prog, GL_LINK_STATUS, &ok);
        if (!ok) {
            char buf[1024] = {};
            glGetProgramInfoLog(p.prog, sizeof buf - 1, nullptr, buf);
            err = buf;
            glDeleteProgram(p.prog);
            p.prog = 0;
        }
    }
    if (vs)
        glDeleteShader(vs);
    if (fs)
        glDeleteShader(fs);
    if (p.prog) {
        p.uTex      = glGetUniformLocation(p.prog, "u_tex");
        p.uProgress = glGetUniformLocation(p.prog, "u_progress");
        p.uTime     = glGetUniformLocation(p.prog, "u_time");
        p.uSize     = glGetUniformLocation(p.prog, "u_size");
        p.uWindow   = glGetUniformLocation(p.prog, "u_window");
        p.uCanvas   = glGetUniformLocation(p.prog, "u_canvas");
        p.uTexrect  = glGetUniformLocation(p.prog, "u_texrect");
        p.uParams   = glGetUniformLocation(p.prog, "u_params");
    }
    g_programs[key] = p;
    return p.prog ? &g_programs[key] : nullptr;
}

static const SMesh& getMesh(uint32_t cols, uint32_t rows) {
    const uint32_t key = cols << 16 | rows;
    if (auto it = g_meshes.find(key); it != g_meshes.end())
        return it->second;
    std::vector<float>    v;
    std::vector<uint32_t> idx;
    for (uint32_t y = 0; y <= rows; ++y)
        for (uint32_t x = 0; x <= cols; ++x) {
            v.push_back(float(x) / cols);
            v.push_back(float(y) / rows);
        }
    for (uint32_t y = 0; y < rows; ++y)
        for (uint32_t x = 0; x < cols; ++x) {
            uint32_t a = y * (cols + 1) + x, b = a + 1, c = a + cols + 1, d = c + 1;
            idx.insert(idx.end(), {a, c, b, b, c, d});
        }
    SMesh m;
    m.count = idx.size();
    glGenVertexArrays(1, &m.vao);
    glBindVertexArray(m.vao);
    glGenBuffers(1, &m.vbo);
    glBindBuffer(GL_ARRAY_BUFFER, m.vbo);
    glBufferData(GL_ARRAY_BUFFER, v.size() * sizeof(float), v.data(), GL_STATIC_DRAW);
    glGenBuffers(1, &m.ebo);
    glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, m.ebo);
    glBufferData(GL_ELEMENT_ARRAY_BUFFER, idx.size() * sizeof(uint32_t), idx.data(), GL_STATIC_DRAW);
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, nullptr);
    glBindVertexArray(0);
    return g_meshes[key] = m;
}

static double progressOf(const SFx& fx) {
    if (fx.state != EState::RUN || !fx.durationMs)
        return fx.reverse ? 1.0 : 0.0;
    double p = std::chrono::duration<double, std::milli>(Clock::now() - fx.t0).count() / fx.durationMs;
    p        = std::clamp(p, 0.0, 1.0);
    return fx.reverse ? 1.0 - p : p;
}

static bool onScreen(const SFx& fx) {
    const auto w = fx.window.lock();
    return w && w->m_workspace && w->m_workspace->visible();
}

static void damage(const SFx& fx) {
    if (const auto w = fx.window.lock()) {
        g_pHyprRenderer->damageWindow(w);
        if (const auto m = w->m_monitor.lock())
            m->scheduleFrame(Aquamarine::IOutput::AQ_SCHEDULE_ANIMATION);
    }
}

class CFxTransformer : public IWindowTransformer {
  public:
    CFxTransformer(std::shared_ptr<SFx> fx) : m_fx(std::move(fx)) {}

    SWindowTransformBuffer transform(CRenderContext& ctx, const SWindowTransformBuffer& in, const SWindowTransformContext& context) override {
        auto& fx = *m_fx;
        if (fx.sent && fx.hidden && onScreen(fx) && fx.state != EState::DONE) {
            trace(fx, "fin: redevenue visible (dessin)");
            fx.state = EState::DONE;
        }
        if (fx.state == EState::DONE || context.standalone || context.renderingSnapshot || !context.monitor || !in.framebuffer || !in.framebuffer->getTexture())
            return in;

        const double SCALE  = context.monitor->m_scale;
        const auto   CANVAS = pixelBoxForLogical(context.outputBox.copy().expand(1.0 / SCALE), SCALE);
        if (CANVAS.empty())
            return in;
        const auto OUT = g_pHyprRenderer->getWorkBuffer(ctx, CANVAS.size());
        if (!OUT)
            return {.framebuffer = in.framebuffer, .box = in.box, .success = false};

        const CBox SRC = context.currentBox.copy().scale(SCALE);
        if (SRC.empty())
            return in;

        GL::CFramebufferBindingGuard bindings{g_pHyprRenderer->glBackend()};
        auto                         state = ctx.saveDrawState();
        auto&                        rd    = ctx.m_data;
        g_pHyprRenderer->bindFB(ctx, OUT);
        rd.damage = CRegion{0.0, 0.0, std::floor(CANVAS.w), std::floor(CANVAS.h)};
        rd.fbSize = CANVAS.size();
        g_pHyprRenderer->setProjectionType(ctx, RPT_EXPORT);

        OUT->bind();
        OUT->bind();
        {
            const GLboolean sc = glIsEnabled(GL_SCISSOR_TEST);
            glDisable(GL_SCISSOR_TEST);
            glViewport(0, 0, CANVAS.w, CANVAS.h);
            glClearColor(0, 0, 0, 0);
            glClear(GL_COLOR_BUFFER_BIT);
            if (sc)
                glEnable(GL_SCISSOR_TEST);
        }
        if (fx.state == EState::RUN && fx.programReady)
            draw(fx, in, CANVAS, SRC, SCALE);

        return {.framebuffer = OUT, .box = CANVAS};
    }

    int  priority() const override { return 20; }
    bool active() const override { return m_fx->state != EState::DONE; }
    bool blocksDirectScanout() const override { return active(); }

    CBox transformedExtents(const CBox& b) const override {
        const auto& m = m_fx->margins;
        return CBox{b.x - m[0], b.y - m[1], b.w + m[0] + m[2], b.h + m[1] + m[3]};
    }

    CBox sourceBoxForOutput(const CBox&, const CBox& inputBox) const override { return inputBox; }

  private:
    void draw(SFx& fx, const SWindowTransformBuffer& in, const CBox& canvas, const CBox& src, double scale) {
        std::string err;
        const auto* P = getProgram(fx, err);
        if (!P) {
            fail(fx, LICKINTOSH_WINDOW_FX_V1_FAILURE_COMPILE, err);
            return;
        }
        const auto& M = getMesh(fx.cols, fx.rows);

        GLint  oProg, oVao, oVbo, oTex, oActive, oVp[4], oFb;
        GLint  oSrcRgb, oDstRgb, oSrcA, oDstA;
        GLboolean oBlend = glIsEnabled(GL_BLEND), oScissor = glIsEnabled(GL_SCISSOR_TEST), oDepth = glIsEnabled(GL_DEPTH_TEST), oCull = glIsEnabled(GL_CULL_FACE);
        glGetIntegerv(GL_CURRENT_PROGRAM, &oProg);
        glGetIntegerv(GL_VERTEX_ARRAY_BINDING, &oVao);
        glGetIntegerv(GL_ARRAY_BUFFER_BINDING, &oVbo);
        glGetIntegerv(GL_ACTIVE_TEXTURE, &oActive);
        glGetIntegerv(GL_VIEWPORT, oVp);
        glGetIntegerv(GL_FRAMEBUFFER_BINDING, &oFb);
        glGetIntegerv(GL_BLEND_SRC_RGB, &oSrcRgb);
        glGetIntegerv(GL_BLEND_DST_RGB, &oDstRgb);
        glGetIntegerv(GL_BLEND_SRC_ALPHA, &oSrcA);
        glGetIntegerv(GL_BLEND_DST_ALPHA, &oDstA);
        glActiveTexture(GL_TEXTURE0);
        glGetIntegerv(GL_TEXTURE_BINDING_2D, &oTex);

        const auto TEX  = in.framebuffer->getTexture();
        const auto TSZ  = TEX->m_size;
        const float rect[4] = {float((src.x - in.box.x) / TSZ.x), float((src.y - in.box.y) / TSZ.y), float((src.x + src.w - in.box.x) / TSZ.x),
                               float((src.y + src.h - in.box.y) / TSZ.y)};

        glViewport(0, 0, canvas.w, canvas.h);
        glDisable(GL_SCISSOR_TEST);
        glDisable(GL_DEPTH_TEST);
        glDisable(GL_CULL_FACE);
        glEnable(GL_BLEND);
        glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
        glUseProgram(P->prog);
        glBindTexture(GL_TEXTURE_2D, TEX->m_texID);
        glUniform1i(P->uTex, 0);
        glUniform1f(P->uProgress, progressOf(fx));
        glUniform1f(P->uTime, std::chrono::duration<float>(Clock::now() - fx.t0).count());
        glUniform2f(P->uSize, canvas.w, canvas.h);
        glUniform4f(P->uWindow, src.x - canvas.x, src.y - canvas.y, src.w, src.h);
        glUniform4f(P->uCanvas, canvas.x, canvas.y, scale, 0);
        glUniform4f(P->uTexrect, rect[0], rect[1], rect[2], rect[3]);
        glUniform4fv(P->uParams, 4, fx.params);
        glBindVertexArray(M.vao);
        glDrawElements(GL_TRIANGLES, M.count, GL_UNSIGNED_INT, nullptr);

        glBindVertexArray(oVao);
        glBindBuffer(GL_ARRAY_BUFFER, oVbo);
        glUseProgram(oProg);
        glBindTexture(GL_TEXTURE_2D, oTex);
        glActiveTexture(oActive);
        glBlendFuncSeparate(oSrcRgb, oDstRgb, oSrcA, oDstA);
        oBlend ? glEnable(GL_BLEND) : glDisable(GL_BLEND);
        oScissor ? glEnable(GL_SCISSOR_TEST) : glDisable(GL_SCISSOR_TEST);
        oDepth ? glEnable(GL_DEPTH_TEST) : glDisable(GL_DEPTH_TEST);
        oCull ? glEnable(GL_CULL_FACE) : glDisable(GL_CULL_FACE);
        glViewport(oVp[0], oVp[1], oVp[2], oVp[3]);
    }

    std::shared_ptr<SFx> m_fx;
};

static std::string addressOf(PHLWINDOW w) {
    return std::format("0x{:x}", rc<uintptr_t>(w.get()));
}

static PHLWINDOW findWindow(const char* addr) {
    for (const auto& w : Desktop::windowState()->windows())
        if (w && addressOf(w) == addr)
            return w;
    return nullptr;
}

static void tick() {
    bool any = false;
    const auto now = Clock::now();
    for (auto& fx : g_fx) {
        if (fx->state == EState::DONE)
            continue;
        if (fx->state == EState::RUN && fx->reverse && fx->sent)
            continue;
        any = true;
        if (fx->state == EState::HOLD && now > fx->deadline) {
            fx->state = EState::DONE;
            damage(*fx);
            continue;
        }
        if (fx->state == EState::RUN) {
            if (now - fx->t0 >= std::chrono::milliseconds(fx->durationMs)) {
                if (fx->reverse) {
                    trace(*fx, "animation terminee");
                    fx->sent     = true;
                    fx->deadline = now + std::chrono::milliseconds(HOLD_MS * 40);
                    if (g_holdTimer)
                        g_holdTimer->updateTimeout(std::chrono::milliseconds(HOLD_MS * 40 + 10));
                    damage(*fx);
                    sendFinished(*fx);
                    continue;
                }
                fx->state = EState::DONE;
                damage(*fx);
                sendFinished(*fx);
                continue;
            }
        }
        damage(*fx);
    }
    std::erase_if(g_fx, [](const auto& f) { return f->state == EState::DONE && !f->res; });
    if (any && Animation::mgr())
        Animation::mgr()->requestTick();
}

static void expireHeld() {
    const auto now  = Clock::now();
    bool       more = false;
    for (auto& fx : g_fx) {
        if (fx->state != EState::RUN || !fx->reverse || !fx->sent || fx->hidden)
            continue;
        if (now < fx->deadline) {
            more = true;
            continue;
        }
        trace(*fx, "fin: jamais cachee (delai)");
        fx->state = EState::DONE;
        damage(*fx);
    }
    if (more && g_holdTimer)
        g_holdTimer->updateTimeout(std::chrono::seconds(1));
}

static void onMove(PHLWINDOW w, PHLWORKSPACE ws) {
    if (!w || !ws || ws->visible())
        return;
    for (auto& fx : g_fx)
        if (fx->state != EState::DONE && fx->reverse && !fx->hidden && fx->window.lock() == w) {
            fx->hidden = true;
            trace(*fx, "cachee");
        }
}

static std::shared_ptr<SFx> attach(PHLWINDOW w, EState st) {
    auto fx    = std::make_shared<SFx>();
    fx->window = w;
    fx->state  = st;
    fx->deadline = Clock::now() + std::chrono::milliseconds(HOLD_MS);
    w->effects().transformers()->emplace<CFxTransformer>(fx);
    g_fx.push_back(fx);
    damage(*fx);
    if (Animation::mgr())
        Animation::mgr()->requestTick();
    return fx;
}

static std::shared_ptr<SFx>* fxOf(wl_resource* r) {
    return static_cast<std::shared_ptr<SFx>*>(wl_resource_get_user_data(r));
}

static void fxDestroyRes(wl_resource* r) {
    auto* p = fxOf(r);
    if (p && *p) {
        (*p)->res = nullptr;
        if ((*p)->state != EState::DONE) {
            trace(**p, "fin: client detruit");
            (*p)->state = EState::DONE;
            damage(**p);
        }
    }
    delete p;
}

static void fxDestroy(wl_client*, wl_resource* r) { wl_resource_destroy(r); }

static void fxSetProgram(wl_client*, wl_resource* r, const char* v, const char* f, uint32_t cols, uint32_t rows) {
    auto& fx = **fxOf(r);
    if (cols < 1 || cols > 128 || rows < 1 || rows > 128) {
        fail(fx, LICKINTOSH_WINDOW_FX_V1_FAILURE_INVALID, "cols/rows hors 1..128");
        return;
    }
    fx.vertex = v;
    fx.fragment = f;
    fx.cols = cols;
    fx.rows = rows;
    fx.programReady = true;
}

static void fxSetParams(wl_client*, wl_resource* r, wl_array* a) {
    auto& fx = **fxOf(r);
    std::memset(fx.params, 0, sizeof fx.params);
    std::memcpy(fx.params, a->data, std::min<size_t>(a->size, sizeof fx.params));
}

static void fxSetMargins(wl_client*, wl_resource* r, wl_fixed_t l, wl_fixed_t t, wl_fixed_t rt, wl_fixed_t b) {
    auto& fx = **fxOf(r);
    fx.margins[0] = wl_fixed_to_double(l);
    fx.margins[1] = wl_fixed_to_double(t);
    fx.margins[2] = wl_fixed_to_double(rt);
    fx.margins[3] = wl_fixed_to_double(b);
}

static void fxStart(wl_client*, wl_resource* r, uint32_t ms, uint32_t reverse) {
    auto& fx      = **fxOf(r);
    if (fx.state == EState::DONE)
        return;
    fx.durationMs = std::max<uint32_t>(ms, 1);
    fx.reverse    = reverse;
    fx.t0         = Clock::now();
    fx.state      = fx.programReady ? EState::RUN : EState::DONE;
    trace(fx, "depart 1.1");
    damage(fx);
    if (Animation::mgr())
        Animation::mgr()->requestTick();
}

static void fxRelease(wl_client*, wl_resource* r) {
    auto& fx = **fxOf(r);
    if (fx.state != EState::DONE) {
        trace(fx, "fin: liberee par le client");
        fx.state = EState::DONE;
        damage(fx);
    }
}

static const struct lickintosh_window_fx_v1_interface FX_IMPL = {
    .destroy = fxDestroy, .set_program = fxSetProgram, .set_params = fxSetParams, .set_margins = fxSetMargins, .start = fxStart, .release = fxRelease,
};

static void mgrDestroyRes(wl_resource* r) { std::erase(g_watchers, r); }
static void mgrDestroy(wl_client*, wl_resource* r) { wl_resource_destroy(r); }
static void mgrWatch(wl_client*, wl_resource* r) {
    if (std::find(g_watchers.begin(), g_watchers.end(), r) == g_watchers.end())
        g_watchers.push_back(r);
}

static void mgrGetFx(wl_client* client, wl_resource* mgr, uint32_t id, const char* address) {
    wl_resource* res = wl_resource_create(client, &lickintosh_window_fx_v1_interface, wl_resource_get_version(mgr), id);
    if (!res) {
        wl_client_post_no_memory(client);
        return;
    }
    auto w = findWindow(address);
    if (!w) {
        auto* holder = new std::shared_ptr<SFx>(std::make_shared<SFx>());
        (*holder)->res = res;
        wl_resource_set_implementation(res, &FX_IMPL, holder, fxDestroyRes);
        fail(**holder, LICKINTOSH_WINDOW_FX_V1_FAILURE_NO_WINDOW, "fenêtre introuvable");
        return;
    }
    std::shared_ptr<SFx> fx;
    for (auto& f : g_fx)
        if (f->state != EState::DONE && !f->res && f->window.lock() == w) {
            fx = f;
            break;
        }
    if (!fx)
        fx = attach(w, EState::HOLD);
    fx->res = res;
    fx->deadline = Clock::now() + std::chrono::milliseconds(HOLD_MS);
    wl_resource_set_implementation(res, &FX_IMPL, new std::shared_ptr<SFx>(fx), fxDestroyRes);
}

static const struct lickintosh_window_fx_manager_v1_interface MGR_IMPL = {.destroy = mgrDestroy, .watch_windows = mgrWatch, .get_window_fx = mgrGetFx};

static void bindMgr(wl_client* client, void*, uint32_t version, uint32_t id) {
    wl_resource* res = wl_resource_create(client, &lickintosh_window_fx_manager_v1_interface, version, id);
    if (!res) {
        wl_client_post_no_memory(client);
        return;
    }
    if (!clientAuthorized(client)) {
        wl_resource_post_error(res, LICKINTOSH_WINDOW_FX_MANAGER_V1_ERROR_UNAUTHORIZED, "processus non autorisé");
        return;
    }
    wl_resource_set_implementation(res, &MGR_IMPL, nullptr, mgrDestroyRes);
}

static void onOpen(PHLWINDOW w) {
    if (g_watchers.empty() || !w)
        return;
    attach(w, EState::HOLD);
    const auto m   = w->m_monitor.lock();
    const auto box = w->getWindowMainSurfaceBox();
    const auto cls = std::string(w->metadata().appID());
    const auto adr = addressOf(w);
    const auto out = m ? m->m_name : std::string();
    const auto bx  = m ? box.x - m->m_position.x : box.x;
    const auto by  = m ? box.y - m->m_position.y : box.y;
    for (auto* r : g_watchers) {
        lickintosh_window_fx_manager_v1_send_window_opened(r, adr.c_str(), cls.c_str(), out.c_str(), wl_fixed_from_double(bx), wl_fixed_from_double(by), wl_fixed_from_double(box.w),
                                                           wl_fixed_from_double(box.h));
        wl_client_flush(wl_resource_get_client(r));
    }
}

void windowFxInit() {
    g_fxGlobal = wl_global_create(g_pCompositor->m_wlDisplay, &lickintosh_window_fx_manager_v1_interface, 1, nullptr, bindMgr);
    g_tickL    = Event::bus()->m_events.tick.listen([] { tick(); });
    g_openL    = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) { onOpen(w); });
    g_moveL    = Event::bus()->m_events.window.moveToWorkspace.listen([](PHLWINDOW w, PHLWORKSPACE ws) { onMove(w, ws); });
    g_holdTimer = makeShared<CEventLoopTimer>(std::nullopt, [](SP<CEventLoopTimer>, void*) { expireHeld(); }, nullptr);
    g_pEventLoopManager->addTimer(g_holdTimer);
}

void windowFxExit() {
    g_tickL.reset();
    g_openL.reset();
    g_moveL.reset();
    if (g_holdTimer) {
        g_holdTimer->cancel();
        g_pEventLoopManager->removeTimer(g_holdTimer);
        g_holdTimer.reset();
    }
    for (auto& f : g_fx) {
        if (f->res)
            lickintosh_window_fx_v1_send_failed(f->res, LICKINTOSH_WINDOW_FX_V1_FAILURE_INVALID, "plugin déchargé");
        f->state = EState::DONE;
    }
    g_fx.clear();
    if (g_fxGlobal) {
        wl_global_destroy(g_fxGlobal);
        g_fxGlobal = nullptr;
    }
    if (Render::GL::g_pHyprOpenGL)
        Render::GL::g_pHyprOpenGL->makeEGLCurrent();
    for (auto& [k, p] : g_programs)
        if (p.prog)
            glDeleteProgram(p.prog);
    for (auto& [k, m] : g_meshes) {
        glDeleteVertexArrays(1, &m.vao);
        glDeleteBuffers(1, &m.vbo);
        glDeleteBuffers(1, &m.ebo);
    }
    g_programs.clear();
    g_meshes.clear();
}
