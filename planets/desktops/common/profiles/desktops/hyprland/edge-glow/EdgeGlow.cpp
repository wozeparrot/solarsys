#include "EdgeGlow.hpp"

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowMetadata.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/output/Damage.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/Shader.hpp>
#include <hyprland/src/render/Texture.hpp>
#include <hyprland/src/protocols/types/SurfaceState.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/debug/log/Logger.hpp>
#include <set>
#include "Shaders.hpp"

using Render::ITexture;
using Render::TEXTURE_EXTERNAL;

extern HANDLE PHANDLE;

// ── CGlowPassElement::draw — called by the render pass during execution ──────

std::vector<UP<IPassElement>> CGlowPassElement::draw(Render::CRenderContext& ctx) {
    m_data.deco->render(
        ctx,
        m_data.monitor,
        m_data.a,
        m_data.presentation);
    return {};
}

// ── Shader globals ───────────────────────────────────────────────────────────

static SP<CShader> g_pGlowShader;
static SP<CShader> g_pGlowShaderExt;
static GLuint g_vao      = 0;
static bool   g_compiled = false;

static GLint g_locProj = -1, g_locTex = -1;
static GLint g_locGlowSize = -1, g_locWinTL = -1, g_locWinBR = -1;
static GLint g_locRange = -1, g_locPower = -1, g_locRounding = -1, g_locAlpha = -1;

static GLint g_locProjExt = -1, g_locTexExt = -1;
static GLint g_locGlowSizeExt = -1, g_locWinTLExt = -1, g_locWinBRExt = -1;
static GLint g_locRangeExt = -1, g_locPowerExt = -1, g_locRoundingExt = -1, g_locAlphaExt = -1;

static void ensureShaders() {
    if (g_compiled)
        return;
    g_compiled = true;

    g_pGlowShader = makeShared<CShader>();
    if (!g_pGlowShader->createProgram(GLOW_VERT, glowFragSource(false))) {
        g_pGlowShader.reset();
        return;
    }

    GLuint prog = g_pGlowShader->program();
    g_locProj     = glGetUniformLocation(prog, "proj");
    g_locTex      = glGetUniformLocation(prog, "tex");
    g_locGlowSize = glGetUniformLocation(prog, "glowSize");
    g_locWinTL    = glGetUniformLocation(prog, "winTL");
    g_locWinBR    = glGetUniformLocation(prog, "winBR");
    g_locRange    = glGetUniformLocation(prog, "range");
    g_locPower    = glGetUniformLocation(prog, "power");
    g_locRounding = glGetUniformLocation(prog, "rounding");
    g_locAlpha    = glGetUniformLocation(prog, "alpha");

    g_pGlowShaderExt = makeShared<CShader>();
    if (g_pGlowShaderExt->createProgram(GLOW_VERT, glowFragSource(true))) {
        GLuint progExt = g_pGlowShaderExt->program();
        g_locProjExt     = glGetUniformLocation(progExt, "proj");
        g_locTexExt      = glGetUniformLocation(progExt, "tex");
        g_locGlowSizeExt = glGetUniformLocation(progExt, "glowSize");
        g_locWinTLExt    = glGetUniformLocation(progExt, "winTL");
        g_locWinBRExt    = glGetUniformLocation(progExt, "winBR");
        g_locRangeExt    = glGetUniformLocation(progExt, "range");
        g_locPowerExt    = glGetUniformLocation(progExt, "power");
        g_locRoundingExt = glGetUniformLocation(progExt, "rounding");
        g_locAlphaExt    = glGetUniformLocation(progExt, "alpha");
    } else {
        g_pGlowShaderExt.reset();
    }

    // Create VAO with position + UV VBOs
    const float positions[] = { 0,0, 0,1, 1,0, 1,1 };
    const float uvs[]       = { 0,0, 0,1, 1,0, 1,1 };

    GLint posLoc = glGetAttribLocation(prog, "posAttrib");
    GLint texLoc = glGetAttribLocation(prog, "texAttrib");

    glGenVertexArrays(1, &g_vao);
    glBindVertexArray(g_vao);

    if (posLoc >= 0) {
        GLuint posVbo = 0;
        glGenBuffers(1, &posVbo);
        glBindBuffer(GL_ARRAY_BUFFER, posVbo);
        glBufferData(GL_ARRAY_BUFFER, sizeof(positions), positions, GL_STATIC_DRAW);
        glEnableVertexAttribArray(posLoc);
        glVertexAttribPointer(posLoc, 2, GL_FLOAT, GL_FALSE, 0, nullptr);
    }

    if (texLoc >= 0) {
        GLuint uvVbo = 0;
        glGenBuffers(1, &uvVbo);
        glBindBuffer(GL_ARRAY_BUFFER, uvVbo);
        glBufferData(GL_ARRAY_BUFFER, sizeof(uvs), uvs, GL_STATIC_DRAW);
        glEnableVertexAttribArray(texLoc);
        glVertexAttribPointer(texLoc, 2, GL_FLOAT, GL_FALSE, 0, nullptr);
    }

    glBindVertexArray(0);
    glBindBuffer(GL_ARRAY_BUFFER, 0);
}

