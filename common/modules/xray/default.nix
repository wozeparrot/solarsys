{
  lib,
  config,
  pkgs,
  utils,
  ...
}:
let
  cfg = config.ss.xray;
in
{
  options.ss.xray = {
    enable = lib.mkEnableOption "xray server with secret support";

    package = lib.mkPackageOption pkgs "xray" { };

    settings = lib.mkOption {
      type = (pkgs.formats.json { }).type;
      description = ''
        Xray configuration as a Nix attrset. Secret values should be
        set to `{ _secret = "/path/to/file"; }` for runtime injection,
        keeping them out of the nix store and git.

        Note: build-time validation (`xray -test`) is not possible with
        `_secret` placeholders, so config errors surface at runtime.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.xray = {
      isSystemUser = true;
      group = "xray";
      home = "/var/lib/xray";
    };
    users.groups.xray = { };

    systemd.services.xray = {
      description = "xray Daemon";
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        User = "xray";
        Group = "xray";
        StateDirectory = "xray";
        StateDirectoryMode = "0700";
        RuntimeDirectory = "xray";
        RuntimeDirectoryMode = "0700";

        ExecStartPre =
          let
            script = pkgs.writeShellScript "xray-pre-start" ''
              ${utils.genJqSecretsReplacementSnippet cfg.settings "/run/xray/config.json"}
              chown --reference=/run/xray /run/xray/config.json
            '';
          in
          "+${script}";

        ExecStart = "${lib.getExe cfg.package} -config /run/xray/config.json";

        Restart = "on-failure";
        RestartSec = 30;
        CapabilityBoundingSet = "CAP_NET_ADMIN CAP_NET_BIND_SERVICE";
        AmbientCapabilities = "CAP_NET_ADMIN CAP_NET_BIND_SERVICE";
        NoNewPrivileges = true;
      };
    };
  };
}
