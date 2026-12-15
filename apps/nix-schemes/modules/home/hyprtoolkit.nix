# https://github.com/hyprwm/hyprtoolkit/blob/main/src/palette/ConfigManager.cpp
flake:
{
  lib,
  config,
  ...
}:
let
  cfg = config.schemes.hyprtoolkit;
  libSchemes = flake.lib.libSchemes;
in
{
  options.schemes.hyprtoolkit =
    let
      inherit (lib) mkEnableOption mkOption;
      customTypes = libSchemes.types;
    in
    {
      enable = mkEnableOption "hyprtoolkit theming based on a scheme";

      scheme = mkOption {
        type = customTypes.scheme;
        default = config.schemes.scheme;
        description = ''
          Color scheme used to customize hyprtoolkit.
        '';
      };
    };

  config =
    let
      inherit (cfg.scheme) palette accent;

      argb = color: "0xFF${color.hex}";

      settings = {
        background = argb palette.base00;
        base = argb palette.base01;
        alternate_base = argb palette.base02;
        text = argb palette.base05;
        bright_text = argb palette.base07;
        link_text = argb palette.base16;
        accent = argb accent;
        accent_secondary = argb (accent.rotateHue 180);
      };
    in
    lib.mkIf cfg.enable {
      programs.hyprtoolkit.settings = lib.mapAttrs (_: lib.mkDefault) settings;
    };
}
