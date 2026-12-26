#define WLR_USE_UNSTABLE

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/debug/log/Logger.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/config/values/types/IntValue.hpp>
#include <hyprland/src/config/values/types/FloatValue.hpp>

#include "EdgeGlow.hpp"

HANDLE PHANDLE = nullptr;
// live config values (registered in PLUGIN_INIT, kept in sync by hyprland)
SP<Config::Values::CIntValue>   g_pRangeValue;
SP<Config::Values::CFloatValue> g_pPowerValue;
SP<Config::Values::CFloatValue> g_pAlphaValue;

static CHyprSignalListener g_windowOpenListener;

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    const std::string HASH = __hyprland_api_get_hash();

    if (HASH != __hyprland_api_get_client_hash()) {
        HyprlandAPI::addNotification(PHANDLE, "[edge-glow] version mismatch! reinstall the plugin.",
                                     CHyprColor{1.0, 0.2, 0.2, 1.0}, 5000);
        throw std::runtime_error("[edge-glow] version mismatch");
    }

    g_pRangeValue = makeShared<Config::Values::CIntValue>("plugin:edge-glow:range", "edge glow range in pixels", 24);
    g_pPowerValue = makeShared<Config::Values::CFloatValue>("plugin:edge-glow:power", "edge glow falloff power", 2.0);
    g_pAlphaValue = makeShared<Config::Values::CFloatValue>("plugin:edge-glow:alpha", "edge glow alpha", 0.8);

    HyprlandAPI::addConfigValueV2(PHANDLE, g_pRangeValue);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pPowerValue);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_pAlphaValue);

    g_windowOpenListener = Event::bus()->m_events.window.open.listen([](PHLWINDOW pWindow) {
        HyprlandAPI::addWindowDecoration(PHANDLE, pWindow, makeShared<CEdgeGlow>(pWindow));
    });

    for (auto& w : Desktop::windowState()->windows()) {
        if (!Desktop::View::validMapped(w))
            continue;
        HyprlandAPI::addWindowDecoration(PHANDLE, w, makeShared<CEdgeGlow>(w));
    }

    HyprlandAPI::addNotification(PHANDLE, "[edge-glow] loaded OK!",
                                 CHyprColor{0.2, 1.0, 0.2, 1.0}, 5000);

    return {"edge-glow", "Per-pixel window edge glow", "woze", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_windowOpenListener.reset();
    Log::logger()->log(Log::INFO, "[edge-glow] Plugin unloaded");
}
