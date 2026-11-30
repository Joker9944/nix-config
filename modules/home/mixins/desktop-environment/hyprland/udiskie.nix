{ mkHyprlandModule, ... }:
{ pkgs, ... }:
mkHyprlandModule {
  home.packages = [ pkgs.udiskie ];

  services = {
    udiskie = {
      enable = true;
      package = pkgs.udiskie;

      tray = "never";
    };
  };
}
