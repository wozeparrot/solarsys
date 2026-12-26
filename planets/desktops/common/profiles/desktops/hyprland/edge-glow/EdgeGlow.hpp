#pragma once

#include <hyprland/src/render/decorations/IHyprWindowDecoration.hpp>
#include <hyprland/src/render/pass/PassElement.hpp>
#include <hyprland/src/render/WindowRenderPresentation.hpp>
#include <hyprland/src/config/values/types/IntValue.hpp>
#include <hyprland/src/config/values/types/FloatValue.hpp>

// defined in main.cpp; live config values kept in sync by hyprland
extern SP<Config::Values::CIntValue>   g_pRangeValue;
extern SP<Config::Values::CFloatValue> g_pPowerValue;
extern SP<Config::Values::CFloatValue> g_pAlphaValue;

class CEdgeGlow : public IHyprWindowDecoration {
  public:
    CEdgeGlow(PHLWINDOW pWindow);
    virtual ~CEdgeGlow();

    SDecorationPositioningInfo              getPositioningInfo() override;
    void                                    onPositioningReply(const SDecorationPositioningReply& data) override;
    void                                    draw(Render::CRenderContext& ctx, PHLMONITOR, float const& a, const Render::SWindowRenderPresentation& presentation) override;
    eDecorationType                         getDecorationType() override;
    void                                    updateWindow(PHLWINDOW) override;
    void                                    damageEntire() override;
    eDecorationLayer                        getDecorationLayer() override;
    uint64_t                                getDecorationFlags() override;

    void                                    render(Render::CRenderContext& ctx, PHLMONITOR, float const& a, const Render::SWindowRenderPresentation& presentation);

  private:
    PHLWINDOWREF                            m_pWindow;
    CBox                                    m_lastDamageBox;
    bool                                    m_wasGlowing = false;
};

// Pass element for the glow effect — uses EK_CUSTOM + virtual draw()
class CGlowPassElement : public IPassElement {
  public:
    struct SGlowData {
        CEdgeGlow*                       deco = nullptr;
        PHLMONITOR                       monitor = nullptr;
        float                            a    = 1.0f;
        Render::SWindowRenderPresentation presentation;
    };

    CGlowPassElement(const SGlowData& data) : m_data(data) {}
    virtual ~CGlowPassElement() = default;

    virtual std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override;
    virtual bool             needsLiveBlur(Render::CRenderContext& ctx) override { return false; }
    virtual bool             needsPrecomputeBlur(Render::CRenderContext& ctx) override { return false; }
    virtual bool             disableSimplification(Render::CRenderContext& ctx) override { return true; }
    virtual const char*      passName() override { return "CGlowPassElement"; }
    virtual ePassElementType type() override { return EK_CUSTOM; }

    SGlowData m_data;
};
