{ mkHyprlandModule, ... }:
{ pkgs, ... }:
mkHyprlandModule {
  home.packages = [ pkgs.wl-clipboard ]; # Wayland clipboard utilities

  services.cliphist = {
    enable = true;
    package = pkgs.cliphist;
  };
}
