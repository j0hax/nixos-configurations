{
  config,
  lib,
  ...
}:
let
  cfg = config.jka.desktop.scx;
in
{
  config = lib.mkIf cfg.enable {
    # sched_ext scheduler managed by the scx_loader daemon. The kernel
    # watchdog falls back to EEVDF automatically if the BPF scheduler
    # misbehaves. Modes can be switched at runtime with scxctl.
    services.scx-loader = {
      enable = true;
      config.default_sched = cfg.scheduler;
    };
  };
}
