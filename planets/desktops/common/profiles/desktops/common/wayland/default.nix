{ config, pkgs, ... }:
{
  # home-manager config
  home-manager.users.woze = {
    home.packages = with pkgs; [
      bluetui
      cliphist
      fnott
      fuzzel
      gazelle.default
      grim
      hyprpicker.hyprpicker
      overskride
      pngquant
      slurp
      swappy
      wayfreeze
      wayvnc
      wob
      wofi
      wtype
      xrdb

      wdisplays
      wlr-randr

      ss.vulkan-hdr-layer

      (pkgs.writeShellScriptBin "wl-screenshot" ''
        grim -g "$(slurp)" - | swappy -f - -o - | pngquant -o - - | wl-copy -t 'image/png'
      '')

      (pkgs.writeShellScriptBin "wl-freeze-screenshot" ''
        TMP=$(mktemp /tmp/screenshot-XXXXXX.png)
        wayfreeze --after-freeze-cmd "grim -g \"\$(slurp)\" $TMP; kill \$PPID"
        swappy -f "$TMP" -o - | pngquant -o - - | wl-copy -t 'image/png'
        rm -f "$TMP"
      '')

      (pkgs.writeShellScriptBin "wl-launcher" ''
        pkill -9 rofi
        rofi -show drun
      '')

      (pkgs.writeShellScriptBin "wl-calc" ''
        pkill -9 rofi
        rofi -show calc
      '')

      (pkgs.writeShellScriptBin "wl-emoji" ''
        pkill -9 rofi
        rofi -show emoji
      '')

      (pkgs.writeShellScriptBin "wl-colorpicker" ''
        pkill -9 hyprpicker
        hyprpicker --no-fancy | wl-copy -n
      '')

      (pkgs.writeShellScriptBin "wl-clipmanager" ''
        pkill -9 rofi
        cliphist list | rofi -dmenu | cliphist decode | wl-copy
      '')

      (pkgs.writeShellScriptBin "wl-launch-wob" ''
        rm -f /tmp/wobpipe && mkfifo /tmp/wobpipe && tail -f /tmp/wobpipe | wob
      '')
    ];

    services.hyprpaper = {
      enable = true;
      package = pkgs.hyprpaper.hyprpaper;
      settings = {
        ipc = "on";
        splash = false;
      };
    };

    programs.hyprlock.enable = true;

    programs.rofi = {
      enable = true;
      package = pkgs.rofi;
      plugins = with pkgs; [
        rofi-calc
        rofi-emoji
      ];
      cycle = true;
      extraConfig = {
        # general settings
        modi = "drun,calc,emoji";
        case-sensitive = false;
        filter = "";
        scroll-method = 0;
        normalize-match = true;
        show-icons = true;
        icon-theme = "Papirus";
        window-format = "{w} · {c} · {t}";

        # matching settings
        matching = "normal";
        tokenize = true;

        # history settings
        disable-history = false;
        sorting-method = "normal";
        max-history-size = 50;

        # misc settings
        sort = false;
        threads = 0;
        click-to-exit = true;

        # display settings
        display-drun = "Apps";
        display-calc = "Calc";
        display-emoji = "Emoji";

        # drun settings
        drun-categories = "";
        drun-match-fields = "name,generic,exec,categories,keywords";
        drun-display-format = "{name}";
        drun-show-actions = false;
        drun-url-launcher = "xdg-open";
        drun-use-desktop-cache = false;
        drun-reload-desktop-cache = false;
      };
    };

    programs.ironbar = {
      enable = false;
      systemd = true;
      config = {
        monitors = {
          eDP-1 = {
            anchor_to_edges = true;
            position = "top";
            height = 30;
            autohide = 300;

            start = [
              {
                type = "focused";
                icon_size = 16;
              }
              {
                type = "tray";
              }
            ];

            center = [
              { type = "battery"; }
              { type = "volume"; }
              {
                type = "sys_info";
                format = [
                  "{cpu_percent}% "
                  "{memory_percent}% "
                ];
              }
              { type = "clock"; }
            ];

            end = [
              {
                type = "music";
                player_type = "mpd";
                marquee.enable = true;
                music_dir = "$HOME/music";
              }
            ];
          };
        };
      };
    };

    programs.waybar = {
      enable = true;
      systemd.enable = true;
      settings = [
        {
          layer = "top";
          start_hidden = true;
          position = "top";
          output = [
            "eDP-1"
            "eDP-2"
          ];

          height = 30;
          spacing = 0;
          margin-top = 0;
          margin-bottom = 0;

          modules-left = [
            "hyprland/window"
            "tray"
          ];
          modules-center = [
            "battery"
            "custom/powerdraw"
            "power-profiles-daemon"
            "wireplumber"
            "backlight"
            "cpu"
            "memory"
            "temperature"
            "custom/gpu-usage"
            # "custom/gpu-usage-2"
            "clock"
          ];
          modules-right = [
            "custom/media"
          ];

          "hyprland/window" = {
            format = "{}";
            max-length = 40;
          };

          "tray" = {
            icon-size = 15;
            spacing = 7;
            show-passive-items = true;
          };

          "battery" = {
            interval = 4;
            states = {
              warning = 30;
              critical = 15;
            };
            format = "{capacity}% {icon}";
            format-charging = "{capacity}% 󰂄";
            format-plugged = "{capacity}% ";
            format-alt = "{time} {icon}";
            format-icons = [
              " "
              " "
              " "
              " "
              " "
            ];
            tooltip = false;
          };

          "custom/powerdraw" = {
            interval = 2;
            exec = "${pkgs.coreutils}/bin/cat /sys/class/power_supply/BAT0/power_now | ${pkgs.gawk}/bin/awk '{ printf \"%.1f\", ($1/1000000) }'";
            format = "{}W ";
            tooltip = false;
          };

          "power-profiles-daemon" = {
            "format" = "{icon}";
            "tooltip-format" = "Power profile: {profile}\nDriver: {driver}";
            "tooltip" = true;
            "format-icons" = {
              "default" = "";
              "performance" = "";
              "balanced" = "";
              "power-saver" = "";
            };
          };

          "wireplumber" = {
            format = "{volume}% ";
            format-muted = "";
            on-click = "${pkgs.pwvucontrol}/bin/pwvucontrol";
            on-click-right = "${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_SINK@ toggle";
            tooltip = false;
          };

          "backlight" = {
            format = "{percent}% ";
            on-scroll-up = "${pkgs.brightnessctl}/bin/brightnessctl s +1%";
            on-scroll-down = "${pkgs.brightnessctl}/bin/brightnessctl s 1%-";
          };

          "cpu" = {
            interval = 2;
            format = "{usage}% ";
            tooltip = false;
          };

          "memory" = {
            interval = 2;
            format = "{}% ";
            tooltip = false;
          };

          "temperature" = {
            interval = 2;
            hwmon-path-abs = "/sys/devices/pci0000:00/0000:00:18.3/hwmon";
            input-filename = "temp1_input";
            format = "{temperatureC}°C ";
            tooltip = false;
          };

          "custom/gpu-usage" = {
            interval = 2;
            format = "{}% ";
            exec = "${pkgs.coreutils}/bin/cat /sys/class/drm/card1/device/gpu_busy_percent";
            tooltip = false;
          };

          "custom/gpu-usage-2" = {
            interval = 2;
            format = "{}% ";
            exec = "${pkgs.coreutils}/bin/cat /sys/class/drm/card2/device/gpu_busy_percent";
            tooltip = false;
          };

          "clock" = {
            interval = 1;
            format = "{:%H:%M:%S}";
            today-format = "<b><big><u>{}</u></big></b>";
            tooltip-format = "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>";
          };

          "custom/media" = {
            format = "{}";
            # zscroll replacement (zscroll was removed from nixpkgs): long-running
            # scroller that streams lines to waybar, matching the old zscroll flags
            exec = pkgs.writeShellScript "waybar-media" ''
              mpc="${pkgs.mpc}/bin/mpc"
              len=50
              pad=" === "
              delay=0.2

              offset=0
              prev_title=""
              while :; do
                status=$("$mpc" status 2>/dev/null)
                title=$("$mpc" current 2>/dev/null)

                # reset scroll when the track changes
                if [[ $title != "$prev_title" ]]; then
                  prev_title=$title
                  offset=0
                fi

                if [[ $status == *"[playing]"* ]]; then
                  if (( ''${#title} > len )); then
                    scroll=$title$pad
                    doubled=$scroll$scroll
                    idx=$(( offset % ''${#scroll} ))
                    printf '\uf04b  %s\n' "''${doubled:idx:len}"
                    offset=$(( offset + 1 ))
                  else
                    printf '\uf04b  %s\n' "$title"
                  fi
                  sleep "$delay"
                elif [[ $status == *"[paused]"* ]]; then
                  printf '\uf04c  %s\n' "''${title:0:len}"
                  sleep 1
                else
                  printf '\uf001  Stopped\n'
                  sleep 1
                fi
              done
            '';
            escape = true;
            on-click = "${pkgs.mpc}/bin/mpc toggle";
            smooth-scroll-threshold = 10;
            on-scroll-up = "${pkgs.mpc}/bin/mpc next";
            on-scroll-down = "${pkgs.mpc}/bin/mpc prev";
            tooltip = false;
          };
        }
      ];
      style = builtins.readFile ./waybar.css;
    };

    programs.gazelle = {
      enable = true;
    };

    services.fnott = {
      enable = true;
      settings = {
        main = {
          max-width = 400;
          max-height = 200;
          stacking-order = "top-down";
          max-icon-size = 32;
          selection-helper = "rofi -dmenu -i p 'Select: '";
        };
      };
    };

    systemd.user.targets.tray = {
      Unit = {
        Description = "Home Manager System Tray";
        Requires = [ "graphical-session-pre.target" ];
      };
    };
  };

  services.blueman.enable = true;

  programs.xwayland.enable = true;

  security.pam.services.hyprlock = { };
}
