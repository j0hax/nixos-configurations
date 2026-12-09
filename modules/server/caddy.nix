{
  lib,
  pkgs,
  config,
  ...
}:
let
  cfg = config.jka.services.caddy;
in
{
  options.jka.services.caddy = {
    enable = lib.mkEnableOption "Caddy reverse proxy";

    email = lib.mkOption {
      type = lib.types.str;
      default = "johannes@arnold.onl";
      description = "ACME email for Caddy.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.caddy = {
      enable = true;
      package = pkgs.caddy.withPlugins {
        plugins = [
          "github.com/caddyserver/cache-handler@v0.17.0"
          "github.com/mholt/caddy-l4@v0.1.3"
          "github.com/mholt/caddy-ratelimit@v0.1.0"
          "github.com/mholt/caddy-hitcounter@v1.0.0"
        ];
        hash = "sha256-zwmfL+fSZDFtMrGxICm0KHpEtCi9Sa5fx6Hr8JTAE/E=";
      };
      inherit (cfg) email;
      globalConfig = ''
        cache {
          ttl 1h
          stale 24h
        }
      '';
    };

    networking.firewall = {
      allowedTCPPorts = [
        80
        443
      ];
      # Caddy listens for HTTP/3 on UDP 443 when the site uses h1 h2 h3
      allowedUDPPorts = [ 443 ];
    };
  };
}
