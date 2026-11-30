{ mkHyprlandModule, flake, ... }:
{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.mixins.desktopEnvironment.hyprland;
  id = "yazi";
in
mkHyprlandModule {
  home.packages = with pkgs; [
    exiftool
    mediainfo
  ];

  programs.yazi = {
    enable = true;
    package = pkgs.yazi;

    # WORKAROUND(nostalgic-lovelace) Has to be set since `home.stateVersion` is less than "26.05"
    shellWrapperName = "y";

    settings = {
      opener.open = [
        {
          desc = "Open";
          run = "xdg-open %s1";
          for = "linux";
        }
        {
          desc = "Open with";
          run = "clear; ${lib.getExe pkgs.File-MimeInfo} --ask %s1";
          block = true;
          for = "linux";
        }
      ];

      plugin.prepend_previewers = [
        {
          url = "*.md";
          run = "piper -- CLICOLOR_FORCE=1 ${lib.getExe pkgs.glow} --width=$w --style=dark \"$1\"";
        }
      ];
    };

    plugins.piper.package = pkgs.yaziPlugins.piper;
  };

  wayland.windowManager.hyprland.settings = {
    bind =
      let
        inherit (cfg.binds) mods;
        inherit (flake.lib.hyprland) mkLuaCall;
        inherit (lib.generators) mkLuaInline;
        command = cfg.terminal.lib.mkRunCommand {
          inherit id;
          command = "yazi";
        };
      in
      [
        (mkLuaCall [
          "${mods.main} + E"
          (mkLuaInline "hl.dsp.exec_cmd(\"${command}\")")
          { description = "open the file explorer"; }
        ])
      ];

    window_rule = cfg.terminal.lib.mkWindowRules { inherit id; };
  };
}
