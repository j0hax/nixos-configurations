# AGENTS.md

Nix flake for Johannes' NixOS hosts and Home Manager config. `main` is the deployment branch, and this checkout is the live flake at `/etc/nixos` (`jka.flakePath`, used by `nh` and auto-upgrade). Switching here changes the running machine.

## Hosts

Hosts are defined in `flake.nix` under `systems`; each has `hosts/<name>/configuration.nix` plus a generated `hardware-configuration.nix`.

| Host | Platform | Role |
|---|---|---|
| `kirby` | x86_64 | ThinkPad X230 |
| `clay` | x86_64 | MacBook Pro |
| `aptenodytes` | x86_64 | TUXEDO work laptop |
| `kneippweg` | x86_64 | Mac Mini home server |
| `skylab` | aarch64 | Hetzner ARM VPS |

## Commands

- `nix develop` — dev shell with `nixfmt`, `nil`, `sops`, `age`, `ssh-to-age`.
- `nix flake check` — CI gate. Checks formatting and builds every `nixosConfigurations` host whose platform matches the current system (`checkedHosts` in `flake.nix`); on x86_64 that is everything except `skylab`. `--no-build` evaluates every host, including `skylab`, without building.
- `nixfmt .` / `nixfmt --check .` — format / verify formatting; CI uses `--check`.
- `nix build .#nixosConfigurations.<host>.config.system.build.toplevel` — build one host without activating.
- `nh os switch .#<host>` / `nh os boot .#<host>` — build and activate; `nh` defaults to `/etc/nixos`.
- There is no unit-test suite; host evaluation plus formatting is the available verification. Evaluating hosts (`nix eval .#nixosConfigurations.*`, `nix flake check`) takes a lot of CPU and RAM — run these only when the user asks (see Gotchas).

## Module conventions

