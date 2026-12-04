{ config, ... }:
{
  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
  };

  # Home Manager checks and reloads its Sway config with this package, so it
  # must be the Sway the session runs rather than a second build.
  home-manager.sharedModules = [
    { wayland.windowManager.sway.package = config.programs.sway.package; }
  ];
}
