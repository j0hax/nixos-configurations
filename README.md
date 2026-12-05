# NixOS Configurations

> Keep it stateless, stupid.

Configurations for my desktops and servers. Includes secrets management, general services such as automated backups, and dotfile management (via [Home Manager](https://github.com/nix-community/home-manager)).

## Structure

```
flake.nix               # Entry point: defines hosts, inputs, commonModules
hosts/                   # Per-host hardware & host-specific config
  <hostname>/
    configuration.nix
    hardware-configuration.nix
modules/
  system/                # Always-on base (networking, security, restic, etc.)
  desktop/               # Desktop environments (GNOME, Plasma, Sway), fonts, program options
  server/                # Self-hosted services (Caddy, Matrix, Jellyfin, ...)
  work/                  # Work laptop configuration
  user/johannes/         # User account + Home Manager (git, helix, shell, dev, desktop, work apps)
secrets/                 # SOPS-encrypted secrets
```

All module trees are imported on every host via `commonModules`. Nothing activates unless explicitly enabled through the `jka` option namespace.

Home Manager is pinned to the release branch matching the Nixpkgs channel (`home-manager/release-26.11`); when the nixpkgs input moves to a new release, the Home Manager input moves with it.

Applications Johannes uses (desktop apps, development tools, work programs) are installed through Home Manager, not `environment.systemPackages`. System modules keep only what the system itself needs: services, drivers, codecs and packages other modules depend on.

## Continuous integration

`.github/workflows/ci.yml` runs on every push to `main` and on pull requests:

- **Formatting** -- `nixfmt --check` on all tracked Nix files, plus `actionlint` on the workflow files.
- **Evaluate all hosts** -- `nix flake check --no-build` evaluates every host, including the aarch64 server, so option conflicts, renamed options and platform errors fail before merging.
- **Build** -- a matrix job builds the full closure of each x86_64 host.

`skylab` is evaluate-only: building an aarch64 system on an x86_64 runner means cross-building the whole closure from source (about 1700 derivations without a binary cache), so it is validated by evaluation and by `nh os switch` on the server itself.

`update-lock.yml` refreshes `flake.lock` weekly and commits it when dependencies changed.

## `jka` options

| Option | Description |
|---|---|
| `jka.nix.flakePath` | Path to the flake for `nh` and auto-upgrade (default: `/etc/nixos`) |
| `jka.desktop.enable` | Desktop environment, fonts, GUI program options |
| `jka.desktop.gnome.enable` | GNOME desktop |
| `jka.desktop.plasma.enable` | KDE Plasma desktop |
| `jka.desktop.cosmic.enable` | COSMIC desktop |
| `jka.desktop.sway.enable` | Sway window manager |
| `jka.desktop.gaming.enable` | Steam and games |
| `jka.desktop.packages.enable` | Install desktop applications in the user profile (default: `jka.desktop.enable`) |
| `jka.desktop.packages.gnome` | GNOME applications (default: `jka.desktop.enable && jka.desktop.gnome.enable`) |
| `jka.desktop.packages.plasma` | Plasma applications (default: `jka.desktop.enable && jka.desktop.plasma.enable`) |
| `jka.desktop.packages.sway` | Sway utilities (default: `jka.desktop.enable && jka.desktop.sway.enable`) |
| `jka.desktop.packages.gaming` | Games (default: `jka.desktop.enable && jka.desktop.gaming.enable`) |
| `jka.virtualisation.enable` | QEMU/KVM with libvirt |
| `jka.work.enable` | Work laptop config and work applications |
| `jka.users.johannes.enable` | Johannes user account + Home Manager (default: `true`) |
| `jka.services.caddy.enable` | Caddy reverse proxy (auto-enabled by services that need it) |
| `jka.services.acme.enable` | ACME certificates via Porkbun DNS |
| `jka.services.auth.enable` | LLDAP + Pocket ID (OIDC) |
| `jka.services.matrix.enable` | Matrix homeserver (tuwunel) |
| `jka.services.xmpp.enable` | XMPP server (Prosody + CoTURN) |
| `jka.services.jellyfin.enable` | Jellyfin media server |
| `jka.services.cryptpad.enable` | CryptPad collaborative documents |
| `jka.services.glance.enable` | Glance dashboard |
| `jka.services.minecraft.enable` | Minecraft server |
| `jka.services.ntfy.enable` | ntfy push notifications |
| `jka.services.navidrome.enable` | Navidrome music streaming |
| `jka.services.uptime.enable` | Uptime Kuma monitoring |
| `jka.services.bin.enable` | Microbin pastebin |
| `jka.services.ttyd.enable` | ttyd web terminal (writeable mode requires basic auth) |
| `jka.services.translate.enable` | LibreTranslate |
| `jka.services.mealie.enable` | Mealie recipe manager |
| `jka.services.audiobookshelf.enable` | Audiobookshelf |
| `jka.services.collabora.enable` | Collabora Online |
| `jka.services.listmonk.enable` | Listmonk mailing lists |
| `jka.services.redis.enable` | Redis (Valkey) |
| `jka.services.restic-server.enable` | Restic REST backup server (rclone) |
| `jka.services.warpgate.enable` | Warpgate SSH bastion |

Some services have operational gotchas worth knowing up front:

- **auth** — LLDAP runs with `force_ldap_user_pass_reset = "always"`, so the admin password is reset to the value of `secrets/lldap-pass.txt` on every service restart.
- **cryptpad** — `AppConfig.loginSalt` is served to browsers by design and distinguishes this instance's password hashes. It is not a secret, but changing it locks out every existing account.
- **ttyd** — a *writeable* web terminal is a public shell; the module refuses to enable it without `username` and `passwordFile` (point `passwordFile` at a sops secret).
- **matrix** — hookshot's webhook (9000) and widget (9002) listeners bind to localhost only; Caddy is the only public entry point.
- **listmonk** — defaults to port 9009 because hookshot owns 9000.

## Hosts

| Host | Arch | Role | Boot | Key options |
|---|---|---|---|---|
| **kirby** | x86_64 | ThinkPad X230 | GRUB (MBR) | `desktop`, `gnome` |
| **clay** | x86_64 | MacBook Pro | systemd-boot | `desktop`, `gnome` |
| **aptenodytes** | x86_64 | TUXEDO work laptop | systemd-boot | `desktop`, `gnome`, `gaming`, `virtualisation`, `work` |
| **kneippweg** | x86_64 | Mac Mini home server | systemd-boot | `minecraft` |
| **skylab** | aarch64 | Hetzner ARM VPS | systemd-boot | `auth`, `cryptpad`, `glance`, `jellyfin`, `matrix`, `restic-server` |

## Always-on modules (`modules/system/`)

These are imported unconditionally on every host:

- **restic** -- Daily backups to storage box; Minecraft backups every 4 hours when enabled
- **security** -- SSH on port 484, endlessh honeypot on 22, sudo-rs
- **networking** -- TCP BBR, Quad9 DNS-over-TLS, Yggdrasil mesh
- **kernel** -- bootvine boot menu, Btrfs, `perf`; `mitigations=off` only on desktop hosts
- **maintenance** -- Auto-upgrade with reboot window, garbage collection, boot entry limits (GRUB and systemd-boot)
- **mta** -- nullmailer for system email
- **containers** -- Podman with Docker compat
- **packages** -- System CLI tools and editors (htop, neovim, git, fish, etc.); interactive tools such as ripgrep, fd and btop come from the user profile (`modules/user/johannes/packages.nix`) so servers get them too
