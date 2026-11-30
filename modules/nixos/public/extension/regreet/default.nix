{ flake, ... }@args:
{ lib, ... }:
flake.lib.modules.mkDefaultModule
  {
    dir = ./.;
    inherit args;
  }
  {
    options.services.displayManager.regreet =
      let
        inherit (lib) mkOption types;
      in
      {
        compositor = mkOption {
          type = types.enum [
            "cage"
            "hyprland"
          ];
          default = "cage";
          description = ''
            Which compositor should be used to run regreet.
          '';
        };
      };
  }
