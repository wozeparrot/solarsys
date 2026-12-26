{ config, lib, pkgs, ... }:
{
  # static site served by nginx with real TLS
  # used as REALITY dest for xray on the same host

  security.acme = {
    acceptTerms = true;
    defaults.email = "wozeparrot@gmail.com";
  };

  services.nginx = {
    enable = true;
    recommendedGzipSettings = true;
    recommendedOptimisation = true;

    virtualHosts."tinymod.dev" = {
      enableACME = true;
      forceSSL = true;
      # listen on localhost only - xray on 443 forwards to here
      listen = [
        {
          addr = "127.0.0.1";
          port = 8443;
          ssl = true;
        }
      ];
      root = pkgs.writeTextDir "index.html" ''
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>tinymod</title>
          <style>
            body { font-family: system-ui, sans-serif; max-width: 640px; margin: 4rem auto; padding: 0 1rem; color: #333; }
            h1 { font-weight: 300; }
            a { color: #0066cc; }
          </style>
        </head>
        <body>
          <h1>tinymod</h1>
          <p>tinygrad's discord bot</p>
        </body>
        </html>
      '';
    };
  };

  # open 80 for ACME challenges
  networking.firewall.allowedTCPPorts = [ 80 ];
}
