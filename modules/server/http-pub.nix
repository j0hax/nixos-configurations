{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.jka.services.http-pub;
in
{
  options.jka.services.http-pub = {
    enable = lib.mkEnableOption "Restic REST server";

    domain = lib.mkOption {
      type = lib.types.str;
      default = "jka.one";
      description = "Base domain for restic server.";
    };
  };

  config = lib.mkIf cfg.enable {
    jka.services.caddy.enable = true;

    sops.secrets."rclone-restic" = {
      sopsFile = ../../secrets/rclone-restic.ini;
      format = "ini";
      restartUnits = [ "rclone-restic.service" ];
    };

    systemd.sockets.rclone-restic = {
      description = "Unix socket for rclone Restic endpoint";

      wantedBy = [ "sockets.target" ];

      socketConfig = {
        ListenStream = "/run/rclone-restic.sock";
        SocketUser = "caddy";
        SocketGroup = "caddy";
        SocketMode = "0660";
        RemoveOnStop = true;
      };
    };

    systemd.services.rclone-restic = {
      description = "Restic REST server backed by Rclone";

      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      serviceConfig = {
        DynamicUser = true;

        LoadCredential = [
          "rclone.conf:${config.sops.secrets."rclone-restic".path}"
        ];

        EnvironmentFile = config.sops.templates."rclone-restic.env".path;

        ExecStart = lib.escapeShellArgs [
          "${pkgs.rclone}/bin/rclone"
          "--config"
          "%d/rclone.conf"
          "serve"
          "restic"
          "backups:."
          "--append-only"
          "--syslog"
          "-vv"
        ];

        Restart = "on-failure";
        RestartSec = "5s";
        UMask = "0077";
        NoNewPrivileges = true;
        PrivateTmp = true;
      };
    };

    services.caddy.virtualHosts."backups.${cfg.domain}" = {
      # inherit (cfg) serverAliases;
      extraConfig = ''
        encode
        reverse_proxy unix//run/rclone-restic.sock
      '';
    };
  };
}
