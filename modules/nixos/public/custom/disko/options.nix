{ lib }:
let
  inherit (lib) mkOption types;
in
{
  mkLayoutOptions =
    { description, sizes }:
    {
      enable = lib.mkEnableOption description;

      device = mkOption {
        type = types.str;
        example = "/dev/nvme0n1";
        description = ''
          Path of the disk to lay out.
        '';
      };

      size = lib.mapAttrs (
        name: default:
        mkOption {
          type = if default == null then types.nullOr types.str else types.str;
          inherit default;
          description = ''
            disko size of the `${name}` partition${lib.optionalString (default == null) ", `null` omits it"}.
          '';
        }
      ) sizes;
    };
}
