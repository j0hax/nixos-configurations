{
  config,
  pkgs,
  lib,
  ...
}:
let
  # Trading CPU security mitigations for performance is acceptable on local
  # desktops, but not on servers that are reachable from the internet.
  isDesktop = config.jka.desktop.enable;
in
{
  # Boot menu is only useful on interactive desktops.
  services.bootvine.enable = lib.mkIf isDesktop true;
  boot = {
    # Add Bcachefs support
    supportedFilesystems = {
      # bcachefs = true;
      btrfs = true;
    };

    # Custom Kernel Parameters
    kernelParams = [
      "kernel.task_delayacct=1"
    ]
    ++ lib.optionals isDesktop [
      "mitigations=off"
      # Dynamic preempt now defaults to "lazy"; full gives the lowest
      # scheduling latency for interactive/gaming workloads.
      "preempt=full"
    ];
  };

  # nixpkgs now ships a single top-level perf package instead of one per
  # kernel package set.
  environment.systemPackages = [ pkgs.perf ];

  # Scheduler for slow block devices
  /*
    hardware.block.scheduler = {
      "mmcblk[0-9]*" = "mq-deadline";
      "sd[a-z]*" = "mq-deadline";
    };
  */

  # Enable kmscon
  # Usefor for the desktop as well as VPS
  services.kmscon = {
    # enable = true;
    config = {
      hwaccel = true;
      font-name = "Iosevka Term";
    };
  };
  fonts.packages = [ pkgs.iosevka-bin ];
}
