# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{
  config,
  lib,
  pkgs,
  sops,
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

  networking.hostName = "kneippweg"; # Define your hostname.

  # Configure network connections interactively with nmcli or nmtui.
  networking.networkmanager.enable = true;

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
  #services.displayManager.gdm.enable = true;
  #services.desktopManager.gnome.enable = true;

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

  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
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
  services.openssh.enable = true;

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
  system.stateVersion = "25.11"; # Did you read the comment?

  services.journald.settings.Journal.Storage = "volatile";

  services.yggdrasil.settings = {
    Peers = [
      "quic://skylab.jka.one:1234"
      "tls://ygg.mkg20001.io:443"
      "tls://yggdrasil.neilalexander.dev:64648?key=ecbbcb3298e7d3b4196103333c3e839cfe47a6ca47602b94a6d596683f6bb358"
      "quic://des.8px.sk:4321"
    ];
  };

  systemd.services.node-red.path = with pkgs; [
    git
    bash
  ];

  services.uptime-kuma = {
    enable = false;
    settings = {
      PORT = "4000";
      HOST = "200:8671:465a:5c0:d2ba:b3e7:3a51:7d07";
      UPTIME_KUMA_WS_ORIGIN_CHECK = "bypass";
      UPTIME_KUMA_DISABLE_FRAME_SAMEORIGIN = "true";
    };
  };

  networking.firewall.allowedTCPPorts = [ 8009 ];

  sops.secrets.mmbridge-as = {
    sopsFile = ../../secrets/mmbridge.yaml;
    format = "yaml";
    key = "as_token";
  };

  sops.secrets.mmbridge-hs = {
    sopsFile = ../../secrets/mmbridge.yaml;
    format = "yaml";
    key = "hs_token";
  };

  services.mmbridge = {
    enable = true;

    # Disable annoying backup messages
    bridge.relayServerMessages = false;

    matrix = {
      homeserver = "https://matrix.fiducit.net";
      domain = "fiducit.net";
      appserviceTokenFile = config.sops.secrets.mmbridge-as.path;
      homeserverTokenFile = config.sops.secrets.mmbridge-hs.path;
      roomId = "!KJgw6O_PXvTMg4-Lk_FA0eAnkcFoHPO4R9Dx4-HZ9y4";
    };
  };

  # frisenbrief-bot watches an IMAP mailbox, converts Frisenbrief
  # attachments to LaTeX and forwards the results. The bot runs as a
  # systemd dynamic user, but systemd reads the environment file itself
  # before dropping privileges, so the default root-owned sops secret
  # works (no shared group needed, unlike lldap-pass). The server,
  # account and password (IMAP_HOST / IMAP_EMAIL / IMAP_PASSWORD) all
  # live in the secret file; flags set here would win over it.
  sops.secrets.frisenbrief-bot = {
    sopsFile = ../../secrets/frisenbrief-bot.env;
    format = "dotenv";
  };

  services.frisenbrief-bot = {
    enable = true;
    name = "Frisenbrief-Bot";
    environmentFile = config.sops.secrets.frisenbrief-bot.path;
  };

  # Hermes agent from the upstream OCI image via Podman. Upstream's Nix
  # build is currently broken, and the image (built and smoke-tested by
  # upstream CI) bypasses it entirely. The image ships s6-overlay as PID 1
  # and an internal `hermes` user (uid 10000, home /opt/data), so with
  # image defaults no host-side user or uid mapping is needed — podman
  # initializes the named volume with the image's ownership on first use.
  # https://github.com/NousResearch/hermes-agent/blob/main/docker-compose.yml
  #
  # Configuration and credentials are bootstrapped manually inside the
  # container: `podman exec -it -u hermes hermes-agent hermes setup` writes
  # config.yaml and .env under /opt/data, and both survive restarts and
  # image upgrades. `podman volume inspect hermes-data` shows the
  # host-side _data path (under /var/lib/containers/storage/volumes/).
  virtualisation = {
    podman.enable = true;
    oci-containers = {
      backend = "podman";
      containers.hermes-agent = {
        # Track latest: check the registry for a newer image on every
        # container start (the service recreates the container each start).
        image = "docker.io/nousresearch/hermes-agent:latest";
        autoStart = true;
        pull = "newer";

        # `gateway run` passes through the image's main-wrapper to
        # `hermes gateway run` — the documented form. (Note: the
        # `hermes-agent` binary is a different thing entirely — the legacy
        # single-query runner — despite sharing the image's name.) The
        # wrapper drops to the internal hermes user after the s6 bootstrap.
        cmd = [
          "gateway"
          "run"
        ];

        volumes = [ "hermes-data:/opt/data" ];
      };
    };
  };
}
