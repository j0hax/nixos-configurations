{
  lib,
  config,
  ...
}:
let
  cfg = config.jka.services.collabora;
in
{
  options.jka.services.collabora = {
    enable = lib.mkEnableOption "Collabora Online (LibreOffice Online)";

    domain = lib.mkOption {
      type = lib.types.str;
      default = "office.jka.one";
      description = "Domain for Collabora Online.";
    };

    wopiHosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "https://cloud.avfrisia.de"
        "https://cloud.jka.one"
      ];
      description = ''
        WOPI host URLs allowed to open documents on this instance (e.g. the
        Nextcloud server that embeds Collabora). Requests from other hosts
        are denied.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    jka.services.caddy.enable = lib.mkDefault true;

    services.caddy.virtualHosts.${cfg.domain}.extraConfig = ''
      reverse_proxy 127.0.0.1:${toString config.services.collabora-online.port}
    '';

    services.collabora-online = {
      enable = true;

      aliasGroups = map (host: { inherit host; }) cfg.wopiHosts;

      settings = {
        # Caddy terminates TLS: talk plain HTTP to coolwsd and let it treat
        # proxied requests as https (X-Forwarded-Proto).
        ssl.enable = false;
        ssl.termination = true;

        # Bind to loopback only. net.proto must be IPv4: with proto=all and
        # listen=loopback, coolwsd binds [::1] only and misses 127.0.0.1.
        net.proto = "IPv4";
        net.listen = "loopback";

        # Advertise the public hostname in discovery/WOPI URLs.
        server_name = cfg.domain;
      };
    };
  };
}