// ── Subsurface texture helper ─────────────────────────────────────────────────

static SP<ITexture> getWindowTexture(PHLWINDOW window) {
    auto res = window->resource();
    if (!res)
        return nullptr;

    // Walk the full surface tree (toplevel + subsurfaces) and pick the
    // largest texture.  This handles both simple single-surface clients
    // and subsurface-heavy apps like Firefox / Thunderbird whose toplevel
    // surface may only carry a tiny placeholder buffer.
    SP<ITexture> best;
    double       bestArea = 0;
    int          surfCount = 0, texCount = 0;
    res->breadthfirst([&](SP<CWLSurfaceResource> surf, const Vector2D& offset, void*) {
        surfCount++;
        auto tex = surf->m_current.texture;
        if (!tex)
            return;
        texCount++;
        double area = surf->m_current.size.x * surf->m_current.size.y;
        if (area > bestArea) {
            bestArea = area;
            best     = tex;
        }
    }, nullptr);

    if (!best) {
        static std::set<std::string> s_seenNoTex;
        if (!s_seenNoTex.contains(window->metadata().appID())) {
            s_seenNoTex.insert(window->metadata().appID());
            HyprlandAPI::addNotification(PHANDLE,
                std::format("[edge-glow] no texture: surfs={} withTex={} class={}",
                    surfCount, texCount, window->metadata().appID()),
                CHyprColor{1.0, 0.5, 0.0, 1.0}, 5000);
        }
    }
    return best;
}

// ── IHyprWindowDecoration ────────────────────────────────────────────────────

CEdgeGlow::CEdgeGlow(PHLWINDOW pWindow) : IHyprWindowDecoration(pWindow), m_pWindow(pWindow) {}

CEdgeGlow::~CEdgeGlow() {}

SDecorationPositioningInfo CEdgeGlow::getPositioningInfo() {
    SDecorationPositioningInfo info;
    info.policy         = DECORATION_POSITION_ABSOLUTE;
    info.priority       = 1000;
    info.reserved       = false;
    info.desiredExtents = {{24, 24}, {24, 24}};
    return info;
}

void CEdgeGlow::onPositioningReply(const SDecorationPositioningReply& data) {}

eDecorationType CEdgeGlow::getDecorationType() {
    return DECORATION_CUSTOM;
}

void CEdgeGlow::updateWindow(PHLWINDOW pWindow) {
    damageEntire();
}

void CEdgeGlow::damageEntire() {
    const auto PWINDOW = m_pWindow.lock();
    if (!PWINDOW || !PWINDOW->mapped())
        return;

    const int range = g_pRangeValue->value();

    auto pos = PWINDOW->positionAnimation()->value();
    auto siz = PWINDOW->sizeAnimation()->value();
    CBox dmg = {pos.x - range, pos.y - range,
                siz.x + 2 * range, siz.y + 2 * range};
    Monitor::Damage::box(dmg);

    if (m_lastDamageBox.w > 0 && m_lastDamageBox.h > 0)
        Monitor::Damage::box(m_lastDamageBox);

    m_lastDamageBox = dmg;
}

eDecorationLayer CEdgeGlow::getDecorationLayer() {
    return DECORATION_LAYER_BOTTOM;
}

uint64_t CEdgeGlow::getDecorationFlags() {
    return DECORATION_PART_OF_MAIN_WINDOW | DECORATION_NON_SOLID;
}

// draw() enqueues a pass element — rendered via CGlowPassElement::draw()
void CEdgeGlow::draw(Render::CRenderContext& ctx, PHLMONITOR pMonitor, float const& a, const Render::SWindowRenderPresentation& presentation) {
    const auto PWINDOW = m_pWindow.lock();
    if (!PWINDOW || !PWINDOW->mapped())
        return;

    const auto& fs = Desktop::focusState();
    if (!fs || PWINDOW != fs->window()) {
        // Focus moved away — damage glow area once to clear the old glow
        if (m_wasGlowing) {
            m_wasGlowing = false;
            damageEntire();
        }
        return;
    }

    m_wasGlowing = true;

    {
        static std::set<std::string> s_seenDraw;
        if (!s_seenDraw.contains(PWINDOW->metadata().appID())) {
            s_seenDraw.insert(PWINDOW->metadata().appID());
            HyprlandAPI::addNotification(PHANDLE,
                std::format("[edge-glow] draw() focused class={}", PWINDOW->metadata().appID()),
                CHyprColor{0.2, 0.6, 1.0, 1.0}, 3000);
        }
    }

    ensureShaders();
    if (!g_pGlowShader || !g_vao)
        return;

    CGlowPassElement::SGlowData data;
    data.deco         = this;
    data.monitor      = pMonitor;
    data.a            = a;
    data.presentation = presentation;
    Render::IHyprRenderer::addPassElement(ctx, makeUnique<CGlowPassElement>(data));
}

