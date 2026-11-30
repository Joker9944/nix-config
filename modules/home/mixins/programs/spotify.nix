{
  mkMixinModule,
  inputs,
  ...
}:
{
  config,
  pkgs,
  ...
}:
mkMixinModule "spotify" {
  imports = [ inputs.spicetify-nix.homeManagerModules.spicetify ];

  programs.spicetify = {
    enable = true;

    spotifyPackage = pkgs.spotify;
    spicetifyPackage = pkgs.spicetify-cli;
  };

  schemes.spicetify.enable = true;

  wayland.windowManager.hyprland.settings =
    let
      cfg = config.mixins.desktopEnvironment.hyprland;
    in
    cfg.lib.mkAppWorkspace {
      id = "spotify";
      class = "Spotify";
      launch = cfg.lib.mkAppEntryCommand {
        package = config.programs.spicetify.spotifyPackage;
      };
    };
}
