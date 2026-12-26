{
  lib,
  config,
  ...
}:
let
  cfg = config.ss.xray-relay;
in
{
  options.ss.xray-relay = {
    enable = lib.mkEnableOption "xray REALITY proxy node";

    port = lib.mkOption {
      type = lib.types.port;
      default = 443;
      description = "Port to listen on for incoming VLESS connections";
    };

    realityDest = lib.mkOption {
      type = lib.types.str;
      default = "www.utoronto.ca:443";
      description = "REALITY dest target (real TLS site to proxy handshake from)";
    };

    realityServerNames = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "www.utoronto.ca" ];
      description = "REALITY serverNames";
    };

    realityPrivateKeyFile = lib.mkOption {
      type = lib.types.path;
      description = "Path to file containing the REALITY x25519 private key (deployed via satellite)";
    };

    realityShortIdFile = lib.mkOption {
      type = lib.types.path;
      description = "Path to file containing the REALITY short ID (deployed via satellite)";
    };

    clientUuids = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      description = "List of paths to files containing client UUIDs (deployed via satellite)";
    };

    xhttpPath = lib.mkOption {
      type = lib.types.str;
      default = "/solarsys";
      description = "XHTTP path";
    };
  };

  config = lib.mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = [ cfg.port ];

    ss.xray = {
      enable = true;
      settings = {
        log.loglevel = "warning";
        inbounds = [
          {
            port = cfg.port;
            protocol = "vless";
            settings = {
              clients = map (uuidFile: { id = { _secret = uuidFile; }; }) cfg.clientUuids;
              decryption = "none";
            };
            streamSettings = {
              network = "xhttp";
              security = "reality";
              xhttpSettings.path = cfg.xhttpPath;
              realitySettings = {
                dest = cfg.realityDest;
                serverNames = cfg.realityServerNames;
                privateKey = { _secret = cfg.realityPrivateKeyFile; };
                shortIds = [ { _secret = cfg.realityShortIdFile; } ];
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
  };
}
