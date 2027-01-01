# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Use latest kernel.
  # boot.kernelPackages = pkgs.linuxPackages_latest;

  # networking.hostName = "nixos"; # Define your hostname.
  # Pick only one of the below networking options.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.
  # networking.networkmanager.enable = true;  # Easiest to use and most distros use this by default.

  # Set your time zone.
  # time.timeZone = "Europe/Amsterdam";

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Select internationalisation properties.
  # i18n.defaultLocale = "en_US.UTF-8";
  # console = {
  #   font = "Lat2-Terminus16";
  #   keyMap = "us";
  #   useXkbConfig = true; # use xkb.options in tty.
  # };

  # Enable the X11 windowing system.
  #services.xserver.enable = true;

  # Enable the GNOME Desktop Environment.
  #services.xserver.displayManager.gdm.enable = true;
  #services.xserver.desktopManager.gnome.enable = true;

  # Configure keymap in X11
  # services.xserver.xkb.layout = "us";
  # services.xserver.xkb.options = "eurosign:e,caps:escape";

  # Enable CUPS to print documents.
  # services.printing.enable = true;

  # Enable sound.
  # services.pulseaudio.enable = true;
  # OR
  # services.pipewire = {
  #   enable = true;
  #   pulse.enable = true;
  # };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  # users.users.alice = {
  #   isNormalUser = true;
  #   extraGroups = [ "wheel" ]; # Enable ‘sudo’ for the user.
  #   packages = with pkgs; [
  #     tree
  #   ];
  # };

  # programs.firefox.enable = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  # environment.systemPackages = with pkgs; [
  #   vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
  #   wget
  # ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "25.05"; # Did you read the comment?

  # TPM settings
  security.tpm2.enable = true;
  security.tpm2.pkcs11.enable = true; # expose /run/current-system/sw/lib/libtpm2_pkcs11.so
  security.tpm2.tctiEnvironment.enable = true; # TPM2TOOLS_TCTI and TPM2_PKCS11_TCTI env variables
  users.users.johannes.extraGroups = [ "tss" ]; # tss group has access to TPM devices

  hardware.tuxedo-drivers.settings = {
    charging-priority = "performance";
    charging-profile = "stationary";
    fn-lock = true;
  };

  hardware.tuxedo-rs = {
    enable = true;
    tailor-gui.enable = false;
  };

  # Quieter fan curve for tailord (tuxedo-rs). The stock curve already runs the
  # fans at ~45% around 60 °C, which the machine hits during ordinary desktop
  # use; this one stays near-silent up to ~55 °C and trades slightly higher
  # sustained temps under load for that. The EC's own emergency handling and
  # thermal throttling still protect the hardware. tailord only rewrites these
  # files when a profile is changed via tailor(-gui), so a later `nixos-rebuild`
  # will restore this curve — edit it here, not via the GUI.
  environment.etc."tailord/fan/default.json".text = builtins.toJSON [
    {
      fan = 0;
      temp = 25;
    }
    {
      fan = 0;
      temp = 40;
    }
    {
      fan = 15;
      temp = 45;
    }
    {
      fan = 25;
      temp = 55;
    }
    {
      fan = 40;
      temp = 65;
    }
    {
      fan = 60;
      temp = 75;
    }
    {
      fan = 85;
      temp = 85;
    }
    {
      fan = 100;
      temp = 90;
    }
    {
      fan = 100;
      temp = 95;
    }
  ];

  environment.etc."tailord/fan/silent.json".text = builtins.toJSON [
    {
      fan = 0;
      temp = 25;
    }
    {
      fan = 0;
      temp = 45;
    }
    {
      fan = 10;
      temp = 55;
    }
    {
      fan = 15;
      temp = 60;
    }
    {
      fan = 25;
      temp = 70;
    }
    {
      fan = 40;
      temp = 80;
    }
    {
      fan = 65;
      temp = 85;
    }
    {
      fan = 85;
      temp = 90;
    }
    {
      fan = 100;
      temp = 95;
    }
  ];

  # Runtime profiles. `tailor profile set silent` activates the silent fan
  # curve for both fans; "default" is what tailor(-gui) activates. Both pin the
  # EC performance profile to the neutral firmware default ("enthusiast")
  # instead of "power_save": tailord always applies a performance profile at
  # startup, and "power_save" clamps the whole CPU to its minimum clock at the
  # EC level, below anything intel_pstate or power-profiles-daemon can change.
  # Profile edits made through tailor(-gui) are reverted by the next rebuild.
  environment.etc."tailord/profiles/silent.json".text = builtins.toJSON {
    fans = [
      "silent"
      "silent"
    ];
    leds = [
      {
        device_name = "platform:tuxedo_keyboard";
        function = "kbd_backlight";
        profile = "default";
        mode = "Monochrome";
      }
    ];
    performance_profile = "enthusiast";
  };
  environment.etc."tailord/profiles/default.json".text = builtins.toJSON {
    fans = [
      "default"
      "default"
    ];
    leds = [
      {
        device_name = "platform:tuxedo_keyboard";
        function = "kbd_backlight";
        profile = "default";
        mode = "Monochrome";
      }
    ];
    performance_profile = "enthusiast";
  };

  # Restart tailord on rebuilds that change the curve or profiles so they apply
  # immediately.
  systemd.services.tailord.restartTriggers = [
    config.environment.etc."tailord/fan/default.json".source
    config.environment.etc."tailord/profiles/default.json".source
    config.environment.etc."tailord/profiles/silent.json".source
  ];

  # Preempt heat spikes with CPU throttling before the EC fan curve reacts,
  # smoothing out the fan surges around short workloads.
  services.thermald.enable = true;

  boot.initrd.luks.devices."crypted".allowDiscards = true;
  fileSystems."/".options = [ "compress=zstd" ];

  # Hibernation can never work here: the swap uses randomEncryption, so it gets
  # a fresh key and UUID every boot and any hibernation image is unreadable
  # afterwards. The kernel still records the image location in the
  # HibernateLocation EFI variable, making the next boot's initrd wait the full
  # 120s device timeout for the previous boot's swap UUID before giving up
  # ("Dependency failed for Resume from hibernation") - i.e. a 2min14s boot
  # after every battery-death hybrid-sleep, for a session that is lost anyway.
  # Refuse hibernation everywhere and power off cleanly at critical battery.
  systemd.sleep.settings.Sleep.AllowHibernation = false;
  services.upower.criticalPowerAction = "PowerOff";
  # The EC wakes the machine at the critical threshold (5%) regardless; power
  # off right away instead of idling awake from 5% down to the default 2%.
  services.upower.percentageAction = 4;
  swapDevices = [
    {
      device = "/dev/disk/by-partuuid/b6a6199a-0c1d-4aec-b42e-afacf1ca8017";
      randomEncryption = {
        enable = true;
        allowDiscards = true;
      };
    }
  ];

  services.btrbk = {
    instances."home" = {
      onCalendar = "hourly";
      settings = {
        snapshot_preserve_min = "1d";
        snapshot_preserve = "1w";
        volume = {
          "/" = {
            snapshot_dir = "/snapshots";
            subvolume = "home";
          };
        };
      };
    };
  };
  # Btrbk does not create snapshot directories automatically, so create one here.
  systemd.tmpfiles.rules = [
    "d /snapshots 0755 root root"
  ];

  # from https://wiki.nixos.org/wiki/Intel_Graphics
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      # Required for modern Intel GPUs (Xe iGPU and ARC)
      intel-media-driver # VA-API (iHD) userspace
      vpl-gpu-rt # oneVPL (QSV) runtime

      # Optional (compute / tooling):
      intel-compute-runtime # OpenCL (NEO) + Level Zero for Arc/Xe
      # NOTE: 'intel-ocl' also exists as a legacy package; not recommended for Arc/Xe.
      # libvdpau-va-gl       # Only if you must run VDPAU-only apps
    ];
  };

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD"; # Prefer the modern iHD backend
    # VDPAU_DRIVER = "va_gl";      # Only if using libvdpau-va-gl
  };

  hardware.enableRedistributableFirmware = true;
  # Stay on s2idle: firmware S3 ("deep") hangs this machine every time with
  # the xe driver on Meteor Lake — 0/85 successful resumes since 2026-12-13,
  # the journal always ends at "PM: suspend entry (deep)" until a hard reset.
  boot.kernelParams = [
    "i915.force_probe=!7d55"
    "xe.force_probe=7d55"

    # TUXEDO FAQ (InfinityBook Pro Gen9): the NVMe's ACPI "Simple Suspend"
    # quirk draws up to 4 W in s2idle; nvme.noacpi=1 works around it until the
    # "Force No Simple Suspend" kernel patch lands.
    "nvme.noacpi=1"
  ];

  # TUXEDO's out-of-tree driver for the Motorcomm YT6801 NIC: the mainline
  # dwmac-motorcomm driver causes significantly increased suspend power draw
  # on Intel devices (TUXEDO FAQ, update 2025-11-05).
  # boot.extraModulePackages = [ config.boot.kernelPackages.yt6801 ];
  # boot.blacklistedKernelModules = [ "dwmac_motorcomm" ];

  networking.hosts."127.0.0.1" = [ "fritz.box" ];
}
