{ config, lib, pkgs, ... }:
{
  # minimal VPS base profile

  # enable ssh
  services.openssh.enable = true;
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKPL+OWmcGo4IlL+LUz9uEgOH8hk0JIN3DXEV8sdgxPB wozeparrot"
  ];

  # disable unneeded stuff
  security.polkit.enable = lib.mkDefault false;
  security.audit.enable = false;
  services.udisks2.enable = false;

  documentation = {
    enable = false;
    info.enable = false;
    man.enable = false;
    nixos.enable = false;
  };

  i18n.supportedLocales = [ (config.i18n.defaultLocale + "/UTF-8") ];
  fonts.fontconfig.enable = lib.mkDefault false;

  # firewall
  networking.firewall = {
    enable = true;
    allowPing = true;
    allowedTCPPorts = [ 22 ];
  };

  # networking - VPS providers assign IPs via DHCP
  networking.useDHCP = true;
  networking.interfaces.eth0.useDHCP = true;

  # use tcp bbr
  boot.kernel.sysctl = {
    "net.core.default_qdisc" = "fq";
    "net.ipv4.tcp_congestion_control" = "bbr";
  };

  # cleanup
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
}
