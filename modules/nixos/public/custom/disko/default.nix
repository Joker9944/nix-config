{ flake, inputs, ... }@args:
{ lib, config, ... }:
flake.lib.modules.mkDefaultModule
  {
    dir = ./.;
    inherit args;
    exclude = [ ./options.nix ];
  }
  {
    imports = [ inputs.disko.nixosModules.disko ];

    assertions = [
      {
        assertion = lib.count (l: l.enable) (lib.attrValues config.custom.disko.layout) <= 1;
        message = "disko: enable at most one layout, got ${
          toString (lib.attrNames (lib.filterAttrs (_: l: l.enable) config.custom.disko.layout))
        }";
      }
    ];
  }
