{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.ss.orion;
  orion = import ../../networks/orion.nix;
  isHub =
    (lib.lists.findFirst (x: lib.strings.hasPrefix "hub" x.type) { hostname = null; } orion).hostname
    == config.networking.hostName;
  currentNode =
    lib.lists.findFirst (x: x.hostname == config.networking.hostName) null orion;
in
{
  options.ss.orion = {
    externalInterface = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "WAN interface for NAT masquerade on the hub";
    };
  };

  config = lib.mkIf (currentNode != null) {
    networking.firewall.allowedUDPPorts = [
      5553
      5554
    ];

    networking.firewall.checkReversePath = "loose";
    boot.kernel.sysctl."net.ipv4.conf.all.forwarding" = isHub;

    networking.nat = lib.mkIf isHub {
      enable = true;
      internalInterfaces = [ "orion" ];
      externalInterface = cfg.externalInterface;
    };

    networking.wireguard.interfaces.orion = {
      ips = [
        "${
          (lib.lists.findFirst (
            x: x.hostname == config.networking.hostName
          ) (builtins.abort "failed to find node in network") orion).address
        }/24"
      ];
      listenPort = 5553;

      privateKeyFile = "/keys/wg_private";

      peers =
        if isHub then
          # hub: add all other nodes as peers
          (map
            (x: {
              publicKey = x.pubkey;
              allowedIPs = [ "${x.address}/32" ];
            })
            (
              lib.lists.filter (x: x.hostname != config.networking.hostName) orion
            )
          )
        else
          # non-hub node (client or server): hub as peer with full orion subnet
          # ensky installs /32 overrides for direct P2P links on top of this
          (
            let
              hub = lib.lists.findFirst (x: lib.strings.hasPrefix "hub" x.type) null orion;
              endpoint = lib.lists.last hub.endpoints;
            in
            lib.optional (hub != null) {
              publicKey = hub.pubkey;
              allowedIPs = [ "10.11.235.0/24" ];
              inherit endpoint;
              persistentKeepalive = 25;
            }
          );

      postSetup = lib.optional isHub ''
        ${pkgs.iptables}/bin/iptables -A FORWARD -i orion -o orion -j ACCEPT
      '';
      postShutdown = lib.optional isHub ''
        ${pkgs.iptables}/bin/iptables -D FORWARD -i orion -o orion -j ACCEPT
      '';
    };
  };
}
