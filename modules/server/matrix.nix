{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.jka.services.matrix;
  domain = cfg.domain;
  matrixDomain = "matrix.${domain}";
  socketPath = config.services.matrix-tuwunel.settings.global.unix_socket_path;

  rtcCfg = cfg.rtc;
  rtcWsUrl = "wss://${rtcCfg.rtcDomain}";

  # LiveKit ports, shared by the firewall rules and the SFU settings.
  rtcTcpPort = 7881;
  rtcPortRangeStart = 50100;
  rtcPortRangeEnd = 50200;
  livekitHttpPort = 7880;

  element-web = pkgs.element-web.override {
    conf = {
      default_server_config = {
        "m.homeserver" = {
          "base_url" = "https://${matrixDomain}";
          "server_name" = domain;
        };
      };
    };
  };

  # Element Call polls the RTC transport list from the homeserver, so it only
  # needs to know which homeserver to default to.
  element-call = pkgs.runCommand "element-call" { } ''
    mkdir $out
    cp -r ${pkgs.element-call}/* $out/
    cp -L ${
      pkgs.writeText "element-call-config.json" (
        builtins.toJSON {
          default_server_config = {
            "m.homeserver" = {
              base_url = "https://${matrixDomain}";
              server_name = domain;
            };
          };
        }
      )
    } $out/config.json
  '';
in
{
  options.jka.services.matrix = {
    enable = lib.mkEnableOption "Matrix homeserver (tuwunel)";

    domain = lib.mkOption {
      type = lib.types.str;
      default = "fiducit.net";
      description = "Primary Matrix server domain.";
    };

    webhookDomain = lib.mkOption {
      type = lib.types.str;
      default = "events.fiducit.net";
      description = "Domain for Webhook Events";
    };

    rtc = {
      enable = lib.mkEnableOption "Matrix RTC (Element Call via LiveKit, Tuwunel native mode)";

      rtcDomain = lib.mkOption {
        type = lib.types.str;
        default = "matrix-rtc.${cfg.domain}";
        description = "Domain serving the LiveKit signaling endpoint.";
      };

      callDomain = lib.mkOption {
        type = lib.types.str;
        default = "call.${cfg.domain}";
        description = "Domain serving the self-hosted Element Call web app.";
      };

      apiKey = lib.mkOption {
        type = lib.types.str;
        default = "3QKZMUzHK2NCZXlVS6H5";
        description = ''
          LiveKit API key name shared between Tuwunel and LiveKit. The matching
          secret is read by Tuwunel from the `tuwunel.env` sops secret.
        '';
      };

      nodeIps = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [
          "203.0.113.10"
          "2001:db8::10"
        ];
        description = ''
          Public IP addresses LiveKit advertises to clients, IPv4 and/or IPv6.
          A non-empty list implies `use_external_ip = false`; leave it empty
          behind NAT so LiveKit discovers the address via STUN.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    jka.services.caddy.enable = lib.mkDefault true;

    # Aside from HTTP, open the standard Matrix federation port as well
    networking.firewall = {
      allowedTCPPorts = [ 8448 ] ++ lib.optional rtcCfg.enable rtcTcpPort;
      allowedUDPPortRanges = lib.optional rtcCfg.enable {
        from = rtcPortRangeStart;
        to = rtcPortRangeEnd;
      };
    };

    sops.secrets."tuwunel.env" = {
      sopsFile = ../../secrets/tuwunel.env;
      format = "dotenv";

      # Make sure the Tuwunel service can read it.
      owner = "tuwunel";
    };

    services.caddy.virtualHosts = {
      ${domain} = {
        serverAliases = [ domain ];
        extraConfig = ''
          encode

          @matrix path /.well-known/matrix/*
          handle @matrix {
            reverse_proxy unix/${socketPath}
          }

          # Redirect anything else to homepage.
          handle {
            redir https://johannes-arnold.de{uri}
          }
        '';
      };

      # Pure Matrix communication subdomain
      ${matrixDomain} = {
        serverAliases = [ "${matrixDomain}:8448" ];
        extraConfig = ''
          encode
          reverse_proxy unix/${socketPath}
        '';
      };

      # Serve Element Web Interface
      "web.${matrixDomain}" = {
        extraConfig = ''
          encode

          handle /webhook/* {
            reverse_proxy localhost:9000
          }

          cache
          root * ${element-web}
          file_server
        '';
      };

      # Reverse proxy to hookshot events
      ${cfg.webhookDomain} = {
        extraConfig = ''
          encode
          reverse_proxy localhost:9000
        '';
      };
    }
    // lib.optionalAttrs rtcCfg.enable {
      # In Tuwunel native mode every request goes to LiveKit: there is no
      # separate token service in front of it.
      ${rtcCfg.rtcDomain} = {
        extraConfig = ''
          encode
          reverse_proxy localhost:${toString livekitHttpPort}
        '';
      };

      # Self-hosted Element Call
      ${rtcCfg.callDomain} = {
        extraConfig = ''
          encode
          root * ${element-call}
          try_files {path} /index.html
          file_server
        '';
      };
    };

    services.matrix-tuwunel = {
      enable = true;
      package = pkgs.unstable.matrix-tuwunel;
      settings = {
        global = {
          server_name = domain;
          unix_socket_path = "/run/tuwunel/tuwunel.sock";
          allow_registration = false;
          allow_legacy_media = true;
          trusted_servers = [
            "matrix.org"
            "matrix.uni-hannover.de"
            "tchncs.de"
            "hackint.org"
          ];
          well_known = {
            client = "https://${matrixDomain}";
            server = "${matrixDomain}:443";
            support_contact.johannes = {
              role = "m.role.admin";
              email_address = "johannes@arnold.onl";
              matrix_id = "@johannes:${domain}";
            };
          }
          // lib.optionalAttrs rtcCfg.enable {
            # Element Call 0.28.x and Element X 26.11 only understand this
            # transport type; it must match [global.livekit].url exactly.
            rtc_transports = [
              {
                type = "livekit";
                url = rtcWsUrl;
              }
            ];
          };

          # Tuwunel issues the LiveKit tokens itself (native mode). The key name
          # is public; the api_secret comes from tuwunel.env at runtime.
          livekit = lib.optionalAttrs rtcCfg.enable {
            url = rtcWsUrl;
            api_key = rtcCfg.apiKey;
            remote_publish_servers = [ ".*" ];
          };

          auto_join_rooms = [ "#lounge:${domain}" ];

          # The built-in OIDC login page stays off (the default): an
          # authorization request naming no provider is redirected to the
          # default identity provider — configured via
          # TUWUNEL_IDENTITY_PROVIDER__0__* in tuwunel.env — so next-gen
          # clients go straight to Pocket ID. Password login stays available
          # through the classic m.login.password flow.

          # MSC3824: tell clients that support next-gen auth to present OIDC
          # as the only login method; legacy clients ignore this.
          oidc_aware_preferred = true;
          max_request_size = 67108864; # 64*1024^2
          ip_source = "rightmost_x_forwarded_for";

          # Tuwunel resolves outbound names with its own resolver, which
          # reads /etc/resolv.conf and ignores /etc/hosts. systemd-resolved,
          # however, serves this machine's "/etc/hosts: 127.0.0.2
          # skylab.jka.one" entry to DNS clients, so auth.jka.one (a CNAME
          # to skylab.jka.one) resolves to loopback with no AAAA, and the
          # outbound ip_range_denylist then refuses that address for
          # identity provider requests. Querying public resolvers directly
          # returns the real public addresses, which are bound to this
          # host's interface anyway.
          network.dns.servers = [
            "9.9.9.9"
            "149.112.112.112"
          ];
          rocksdb_allow_fallocate = false; # btrfs
          database_backup_path = "/var/backups/tuwunel";
          database_backups_to_keep = 7;

          # Tuwunel runs these commands when it receives SIGUSR2; the
          # tuwunel-db-backup timer below sends that signal once a day to
          # create an online RocksDB backup in database_backup_path. Signal
          # commands are given without the "!admin" prefix.
          admin.signal_execute = [ "server backup-database" ];

          # Quality of Life settings
          url_preview_domain_explicit_allowlist = [ "*" ];
          forget_forced_upon_leave = false;
          delete_rooms_after_leave = true;

          # Publicity Settings
          allow_public_room_directory_over_federation = true;
          allow_public_room_directory_without_auth = true;

          media_storage_providers = [
            "backblaze"
          ];
        };
      };

      group = "caddy";

      # Injects TUWUNEL_* environment overrides (e.g. the LiveKit API secret).
      environmentFile = config.sops.secrets."tuwunel.env".path;
    };

    # LiveKit SFU for Matrix RTC. Tuwunel creates the rooms and issues tokens.
    services.livekit = lib.mkIf rtcCfg.enable {
      enable = true;

      # Separate copy of the key pair, kept in sync with
      # TUWUNEL_LIVEKIT__API_SECRET in tuwunel.env. sops-nix cannot extract
      # single variables from dotenv files, and a render unit is not worth it.
      keyFile = config.sops.secrets."livekit-keyfile".path;
      # 7880 stays private behind Caddy. 7881/tcp and the UDP range are opened
      # above, next to the other Matrix ports.
      settings = {
        port = livekitHttpPort;

        rtc = {
          tcp_port = rtcTcpPort;
          port_range_start = rtcPortRangeStart;
          port_range_end = rtcPortRangeEnd;
          enable_loopback_candidate = false;
          # Behind NAT, let LiveKit discover the public address via STUN.
          use_external_ip = rtcCfg.nodeIps == [ ];
          # LiveKit wants them comma-separated; null is dropped by the module.
          node_ip = if rtcCfg.nodeIps == [ ] then null else lib.concatStringsSep "," rtcCfg.nodeIps;
        };

        # Without this, a user who left or was banned can use an earlier token
        # to rejoin a call for up to an hour.
        webhook = {
          api_key = rtcCfg.apiKey;
          urls = [ "https://${matrixDomain}/_tuwunel/livekit/webhook" ];
        };
      };
    };

    sops.secrets."livekit-keyfile" = lib.mkIf rtcCfg.enable {
      sopsFile = ../../secrets/livekit.yaml;
      key = "key_file";
    };

    systemd =
      let
        backup_path = config.services.matrix-tuwunel.settings.global.database_backup_path;
      in
      {
        services.tuwunel.serviceConfig.ReadWritePaths = [
          backup_path
        ];
        tmpfiles.settings."tuwunel-backup".${backup_path}.d = {
          mode = "0700";
          user = "tuwunel";
          group = "tuwunel";
        };

        # Sends SIGUSR2 so Tuwunel runs admin.signal_execute, i.e. the
        # database backup configured above.
        services.tuwunel-db-backup = {
          description = "Trigger Tuwunel database backup";
          after = [ "tuwunel.service" ];
          wants = [ "tuwunel.service" ];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${config.systemd.package}/bin/systemctl kill --signal=SIGUSR2 --kill-whom=main tuwunel.service";
          };
        };

        timers.tuwunel-db-backup = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "daily";
            Persistent = true;
          };
        };
      };

    sops.secrets.hookshot-reg = {
      sopsFile = ../../secrets/hookshot.yaml;
      key = "";
    };

    # Hookshot bot
    jka.services.redis.enable = lib.mkDefault true;
    services.matrix-hookshot = {
      enable = true;
      registrationFile = config.sops.secrets.hookshot-reg.path;
      settings = {
        bridge = {
          bindAddress = "127.0.0.1";
          inherit domain;
          port = 9993;
          url = "https://${matrixDomain}";
        };
        bot = {
          displayname = "Hookshot";
          avatar = ./1F916.svg;
        };
        encryption.storagePath = "./cryptostore/";
        cache.redisUri = "redis://127.0.0.1:6379";
        serviceBots = [
          {
            localpart = "feeds";
            displayname = "Feeds";
            avatar = ./E381.svg;
            prefix = "!feeds";
            service = "feeds";
          }
        ];
        listeners = [
          {
            # Only Caddy on the same host talks to these listeners
            bindAddress = "127.0.0.1";
            port = 9002;
            resources = [
              "widgets"
            ];
          }
          {
            # Only Caddy on the same host talks to these listeners
            bindAddress = "127.0.0.1";
            port = 9000;
            resources = [
              "webhooks"
            ];
          }
        ];
        feeds = {
          enabled = true;
          pollIntervalSeconds = 600;
        };
        generic = {
          enabled = true;
          outbound = true;
          urlPrefix = "https://${cfg.webhookDomain}";
          waitForComplete = true;
          webhookResponse = true;
          allowJsTransformationFunctions = true;
        };
      };
    };
  };
}
