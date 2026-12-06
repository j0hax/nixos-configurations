{ lib, ... }:
{

  # Opt out of telemetry in every tool that honors DO_NOT_TRACK
  # (curl, gh, pip, cargo, terraform, ...).
  environment.sessionVariables.DO_NOT_TRACK = lib.mkDefault "1";

  # Fix shebangs
  services.envfs.enable = true;

  # US-American English as a language,
  # but with normal units and German money/phones/dates/adresses

  i18n.supportedLocales = [
    "en_US.UTF-8/UTF-8"
    "de_DE.UTF-8/UTF-8"
    "en_DK.UTF-8/UTF-8"
  ];
  i18n.defaultLocale = "en_DK.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "de_DE.UTF-8";
    LC_MONETARY = "de_DE.UTF-8";
    LC_TELEPHONE = "de_DE.UTF-8";
  };

  # The best keyboard layout you have never heard of
  #services.xserver.layout = "eu";
  # Now managed by Home-Manager
}
