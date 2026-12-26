{ config, pkgs, lib, ... }:
{
  networking.hostName = "yanyan";

  imports = [
    ../common/profiles/rk3588.nix
    ../common/profiles/vpn.nix
    ../common/containered-services/nats.nix
    ../common/containered-services/blocky.nix
    ../../../common/modules/xray
  ];

  ss.orion.externalInterface = "enP4p1s0";

  # --- open ports ---
  networking.firewall = {
    allowedUDPPorts = [ ];
    allowedTCPPorts = [ 2083 ];
    interfaces.orion = {
      allowedUDPPorts = [ ];
      allowedTCPPorts = [ ];
    };
  };

  # --- packages ---
  environment.systemPackages = with pkgs; [ ];

  # --- services
  containered-services.nats.enable = true;
  containered-services.blocky.enable = true;

  # --- ddns ---
  services.ddns-updater = {
    enable = true;
    environment = {
      CONFIG_FILEPATH = "/keys/porkbun-ddns-config.json";
      SERVER_ENABLED = "no";
    };
  };

  # --- xray ---
  ss.xray = {
    enable = true;
    settings = {
      log.loglevel = "warning";
      inbounds = [
        {
          port = 2083;
          protocol = "vless";
          settings = {
            clients = [
              {
                id = { _secret = "/keys/xray-client-uuid"; };
              }
            ];
            decryption = "none";
          };
          streamSettings = {
            network = "xhttp";
            security = "reality";
            xhttpSettings.path = "/solarsys";
            realitySettings = {
              dest = "www.utoronto.ca:443";
              serverNames = [ "www.utoronto.ca" ];
              privateKey = { _secret = "/keys/xray-private-key"; };
              shortIds = [ { _secret = "/keys/xray-short-id"; } ];
            };
          };
        }
      ];
      outbounds = [
        {
          protocol = "freedom";
          tag = "direct";
        }
      ];
    };
  };

  system.stateVersion = "25.11";
}
