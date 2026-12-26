-- Hyprland configuration (Lua)
-- Ported from the old hyprlang hyprland.conf; see https://wiki.hypr.land/Configuring/Start/

-- monitor config
hl.monitor({
  output = "",
  mode = "preferred",
  position = "auto",
  scale = 1,
})

hl.config({
  general = {
    gaps_in = 8,
    gaps_out = 16,
    border_size = 0,

    layout = "dwindle",

    allow_tearing = true,
  },

  decoration = {
    rounding = 16,

    blur = {
      enabled           = true,
      size              = 8,
      passes            = 1,
      new_optimizations = true,
      xray              = false,
      vibrancy          = 0.5,
      vibrancy_darkness = 0.5,
    },

    shadow = {
      enabled = false,
    },
  },

  input = {
    kb_layout = "us",
    repeat_rate = 50,
    repeat_delay = 300,
    follow_mouse = 2,
    force_no_accel = false,

    touchpad = {
      natural_scroll = false,
      disable_while_typing = false,
    },

    sensitivity = 0,
  },

  animations = {
    enabled = true,
  },

  master = {
    new_on_top = true,
    new_status = "inherit",
  },

  dwindle = {
    force_split = 2,
  },

  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    disable_autoreload = true,
    vrr = 1,

    enable_swallow = false,
    swallow_regex = "^(kitty)$",
    mouse_move_focuses_monitor = true,
    initial_workspace_tracking = true,
    allow_session_lock_restore = true,

    key_press_enables_dpms = true,

    enable_anr_dialog = false,
  },

  binds = {
      workspace_back_and_forth = false,
      allow_workspace_cycles = false,
      workspace_center_on = 1,
  },

  cursor = {
    inactive_timeout = 10,
  },
})

hl.animation({ leaf = "windows",    enabled = true, speed = 3, bezier = "default", style = "slide" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "default", style = "slide" })

--- workspace rules ---
hl.workspace_rule({ workspace = "w[tv1]", gaps_in = 0, gaps_out = 0, no_border = true, no_rounding = true })

--- window rules ---
hl.window_rule({ match = { title = "Picture-in-Picture" }, float = true })
hl.window_rule({ match = { float = true }, rounding = 16 })
hl.window_rule({ match = { class = "^(.*)$" }, immediate = true })

--- mouse bindings ---
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

--- touchpad gestures ---
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

--- key bindings ---
-- applications
hl.bind("SUPER + Return", hl.dsp.exec_cmd("uwsm app -- kitty -1"))
hl.bind("SUPER + B", hl.dsp.exec_cmd("uwsm app -- kitty -1 rmpc"))
hl.bind("SUPER + V", hl.dsp.exec_cmd("uwsm app -- wl-clipmanager"))
hl.bind("SUPER + D", hl.dsp.exec_cmd("uwsm app -- wl-launcher"))
hl.bind("SUPER + C", hl.dsp.exec_cmd("uwsm app -- wl-calc"))
hl.bind("SUPER + X", hl.dsp.exec_cmd("uwsm app -- wl-emoji"))
hl.bind("SUPER + Z", hl.dsp.exec_cmd("uwsm app -- wl-colorpicker"))
hl.bind("SUPER + space", hl.dsp.exec_cmd("fnottctl dismiss"))
hl.bind("SUPER + SHIFT + space", hl.dsp.exec_cmd("fnottctl actions"))
hl.bind("SUPER + N", hl.dsp.exec_cmd([[pkill -USR1 gpu-screen-reco && notify-send -t 2500 -u low "Replay Saved" "$(date +'%Y-%m-%d/Replay_%H-%M-%S.mkv')"]]))
hl.bind("XF86Launch3", hl.dsp.exec_cmd("wl-screenshot"))
hl.bind("SHIFT + XF86Launch3", hl.dsp.exec_cmd("wl-freeze-screenshot"))
hl.bind("Print", hl.dsp.exec_cmd("wl-screenshot"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("wl-freeze-screenshot"))
hl.bind("SUPER + SHIFT + L", hl.dsp.exec_cmd("hyprlock"))

-- media controls
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("pamixer -ui 5 && pamixer --get-volume > /tmp/wobpipe"))
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("pamixer -ud 5 && pamixer --get-volume > /tmp/wobpipe"))
hl.bind("XF86AudioMute", hl.dsp.exec_cmd([[pamixer -t && ( [ "$(pamixer --get-mute)" = "true" ] && echo 0 > /tmp/wobpipe ) || pamixer --get-volume > /tmp/wobpipe]]))
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("mpc prev"))
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("mpc next"))
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("mpc toggle"))
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("pamixer -t --source @DEFAULT_SOURCE@"))

-- brightness controls
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl s +5% && brightnessctl -m i | head -n1 | cut -d, -f4 | cut -d% -f1 > /tmp/wobpipe"))
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl s 5%- && brightnessctl -m i | head -n1 | cut -d, -f4 | cut -d% -f1 > /tmp/wobpipe"))

-- window controls
hl.bind("SUPER + Q", hl.dsp.window.close())
hl.bind("SUPER + S", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind("SUPER + P", hl.dsp.window.pin())

-- layout controls
hl.bind("SUPER + J", hl.dsp.window.cycle_next({ next = false }))
hl.bind("SUPER + K", hl.dsp.window.cycle_next())
hl.bind("SUPER + H", hl.dsp.layout("splitratio -0.05"))
hl.bind("SUPER + L", hl.dsp.layout("splitratio 0.05"))
hl.bind("SUPER + M", hl.dsp.layout("swapwithmaster"))
hl.bind("SUPER + M", hl.dsp.layout("movetoroot"))

-- monitor controls
hl.bind("SUPER + comma", hl.dsp.focus({ monitor = "-1" }))
hl.bind("SUPER + period", hl.dsp.focus({ monitor = "+1" }))

-- workspace controls
for i = 1, 10 do
  local key = i % 10 -- 10 maps to key 0
  hl.bind("SUPER + " .. key, hl.dsp.focus({ workspace = i, on_current_monitor = true }))
  hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = false }))
end

-- passthrough
hl.bind("SUPER + G", hl.dsp.submap("clean"))
hl.define_submap("clean", function()
  hl.bind("SUPER + G", hl.dsp.submap("reset"))
end)

-- gamemode
hl.bind("SUPER + F1", hl.dsp.exec_cmd("hyprland-gamemode"))

--- startup stuff ---
hl.on("hyprland.start", function()
  hl.exec_cmd("uwsm finalize")
  hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-size 24")
  hl.exec_cmd("xrdb ~/.Xresources")

  hl.exec_cmd("uwsm app -- wl-launch-wob")

  hl.exec_cmd("uwsm app -- wl-paste --type text --watch cliphist store")
  hl.exec_cmd("uwsm-app -- wl-paste --type image --watch cliphist store")
end)

--- environment ---
hl.env("AQ_DRM_DEVICES", "/dev/dri/egpu:/dev/dri/igpu")
--hl.env("AQ_TRACE", "1")

--- PER-OUTPUT GPU RENDERING (Phase B bring-up) --------------------------
--- each GPU composites the outputs it drives; no cross-link compositing.
--- needs the local mgpu-phase-a/mgpu-phase-b branches (see flake.nix).
--- start with this OFF for a behavior-identical baseline, then flip to "1".
--- with eGPU-primary, panels on the iGPU render locally; known caveat:
--- client buffers resident in eGPU VRAM can still appear black on the iGPU
--- panel (canImportFrom case; per-monitor dmabuf feedback is TODO).
--hl.env("AQ_MGPU_RENDER_OWN_GPU", "1")
