{
  lib,
  config,
  ...
}:
let
  hasBtrfs = lib.any (fs: fs.fsType == "btrfs") (lib.attrValues config.fileSystems);
in
{
  # https://wiki.nixos.org/wiki/Automatic_system_upgrades
  system.autoUpgrade = lib.mkDefault {
    enable = true;
    flake = config.jka.nix.flakePath;
    allowReboot = true;
    rebootWindow = {
      lower = "01:00";
      upper = "05:00";
    };
    runGarbageCollection = true;
  };

  # Prevent boot from filling up. kirby boots with GRUB, everything else
  # with systemd-boot, so both limits are needed.
  boot.loader.grub.configurationLimit = 5;
  boot.loader.systemd-boot.configurationLimit = 5;

  # Scrub btrfs filesystems monthly if any are present
  services.btrfs.autoScrub = lib.mkIf hasBtrfs {
    enable = true;
    interval = "monthly";
  };

  # Clean /var/tmp files older than 1 week
  systemd.tmpfiles.rules = [
    "d /var/tmp 1777 root root"
    "e /var/tmp - - - 1w"
  ];
}
