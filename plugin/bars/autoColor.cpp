#include "autoColor.hpp"

#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/gl/GLTexture.hpp>
#include <hyprland/src/desktop/view/WLSurface.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>

#include <GLES3/gl32.h>
#include <string>

namespace {
    struct SProbe {
        GLuint program = 0;
        GLint  tex = -1, points = -1;
    };

    SProbe g_probe2D, g_probeExternal;
    GLuint g_fbo = 0, g_target = 0, g_vao = 0;

    GLuint compile(GLenum type, const std::string& source) {
        const GLuint shader = glCreateShader(type);
        const char*  text   = source.c_str();
        glShaderSource(shader, 1, &text, nullptr);
        glCompileShader(shader);
        GLint ok = 0;
        glGetShaderiv(shader, GL_COMPILE_STATUS, &ok);
        if (ok)
            return shader;
        glDeleteShader(shader);
        return 0;
    }

    bool build(SProbe& probe, bool external) {
        if (probe.program)
            return true;
        const std::string vertex = "#version 300 es\nvoid main() { vec2 p = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2); gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0); }";
        std::string       fragment = "#version 300 es\n";
        if (external)
            fragment += "#extension GL_OES_EGL_image_external_essl3 : require\n";
        fragment += "precision highp float;\n";
        fragment += external ? "uniform samplerExternalOES tex;\n" : "uniform sampler2D tex;\n";
        fragment += "uniform vec2 points[3];\nout vec4 color;\nvoid main() { color = texture(tex, points[int(gl_FragCoord.x)]); }";

        const GLuint vs = compile(GL_VERTEX_SHADER, vertex);
        const GLuint fs = compile(GL_FRAGMENT_SHADER, fragment);
        if (vs && fs) {
            probe.program = glCreateProgram();
            glAttachShader(probe.program, vs);
            glAttachShader(probe.program, fs);
            glLinkProgram(probe.program);
            GLint ok = 0;
            glGetProgramiv(probe.program, GL_LINK_STATUS, &ok);
            if (!ok) {
                glDeleteProgram(probe.program);
                probe.program = 0;
            }
        }
        glDeleteShader(vs);
        glDeleteShader(fs);
        if (!probe.program)
            return false;
        probe.tex    = glGetUniformLocation(probe.program, "tex");
        probe.points = glGetUniformLocation(probe.program, "points");
        return true;
    }

    bool near(const unsigned char* a, const unsigned char* b) {
        for (int i = 0; i < 4; ++i)
            if (std::abs(a[i] - b[i]) > 4)
                return false;
        return true;
    }
}