- Prefer [the dendritic pattern](https://raw.githubusercontent.com/mightyiam/dendritic/refs/heads/master/README.md): keep each feature in a self-contained module under `modules/`, import module trees globally, and let hosts enable behavior through `jka.*` options instead of importing individual module files.
- Prefer simple, effective solutions over clever abstractions; avoid unnecessary indirection.
- Every module tree is imported on every host via `commonModules` in `flake.nix`. Features activate only through `jka.*` options or explicit host config; a host "not using" a module still evaluates its options.
- Adding a service: create `modules/server/<name>.nix` with `options.jka.services.<name>` and `config = lib.mkIf cfg.enable { ... }`, then add it to the explicit `imports` list in `modules/server/default.nix`. The same explicit-import pattern applies to `modules/system/default.nix` and `modules/desktop/default.nix`.
- Most server modules set `jka.services.caddy.enable` and add `services.caddy.virtualHosts."..."`; follow that pattern for public HTTP services.
- Reverse-proxied services listen on `127.0.0.1` and Caddy terminates TLS. Don't bind listeners to `0.0.0.0` unless the port is meant to be reachable directly. Watch for port collisions between modules — hookshot owns 9000/9002, which is why listmonk defaults to 9009.
- Shared modules must set `jka.*` option values with `lib.mkDefault` (e.g. `jka.services.caddy.enable = lib.mkDefault true;`). Shared modules are imported *after* `hosts/<name>/configuration.nix`, so a plain definition in a module silently beats the host's; `lib.mkDefault` keeps host overrides in `hosts/<name>/configuration.nix` working. The per-host `modules` attrset in `flake.nix` is imported last and wins either way.
- `nixosModules` in `flake.nix` auto-imports only directories under `modules/` that contain a `default.nix`; hosts do not consume modules that way.
- Third-party flake inputs provide NixOS modules: `bootvine` (boot menu, enabled in `modules/system/kernel.nix`, wired into `commonModules`) as well as `mmbridge` and `zeroclaw` (both kneippweg only, configured in `hosts/kneippweg/configuration.nix` and wired into the per-host `modules` list; zeroclaw's credentials are the dotenv secret `secrets/zeroclaw.env`). None are reached through the auto-imported `nixosModules`.
- Home Manager config is under `modules/user/johannes/` and is enabled by default. It is imported explicitly in `home.nix`; add new user modules to that `imports` list.
- Applications belong in Home Manager (`modules/user/johannes/dev.nix`, `desktop.nix`, `work.nix`), not `environment.systemPackages`. System modules keep services, drivers, codecs and packages other modules/programs depend on (e.g. `mpv` for codecs, `guestfs-tools`, `rclone`).
- Home-manager modules can read NixOS settings via the `osConfig` argument. Desktop applications live in `modules/user/johannes/desktop.nix` and are gated on `osConfig.jka.desktop.enable && osConfig.jka.desktop.packages.enable`; work programs in `work.nix` gate on `osConfig.jka.work.enable` (only `aptenodytes`). `dev.nix` is gated on `jka.desktop.enable` and goes to every desktop host. Put work-only tooling (e.g. ansible, salt-lint, cloud CLIs) in `work.nix`. Command-line tools that servers should have too (`ripgrep`, `fd`, `btop`, `lnav`, `ncdu`, `tree`) belong in `packages.nix`, which is not gated.
- `modules/desktop/default.nix` declares `jka.desktop.*` options unconditionally, so every option default must include `cfg.enable` (e.g. `default = cfg.enable && cfg.gnome.enable`). A bare `default = true` silently installs desktop packages on headless servers.
- Host-level desktop/work/service choices usually live in `flake.nix`; host-specific hardware and one-off settings live in `hosts/<name>/configuration.nix`.
- Treat `flake.nix` and the `options.jka.*` definitions as source of truth; `README.md` is descriptive and can lag behind modules.
- Host evaluation (`nix eval .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath` is much cheaper than a full `nix build --no-link`) is the strongest verification, but it takes too much CPU and RAM to run unprompted — only run it at the user's request. Report a change you have not evaluated as unverified instead of checking it yourself. `clay` needs the insecure permission below.
- Do not install Rust reimplementations of core tools (`uutils-coreutils`, `uutils-findutils`, `uutils-diffutils`) into the system profile. They shadow `find`, `grep`, `killall` and friends in `PATH` for every user and have bitten tooling before.
- Keep `mitigations=off` desktop-only (`modules/system/kernel.nix`). Internet-facing hosts keep CPU mitigations enabled.

## Secrets

- sops-nix is used with default file `secrets/secrets.yaml` and the host SSH key at `/etc/ssh/ssh_host_ed25519_key`.
- For non-default secret files, declare `sopsFile` and `format` (`yaml`, `dotenv`, `ini`, etc.) per secret, as in `modules/server/auth.nix`, `modules/server/restic.nix`, or kneippweg's zeroclaw dotenv secret in `hosts/kneippweg/configuration.nix`.
- `.sops.yaml` creation rules match flat `secrets/<name>.<ext>` paths only. Adding a host requires adding its age key there and running `sops updatekeys <file>` on affected secrets.
- Never print or commit decrypted secret values; edit ciphertext with `sops secrets/<file>`.
- Services with `DynamicUser` have no stable uid, so a secret cannot be chowned to them. Expose it through a group instead: `users.groups.keys = { }`, `sops.secrets.<name> = { group = "keys"; mode = "0440"; }`, and `systemd.services.<unit>.serviceConfig.SupplementaryGroups = [ "keys" ]` (see `modules/server/auth.nix`).
- Secrets are wrapped post-quantum-only (hybrid ML-KEM-768+X25519 age keys, `age1pq1…`, generated with `age-keygen -pq`): one admin identity plus one identity per host. Host identity files live outside the repo in `~/.config/sops/age/hosts/<host>.txt`; every host reads its own from `/var/lib/sops-nix/key.txt` (`sops.age.keyFile` in `flake.nix` commonModules). Back them up — they are the only way to decrypt. The classical recipients (ssh-ed25519 and ssh-to-age host keys) were removed, and all pre-quantum ciphertext was purged from git history.

## Gotchas

- `nix eval .#nixosConfigurations.*` takes too much CPU and RAM: touching any attribute under a host (`...toplevel.drvPath`, `pkgs.<pkg>.name`, `config.services.<name>.enable`, …) evaluates that host's entire configuration — and this checkout manages the running machine. `nix flake check` (also with `--no-build`) evaluates every host at once and is heavier still. Run host evaluations and host builds only when the user explicitly asks for them.
- Flakes only see git-tracked files. `git add` new modules or host files before `nix flake check`/build, otherwise Nix evaluates the older tree.
- `modules/desktop/default.nix` sets `boot.kernelPackages` with `lib.mkDefault`, so hosts may define it plainly (as `hosts/clay/configuration.nix` does).
- Full desktop host builds are slow (large closures like texlive and libreoffice). To check that a new package exists on the pinned nixpkgs for both platforms, `nix eval --raw .#nixosConfigurations.kirby.pkgs.<pkg>.name` and `.#nixosConfigurations.skylab.pkgs.<pkg>.name` are much faster than a full build — but they still evaluate whole hosts (see the CPU/RAM note), so run them only at the user's request.
- `nix eval` refuses unfree/insecure packages; `nix build` does not. Evaluate packages with `nix build --no-link` to match what deployment will do.
- `clay` needs `boot.extraModulePackages = [ config.boot.kernelPackages.broadcom_sta ]` (from its generated `hardware-configuration.nix`) for WiFi. That package carries `knownVulnerabilities`; `hosts/clay/configuration.nix` permits exactly `pkgs.linuxPackages_latest.broadcom_sta.name`, so kernel bumps keep working without touching the string. Derive `permittedInsecurePackages` names from the package like this instead of hardcoding version-suffixed strings — a hardcoded string broke CI on every kernel update.
- `boot.extraModulePackages` accepts kernel-module packages only (it is merged into `system.modulesTree`); userspace tools belong in `environment.systemPackages`. nixpkgs now ships a single top-level `perf` instead of one per kernel package set.
- The `home-manager` input is pinned to the release branch matching the nixpkgs channel (`release-26.11`). When bumping the nixpkgs input to a new release, switch home-manager to the matching branch — HM master tracks unstable and every host warns about the version mismatch.
- dconf/GSettings values must match the declared GVariant type; list settings (e.g. `xkb-options`) need `lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string`, not `""`.
- Before enabling a dormant service module, verify its upstream options still exist in the pinned nixpkgs. Modules gated on `lib.mkIf` evaluate fine while disabled and break the moment they are enabled — `services.wg-access-server` was removed from nixpkgs this way. Check with `nix eval .#nixosConfigurations.kirby.config.services.<name>.enable` — that evaluates a whole host, so only at the user's request.
- Modules reference non-Nix assets by relative path: matrix avatars live in `modules/server/*.svg`, work root CAs in `modules/work/*.crt.pem`, and `modules/user/johannes/` holds `mouse-jiggle.sh` and the `opencode/` config tree. Don't treat these as stray files.
- Home-manager man-page caching forces every `home.packages` entry on every host, so desktop-only packages marked unavailable on aarch64 (e.g. `spotify`) must be guarded by platform, or `skylab` fails to evaluate.
- `pkgs.unstable` is the `nixos-unstable-small` overlay from `flake.nix`.
- CI (`.github/workflows/ci.yml`) also runs `actionlint` on workflow files, so check workflow edits with `nix run nixpkgs#actionlint`.
- Dependabot (`.github/dependabot.yml`) opens weekly pull requests for outdated `flake.lock` inputs and workflow actions, and `.github/workflows/dependabot-automerge.yml` merges them once CI passes (it gates on the CI `workflow_run` because `main` has no branch protection). Pull before committing, and don't hand-edit or bump `flake.lock` as part of unrelated work.
- CI (`.github/workflows/ci.yml`) evaluates every host via `nix flake check --no-build` and builds the x86_64 hosts. `skylab` is evaluate-only in CI because it is aarch64; a change to `modules/server/` or `flake.nix` should be verified against it locally with `nix flake check --no-build`, since no CI job builds it — but that evaluates every host on this machine, so run it only when the user asks.
- Changing Caddy plugins in `modules/server/caddy.nix` requires updating its `hash`; the build error prints the expected value.
- Don't change a host's `system.stateVersion` as part of unrelated work.

## Commits

- Follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) (e.g. `feat:`, `fix:`, `docs:`, `chore:`).
