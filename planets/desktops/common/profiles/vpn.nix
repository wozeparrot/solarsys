{ pkgs, ... }:
{
  imports = [ ../../../../common/profiles/orion.nix ];

  environment.systemPackages = with pkgs; [
    wireguard-tools
  ];

  networking.firewall.checkReversePath = "loose";

  services.mullvad-vpn.enable = true;
  services.mullvad-vpn.gui.enable = true;
}