std::optional<CHyprColor> sampleWindowTopColor(PHLWINDOW window) {
    if (!window || !window->wlSurface() || !window->wlSurface()->resource())
        return std::nullopt;

    const auto SURFACE = window->wlSurface()->resource();
    const auto TEXTURE = dc<Render::GL::CGLTexture*>(SURFACE->m_current.texture.get());
    const auto SIZE    = SURFACE->m_current.size;
    if (!TEXTURE || !TEXTURE->m_texID || SIZE.x < 8 || SIZE.y < 8)
        return std::nullopt;

    GLint oProgram, oFbo, oReadFbo, oViewport[4], oActive, oTex, oVao;
    glGetIntegerv(GL_CURRENT_PROGRAM, &oProgram);
    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &oFbo);
    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &oReadFbo);
    glGetIntegerv(GL_VIEWPORT, oViewport);
    glGetIntegerv(GL_VERTEX_ARRAY_BINDING, &oVao);
    glGetIntegerv(GL_ACTIVE_TEXTURE, &oActive);
    glActiveTexture(GL_TEXTURE0);
    GLint oExternal;
    glGetIntegerv(GL_TEXTURE_BINDING_2D, &oTex);
    glGetIntegerv(GL_TEXTURE_BINDING_EXTERNAL_OES, &oExternal);
    glBindTexture(GL_TEXTURE_EXTERNAL_OES, 0);
    TEXTURE->bind();
    GLint bound = 0;
    glGetIntegerv(GL_TEXTURE_BINDING_EXTERNAL_OES, &bound);
    const bool   EXTERNAL = sc<GLuint>(bound) == TEXTURE->m_texID;
    const GLenum TARGET   = EXTERNAL ? GL_TEXTURE_EXTERNAL_OES : GL_TEXTURE_2D;
    const GLboolean oBlend = glIsEnabled(GL_BLEND), oScissor = glIsEnabled(GL_SCISSOR_TEST), oStencil = glIsEnabled(GL_STENCIL_TEST);

    std::optional<CHyprColor> result;
    SProbe&                   probe = EXTERNAL ? g_probeExternal : g_probe2D;

    if (build(probe, EXTERNAL)) {
        if (!g_fbo) {
            GLint previous;
            glGetIntegerv(GL_TEXTURE_BINDING_2D, &previous);
            glGenTextures(1, &g_target);
            glBindTexture(GL_TEXTURE_2D, g_target);
            glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, 3, 1, 0, GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
            glBindTexture(GL_TEXTURE_2D, previous);
            glGenFramebuffers(1, &g_fbo);
            glBindFramebuffer(GL_FRAMEBUFFER, g_fbo);
            glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, g_target, 0);
            glGenVertexArrays(1, &g_vao);
        }

        const auto   GEOMETRY = window->size(Desktop::View::IGeometric::GEOMETRIC_CURRENT);
        const double offsetX  = std::max(0.0, (SIZE.x - GEOMETRY.x) / 2.0);
        const double offsetY  = std::max(0.0, (SIZE.y - GEOMETRY.y) / 2.0);
        const double width    = std::min(SIZE.x, GEOMETRY.x);
        const float  v        = (offsetY + 3.0) / SIZE.y;
        const float  points[6] = {float((offsetX + 6.0) / SIZE.x), v, float((offsetX + width * 0.5) / SIZE.x), v, float((offsetX + width - 6.0) / SIZE.x), v};

        glBindFramebuffer(GL_FRAMEBUFFER, g_fbo);
        glViewport(0, 0, 3, 1);
        glDisable(GL_BLEND);
        glDisable(GL_SCISSOR_TEST);
        glDisable(GL_STENCIL_TEST);
        glUseProgram(probe.program);
        glBindTexture(TARGET, TEXTURE->m_texID);
        glUniform1i(probe.tex, 0);
        glUniform2fv(probe.points, 3, points);
        glBindVertexArray(g_vao);
        glDrawArrays(GL_TRIANGLES, 0, 3);

        unsigned char px[12] = {};
        glReadPixels(0, 0, 3, 1, GL_RGBA, GL_UNSIGNED_BYTE, px);

        const unsigned char* chosen = near(px, px + 4) || near(px, px + 8) ? px : px + 4;
        if (near(px + 4, px + 8))
            chosen = px + 4;
        if (chosen[3] > 12) {
            const float a = chosen[3] / 255.F;
            result        = CHyprColor(std::min(1.F, chosen[0] / 255.F / a), std::min(1.F, chosen[1] / 255.F / a), std::min(1.F, chosen[2] / 255.F / a), a);
        }
    }

    glBindTexture(GL_TEXTURE_2D, oTex);
    glBindTexture(GL_TEXTURE_EXTERNAL_OES, oExternal);
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER, oFbo);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, oReadFbo);
    glViewport(oViewport[0], oViewport[1], oViewport[2], oViewport[3]);
    glBindVertexArray(oVao);
    glUseProgram(oProgram);
    glActiveTexture(oActive);
    if (oBlend)
        glEnable(GL_BLEND);
    if (oScissor)
        glEnable(GL_SCISSOR_TEST);
    if (oStencil)
        glEnable(GL_STENCIL_TEST);

    return result;
}

void destroyAutoColor() {
    if (Render::GL::g_pHyprOpenGL)
        Render::GL::g_pHyprOpenGL->makeEGLCurrent();
    for (auto* probe : {&g_probe2D, &g_probeExternal}) {
        if (probe->program)
            glDeleteProgram(probe->program);
        *probe = {};
    }
    if (g_fbo) {
        glDeleteFramebuffers(1, &g_fbo);
        glDeleteTextures(1, &g_target);
        glDeleteVertexArrays(1, &g_vao);
        g_fbo = g_target = g_vao = 0;
    }
}
