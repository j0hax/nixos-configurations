{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.jka.users.johannes;
in
{
  options.jka.users.johannes = {
    enable = lib.mkEnableOption "user account for Johannes" // {
      default = true;
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.johannes = {
      description = "Johannes Karl Arnold";
      isNormalUser = true;
      shell = pkgs.fish;
      extraGroups = [
        "wheel"
        "video"
        "libvirtd"
        "dialout"
        "adbusers"
        "pcap"
        "lp"
        "ydotool"
      ];
    };

    # Secrets for the Home Manager OpenCode configuration in ./dev.nix.
    # OpenCode reads them at startup via `{file:<path>}` substitution in
    # ~/.config/opencode/opencode.json. sops-install-secrets always creates
    # /run/secrets/opencode as 0751 root:keys, which is traversable for every
    # user, so only `owner` matters — the files render 0400 with the owner's
    # primary group (users).
    sops.secrets = lib.mkIf config.jka.desktop.enable {
      "opencode/aipril-api-key".owner = "johannes";
      "opencode/hetzner-api-key".owner = "johannes";
      "opencode/frisia-homepage-mcp".owner = "johannes";
      "opencode/frisenwiki-mcp".owner = "johannes";
      "opencode/github-mcp".owner = "johannes";
    };

    home-manager.users.johannes = import ./home.nix;
  };
}
