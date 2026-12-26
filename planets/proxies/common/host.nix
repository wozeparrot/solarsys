{ config, pkgs, lib, modulesPath, ... }:
{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ./profiles/base.nix
    ./disk-config.nix
    ./modules/xray-relay.nix
    ../../../common/modules/xray
    ../../taurus/common/profiles/vpn.nix
  ];

  disko.devices.disk.main.device = lib.mkDefault "/dev/vda";
  ss.orion.externalInterface = "eth0";

  ss.xray-relay = {
    enable = true;
    realityPrivateKeyFile = "/keys/xray-private-key";
    realityShortIdFile = "/keys/xray-short-id";
    clientUuids = [ "/keys/xray-client-uuid" ];
  };

  system.stateVersion = "26.05";
}
