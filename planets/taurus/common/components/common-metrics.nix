{
  lib,
  config,
  pkgs,
  ...
}:
let
  orion = import ../../../../networks/orion.nix;
  cfg = config.components.common-metrics;
in
{
  options.components.common-metrics = {
    enable = lib.mkEnableOption "common metrics exporters";
  };

  config =
    let
      listenAddress =
        (lib.lists.findFirst (
          x: x.hostname == config.networking.hostName
        ) (builtins.abort "failed to find node in network") orion).address;
    in
    lib.mkIf cfg.enable {
      networking.firewall.interfaces.orion.allowedTCPPorts = [
        config.services.prometheus.exporters.node.port
        config.services.prometheus.exporters.wireguard.port
        config.services.prometheus.exporters.smartctl.port
        9030
      ];

      services.prometheus.exporters = {
        node = {
          inherit listenAddress;
          enable = true;
          enabledCollectors = [ "systemd" ];
          port = 9001;
        };
        wireguard = {
          inherit listenAddress;
          enable = true;
          port = 9002;
        };
        smartctl = {
          inherit listenAddress;
          enable = true;
          port = 9003;
        };
      };

      services.alloy = {
        enable = true;
        extraFlags = [
          "--server.http.listen-addr=${listenAddress}:9030"
          "--disable-reporting"
        ];
      };

      environment.etc."alloy/config.alloy".text = ''
        discovery.relabel "journal" {
          targets = []
          rule {
            source_labels = ["__journal__systemd_unit"]
            target_label  = "unit"
          }
        }

        loki.write "loki" {
          endpoint {
            url = "http://10.11.235.1:3100/loki/api/v1/push"
          }
        }

        loki.source.journal "host" {
          max_age       = "12h"
          relabel_rules = discovery.relabel.journal.rules
          labels        = {job = "systemd-journal", host = "${config.networking.hostName}", container = "host"}
          forward_to    = [loki.write.loki.receiver]
        }

        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: _: ''
          loki.source.journal "container_${lib.replaceStrings [ "-" ] [ "_" ] name}" {
            max_age       = "12h"
            path          = "/run/linked-container-journald/${name}/"
            relabel_rules = discovery.relabel.journal.rules
            labels        = {job = "systemd-journal", host = "${config.networking.hostName}", container = "${name}"}
            forward_to    = [loki.write.loki.receiver]
          }
        '') config.containers)}
      '';

      # this is a hack to get the journals inside of containers readable by alloy
      systemd.services =
        {
          alloy.after = lib.attrsets.foldlAttrs (
            acc: name: value:
            acc ++ [ "link-journald-${name}.service" ]
          ) [ ] config.containers;
        }
        // lib.attrsets.foldlAttrs (
          acc: name: value:
          acc
          // {
            "link-journald-${name}" = {
              description = "symlink ${name} container journald to known location";

              requires = [ "container@${name}.service" ];
              after = [ "container@${name}.service" ];
              bindsTo = [ "container@${name}.service" ];
              wantedBy = [ "multi-user.target" ];

              serviceConfig = {
                Type = "oneshot";
                RemainAfterExit = true;
                ExecStart =
                  let
                    link-journald = pkgs.writeShellScriptBin "link-journald" ''
                      # get the root directory of the container
                      CONTAINER_DIR="$(${pkgs.systemd}/bin/machinectl show ${name} --value --property=RootDirectory)"
                      # ensure that the directory exists
                      ${pkgs.coreutils}/bin/mkdir -p /run/linked-container-journald/
                      # remove the symlink if it exists
                      ${pkgs.coreutils}/bin/unlink /run/linked-container-journald/${name} || true
                      # symlink the journald directory to a known location
                      ${pkgs.coreutils}/bin/ln -s "$CONTAINER_DIR/var/log/journal" /run/linked-container-journald/${name}
                    '';
                  in
                  "${link-journald}/bin/link-journald";
                ExecStop = "${pkgs.coreutils}/bin/unlink /run/linked-container-journald/${name}";
              };
            };
          }
        ) { } config.containers;
    };
}
