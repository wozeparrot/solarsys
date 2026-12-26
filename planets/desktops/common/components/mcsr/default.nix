{ pkgs, lib, ... }:
{
  programs.waywall = {
    enable = true;
    package = pkgs.waywall;
    config = {
      enableWaywork = true;
      programs = [ pkgs.mcsr-nixos.ninjabrain-bot ];
      files = {
        overlay = ./overlay.png;
        crosshair = ./crosshair.png;
      };
      source = ./waywall.lua;
    };
  };
}
