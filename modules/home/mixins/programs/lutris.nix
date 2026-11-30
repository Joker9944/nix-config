{ mkMixinModule, ... }:
{
  osConfig,
  pkgs,
  pkgs-unstable,
  ...
}:
mkMixinModule "lutris" {
  programs.lutris = {
    enable = true;

    package = pkgs.lutris;
    extraPackages = with pkgs; [
      mangohud
      winetricks
      gamemode
      umu-launcher
    ];

    # unstable: new GE builds carry fixes for current game releases
    protonPackages = [ pkgs-unstable.proton-ge-bin ];

    steamPackage = osConfig.programs.steam.package;
  };
}
