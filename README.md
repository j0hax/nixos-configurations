# NixOS Configurations

> Keep it stateless, stupid.

This flake holds the NixOS and Home Manager configuration for all of my machines: three laptops (ThinkPad X230, MacBook Pro, TUXEDO work laptop), a Mac Mini home server and a Hetzner ARM VPS. I manage secrets with sops-nix, back everything up with restic, and keep my dotfiles in [Home Manager](https://github.com/nix-community/home-manager).

## Structure

```
flake.nix               # Entry point: defines hosts, inputs, commonModules
hosts/                   # Per-host hardware & host-specific config
  <hostname>/
    configuration.nix
    hardware-configuration.nix
modules/
  system/                # Always-on base (networking, security, restic, ...)
  desktop/               # Desktop environments (GNOME, Plasma, Sway), fonts, performance tuning
  server/                # Self-hosted services (Caddy, Matrix, Jellyfin, ...)
  work/                  # Work laptop configuration
  user/johannes/         # My account + Home Manager (git, helix, shell, dev, desktop, work apps)
secrets/                 # SOPS-encrypted secrets
```

I import every module tree on every host through `commonModules`, so all options exist everywhere. Nothing activates unless I enable it through the `jka` option namespace — a host that never touches `modules/server/` still evaluates it, but runs none of it.

Home Manager is pinned to the release branch matching the Nixpkgs channel (`home-manager/release-26.11`); when I move the nixpkgs input to a new release, the Home Manager input moves with it.

I install the applications I use (desktop apps, development tools, work programs) through Home Manager, not `environment.systemPackages`. System modules keep only what the system itself needs: services, drivers, codecs and packages other modules depend on.

## Desktop performance tuning

I tune my desktops for low latency and interactivity; my servers stay conservative.

- **sched_ext scheduler** — every desktop runs the `scx_lavd` BPF scheduler through `services.scx-loader` (`jka.desktop.scx`, on by default with the desktop) instead of the in-kernel EEVDF. I pick the default with `jka.desktop.scx.scheduler`, switch schedulers at runtime with `scxctl`, and rely on the kernel watchdog to fall back to EEVDF automatically if a BPF scheduler ever misbehaves.
- **Kernel command line** — desktops boot with `preempt=full` for the lowest scheduling latency on interactive and gaming workloads; `kernel.task_delayacct=1` is set everywhere.
- **Power profiles** — I replaced TLP and power-profiles-daemon with `tuned` using dynamic tuning (`modules/system/power.nix`).
- **Memory** — zram swap compressed with zstd, and `/tmp` on tmpfs with huge pages (`modules/system/tmpfs.nix`).
- **Builds never compete with the desktop** — on desktops the Nix daemon runs at idle CPU and I/O scheduling priority, so a background `nix build` doesn't stutter my session. `nix-index-database` with comma is desktop-only as well.
- **Gaming** — Steam with 32-bit graphics drivers, the `ntsync` fast synchronization primitive for Wine/Proton, and the latest kernel package set by default on Sway hosts.

## Custom server modules

Every self-hosted service is a self-contained module under `modules/server/`. Each one:

- declares its own `options.jka.services.<name>` and only activates through `config = lib.mkIf cfg.enable`,
- listens on `127.0.0.1` only — Caddy terminates TLS and is the single public entry point,
- pulls its secrets from sops-nix,
- turns Caddy on for the host with `jka.services.caddy.enable = lib.mkDefault true`.

Adding a service means writing one module, adding it to the `imports` list in `modules/server/default.nix`, and enabling it on a host with a single `jka.services.<name>.enable = true`.

A few of the more bespoke ones:

- **matrix** — the tuwunel homeserver with hookshot bridges, plus optional native Element Call RTC via LiveKit (`jka.services.matrix.rtc`); on my VPS I pin `rtc.nodeIps` to the interface addresses instead of relying on STUN.
- **radio-recorder** — systemd timers that record internet radio streams in the background; each stream has its own URL, output path, timezone and container format (one stream serves HE-AAC, so I copy it into ADTS).
- **auth** — LLDAP directory plus Pocket ID for OIDC single sign-on across my services.
- **restic-server** — the backup target my other machines push to, with weekly pruning on Sunday mornings.

## Continuous integration

`.github/workflows/ci.yml` runs on every push to `main` and on pull requests:

- **Formatting** — I keep all tracked Nix files formatted with `nixfmt`; CI verifies with `nixfmt --check`, plus `actionlint` for the workflow files.
- **Evaluate all hosts** — `nix flake check --no-build` evaluates every host, including the aarch64 server, so option conflicts, renamed options and platform errors fail before I merge.
- **Build** — a matrix job builds the full closure of each x86_64 host.

`skylab` is evaluate-only: building an aarch64 system on an x86_64 runner would cross-build the whole closure from source (about 1700 derivations without a binary cache), so I validate it by evaluation and by `nh os switch` on the server itself.

Dependabot (`.github/dependabot.yml`) opens one pull request per outdated `flake.lock` input — and for workflow action updates — every Monday. `dependabot-automerge.yml` merges those pull requests automatically once CI passes on them; since `main` has no branch protection, the merge is gated on the CI workflow completing successfully rather than on GitHub auto-merge.

## `jka` options

| Option | Description |
|---|---|
| `jka.nix.enable` | Nix daemon settings, flakes, `nh` with daily store cleaning |
| `jka.nix.flakePath` | Path to the flake for `nh` and auto-upgrade (default: `/etc/nixos`) |
| `jka.nix.trustedUsers` / `maxJobs` / `cores` | Nix build tuning knobs |
| `jka.desktop.enable` | Desktop environment, fonts, GUI program options |
| `jka.desktop.gnome.enable` | GNOME desktop |
| `jka.desktop.plasma.enable` | KDE Plasma desktop |
| `jka.desktop.cosmic.enable` | COSMIC desktop |
| `jka.desktop.sway.enable` | Sway window manager |
| `jka.desktop.scx.enable` | Manage a sched_ext scheduler via scx_loader (default: `jka.desktop.enable`) |
| `jka.desktop.scx.scheduler` | Default sched_ext scheduler (default: `scx_lavd`) |
| `jka.desktop.gaming.enable` | Steam and games |
| `jka.desktop.packages.enable` | Install desktop applications in the user profile (default: `jka.desktop.enable`) |
| `jka.desktop.packages.gnome` | GNOME applications (default: `jka.desktop.enable && jka.desktop.gnome.enable`) |
| `jka.desktop.packages.plasma` | Plasma applications (default: `jka.desktop.enable && jka.desktop.plasma.enable`) |
| `jka.desktop.packages.sway` | Sway utilities (default: `jka.desktop.enable && jka.desktop.sway.enable`) |
| `jka.desktop.packages.gaming` | Games (default: `jka.desktop.enable && jka.desktop.gaming.enable`) |
| `jka.virtualisation.enable` | QEMU/KVM with libvirt |
| `jka.work.enable` | Work laptop config and work applications |
| `jka.users.johannes.enable` | My user account + Home Manager (default: `true`) |
| `jka.services.caddy.enable` | Caddy reverse proxy (auto-enabled by services that need it) |
| `jka.services.acme.enable` | ACME certificates via Porkbun DNS |
| `jka.services.auth.enable` | LLDAP + Pocket ID (OIDC) |
| `jka.services.matrix.enable` | Matrix homeserver (tuwunel) |
| `jka.services.matrix.rtc.enable` | Native Element Call via LiveKit (default: `false`) |
| `jka.services.xmpp.enable` | XMPP server (Prosody + CoTURN) |
| `jka.services.jellyfin.enable` | Jellyfin media server |
| `jka.services.cryptpad.enable` | CryptPad collaborative documents |
| `jka.services.glance.enable` | Glance dashboard |
| `jka.services.minecraft.enable` | Minecraft server |
| `jka.services.ntfy.enable` | ntfy push notifications |
| `jka.services.navidrome.enable` | Navidrome music streaming |
| `jka.services.uptime.enable` | Uptime Kuma monitoring |
| `jka.services.bin.enable` | Microbin pastebin |
| `jka.services.ttyd.enable` | ttyd web terminal |
| `jka.services.translate.enable` | LibreTranslate |
| `jka.services.mealie.enable` | Mealie recipe manager |
| `jka.services.audiobookshelf.enable` | Audiobookshelf |
| `jka.services.collabora.enable` | Collabora Online |
| `jka.services.listmonk.enable` | Listmonk mailing lists |
| `jka.services.redis.enable` | Redis (Valkey) |
| `jka.services.radio-recorder.enable` | Background internet radio recording |
| `jka.services.radio-recorder.streams` | Named streams with `url`, `path`, `timezone` and `format` |
| `jka.services.restic-server.enable` | Restic REST backup server (rclone) |
| `jka.services.warpgate.enable` | Warpgate SSH bastion |

## Hosts

| Host | Arch | Role | Boot | Key options |
|---|---|---|---|---|
| **kirby** | x86_64 | ThinkPad X230 | GRUB (MBR) | `desktop`, `gnome` |
| **clay** | x86_64 | MacBook Pro | systemd-boot | `desktop`, `gnome` |
| **aptenodytes** | x86_64 | TUXEDO work laptop | systemd-boot | `desktop`, `gnome`, `gaming`, `virtualisation`, `work` |
| **kneippweg** | x86_64 | Mac Mini home server | systemd-boot | `minecraft` |
| **skylab** | aarch64 | Hetzner ARM VPS | systemd-boot | `auth`, `cryptpad`, `glance`, `jellyfin`, `matrix` (with RTC), `restic-server`, `radio-recorder` |

## Always-on modules (`modules/system/`)

These are imported unconditionally on every host:

- **restic** -- Nightly backups of `/home`, `/etc` and `/var` to my storage box; when the Minecraft server is enabled it also gets a backup every four hours, pausing the server for a consistent snapshot and announcing progress in-game
- **security** -- SSH on port 484 with a login banner, endlessh-go tarpitting port 22, sudo-rs instead of sudo
- **networking** -- TCP BBR with fair queueing, Quad9 DNS-over-TLS, Yggdrasil mesh with a connectivity watchdog that restarts the tunnel when it drops
- **kernel** -- bootvine boot menu, Btrfs, `perf`
- **maintenance** -- Auto-upgrade with a 01:00–05:00 reboot window, garbage collection, monthly Btrfs scrubs, boot entry limits (GRUB and systemd-boot)
- **power** -- `tuned` with dynamic tuning replaces TLP and power-profiles-daemon
- **tmpfs** -- `/tmp` on tmpfs, wiped at every boot
- **nix** -- Flakes, `nh` with daily store cleaning, `nix-index-database` with comma on desktops, idle-priority builds on desktops
- **mta** -- nullmailer for system email
- **services** -- fstrim, locate, fwupd, smartd, tuptime, cached man pages
- **containers** -- Podman with Docker compat
- **packages** -- System CLI tools and editors (htop, neovim, git, fish, etc.); interactive tools such as ripgrep, fd and btop come from the user profile (`modules/user/johannes/packages.nix`) so my servers get them too
