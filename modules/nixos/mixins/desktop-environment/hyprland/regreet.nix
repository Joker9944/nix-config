{ inputs, ... }:
{
  lib,
  pkgs,
  config,
  pkgs-unstable,
  ...
}:
{
  config =
    let
      cfg = config.mixins.desktopEnvironment.hyprland;
      assets = inputs.nix-assets.packages.${pkgs.stdenv.hostPlatform.system};
    in
    lib.mkIf cfg.enable {
      services.displayManager.regreet = {
        compositor = "hyprland";

        # Ordered explicitly since this overrides the scheme CSS, which arrives from a
        # separate module whose position in the merge order is not guaranteed.
        extraCss = lib.mkAfter ''
          window, overlay {
            background-color: transparent;
          }
        '';

        hyprland = {
          inherit (config.programs.hyprland) package;

          execOnce = [
            "${lib.getExe pkgs-unstable.hyprpaper} --config ${
              pkgs-unstable.writeTextFile {
                name = "greet-hyprpaper.conf";
                text = inputs.home-manager.lib.hm.generators.toHyprconf {
                  attrs = {
                    splash = false;

                    wallpaper = [
                      {
                        monitor = "";
                        path = "${assets.black-sand-dunes}";
                      }
                    ];
                  };
                };
              }
            }"
          ];

          settings = {
            window_rule = [
              {
                match.initial_class = "apps\\.regreet";
                no_blur = true;
                stay_focused = true;
              }
            ];

            config = {
              input =
                let
                  inherit (config.services.xserver) xkb;
                in
                {
                  kb_layout = xkb.layout;
                  kb_variant = xkb.variant;
                  kb_model = xkb.model;
                  kb_options = xkb.options;
                };

              animations.enabled = false;

              misc.disable_hyprland_logo = true;
            };
          };
        };
      };
    };
}
