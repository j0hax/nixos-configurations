{
  lib,
  config,
  ...
}:
let
  cfg = config.jka.services.ttyd;
in
{
  options.jka.services.ttyd = {
    enable = lib.mkEnableOption "ttyd web terminal";

    domain = lib.mkOption {
      type = lib.types.str;
      default = "tty.jka.one";
      description = "Domain for the web terminal.";
    };

    writeable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Allow clients to type into the terminal. A writeable terminal without
        credentials is a public shell, so basic auth is mandatory for it.
      '';
    };

    username = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Basic-auth username, required for a writeable terminal.";
    };

    passwordFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        File containing the basic-auth password, required for a writeable
        terminal. Point this at a sops secret, not a store path.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    jka.services.caddy.enable = lib.mkDefault true;

    assertions = [
      {
        assertion = !cfg.writeable || (cfg.username != null && cfg.passwordFile != null);
        message = "jka.services.ttyd: a writeable web terminal is a public shell — set username and passwordFile (e.g. a sops secret path), or keep writeable = false.";
      }
    ];

    services.caddy.virtualHosts.${cfg.domain}.extraConfig = ''
      reverse_proxy 127.0.0.1:${toString config.services.ttyd.port}
      encode zstd gzip
      header X-Robots-Tag "noindex, nofollow"
    '';

    services.ttyd = {
      enable = true;
      inherit (cfg) writeable;
      username = lib.mkIf (cfg.username != null) cfg.username;
      passwordFile = lib.mkIf (cfg.passwordFile != null) cfg.passwordFile;
    };
  };
}