// render() does the actual GL work — called from CGlowPassElement::draw()
void CEdgeGlow::render(Render::CRenderContext& ctx, PHLMONITOR pMonitor, float const& a, const Render::SWindowRenderPresentation& presentation) {
    const auto PWINDOW = m_pWindow.lock();
    if (!PWINDOW || !pMonitor)
        return;

    const int   range     = g_pRangeValue->value();
    const float power     = g_pPowerValue->value();
    const float glowAlpha = g_pAlphaValue->value();

    CBox windowBox = {PWINDOW->positionAnimation()->value().x, PWINDOW->positionAnimation()->value().y,
                      PWINDOW->sizeAnimation()->value().x, PWINDOW->sizeAnimation()->value().y};

    // presentation snapshot owned by the draw data — safe to read at pass time
    const auto WORKSPACEOFFSET = presentation.workspaceOffset;

    float scaledRange = range * pMonitor->m_scale;

    CBox glowBox = windowBox;
    glowBox.translate(-pMonitor->m_position + WORKSPACEOFFSET);
    glowBox.translate(presentation.floatingOffset);
    glowBox.scale(pMonitor->m_scale).round();
    glowBox.x -= std::round(scaledRange);
    glowBox.y -= std::round(scaledRange);
    glowBox.w += 2 * std::round(scaledRange);
    glowBox.h += 2 * std::round(scaledRange);

    ctx.m_data.renderModif.applyToBox(glowBox);

    if (glowBox.w < 1 || glowBox.h < 1)
        return;

    auto tex = getWindowTexture(PWINDOW);
    if (!tex)
        return;

    bool isExternal = (tex->m_type == TEXTURE_EXTERNAL);
    auto& shader    = isExternal ? g_pGlowShaderExt : g_pGlowShader;
    if (!shader)
        return;

    GLuint prog        = shader->program();
    GLint locProj      = isExternal ? g_locProjExt      : g_locProj;
    GLint locTex       = isExternal ? g_locTexExt        : g_locTex;
    GLint locGlowSize  = isExternal ? g_locGlowSizeExt   : g_locGlowSize;
    GLint locWinTL     = isExternal ? g_locWinTLExt      : g_locWinTL;
    GLint locWinBR     = isExternal ? g_locWinBRExt      : g_locWinBR;
    GLint locRange     = isExternal ? g_locRangeExt      : g_locRange;
    GLint locPower     = isExternal ? g_locPowerExt      : g_locPower;
    GLint locRounding  = isExternal ? g_locRoundingExt   : g_locRounding;
    GLint locAlpha     = isExternal ? g_locAlphaExt      : g_locAlpha;

    Mat3x3 glMatrix = Render::renderer()->projectBoxToTarget(ctx, glowBox);

    float roundingPx = PWINDOW->presentation().rounding().max() * pMonitor->m_scale;
    float roundedRange = std::round(scaledRange);
    float overlap = 2.0f;
    float winL = roundedRange + overlap;
    float winT = roundedRange + overlap;
    float winR = glowBox.w - roundedRange - overlap;
    float winB = glowBox.h - roundedRange - overlap;

    GLint prevProg = 0;
    glGetIntegerv(GL_CURRENT_PROGRAM, &prevProg);
    GLint prevVao = 0;
    glGetIntegerv(GL_VERTEX_ARRAY_BINDING, &prevVao);

    glActiveTexture(GL_TEXTURE0);
    tex->bind();

    glUseProgram(prog);

    auto mat = glMatrix.getMatrix();
    glUniformMatrix3fv(locProj, 1, GL_TRUE, mat.data());
    glUniform1i(locTex, 0);
    glUniform2f(locGlowSize, glowBox.w, glowBox.h);
    glUniform2f(locWinTL, winL, winT);
    glUniform2f(locWinBR, winR, winB);
    glUniform1f(locRange, roundedRange);
    glUniform1f(locPower, power);
    glUniform1f(locRounding, roundingPx);
    glUniform1f(locAlpha, glowAlpha * a);

    Render::renderer()->blend(true);

    glBindVertexArray(g_vao);
    glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);

    glBindVertexArray(prevVao);
    glUseProgram(prevProg);
    tex->unbind();
}
