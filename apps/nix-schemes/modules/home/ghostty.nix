# https://ghostty.org/docs/features/theme#authoring-a-custom-theme
flake:
{
  lib,
  config,
  ...
}:
let
  cfg = config.schemes.ghostty;
  libSchemes = flake.lib.libSchemes;
in
{
  options.schemes.ghostty =
    let
      inherit (lib) mkEnableOption mkOption;
      customTypes = libSchemes.types;
    in
    {
      enable = mkEnableOption "ghostty theming based on a scheme";

      scheme = mkOption {
        type = customTypes.scheme;
        default = config.schemes.scheme;
        description = ''
          Color scheme used to customize ghostty.
        '';
      };
    };

  config =
    let
      inherit (cfg.scheme)
        meta
        palette
        accent
        ansi
        ;

      hex = color: "#${color.hex}";

      theme = {
        background = hex palette.base00;
        foreground = hex palette.base05;
        selection-background = hex palette.base02;
        selection-foreground = hex palette.base05;

        cursor-color = hex accent;
        cursor-text = hex palette.base00;

        split-divider-color = hex palette.base02;

        palette = lib.mapAttrsToList (
          name: color: "${toString (lib.fromHexString name)}=${hex color}"
        ) ansi;
      };
    in
    lib.mkIf cfg.enable {
      programs.ghostty = {
        themes.${meta.slug} = lib.mapAttrs (_: lib.mkDefault) theme;
        settings.theme = lib.mkDefault meta.slug;
      };
    };
}
