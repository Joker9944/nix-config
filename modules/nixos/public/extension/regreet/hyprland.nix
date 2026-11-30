{ inputs, ... }:
{
  lib,
  config,
  pkgs,
  ...
}:
{
  options.services.displayManager.regreet.hyprland =
    let
      inherit (lib) mkPackageOption mkOption types;
    in
    {
      package = mkPackageOption pkgs "hyprland" { };

      execOnce = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = ''
          Shell commands to run once on greeter startup. Rendered into a single
          `hl.on("hyprland.start", …)` hook as `hl.exec_cmd` calls.
        '';
      };

      settings = mkOption {
        type =
          with types;
          let
            valueType =
              nullOr (oneOf [
                bool
                int
                float
                str
                path
                (attrsOf valueType)
                (listOf valueType)
              ])
              // {
                description = "Hyprland configuration value";
              };
          in
          valueType;
        default = { };
        description = ''
          Hyprland configuration written in Nix, rendered as Lua. Each top-level
          entry becomes an `hl.<name>(…)` call (e.g. `config`, `window_rule`);
          list values emit one call per element. See <https://wiki.hypr.land>.
        '';
      };
    };

  config =
    let
      cfg = config.services.displayManager.regreet;
      getHyprlandExe = lib.getExe' cfg.hyprland.package;

      toLua = lib.generators.toLua { };

      hyprlandLib = import "${inputs.home-manager}/modules/services/window-managers/hyprland/lib.nix" {
        inherit lib pkgs;
        config = {
          package = null;
          plugins = [ ];
          importantPrefixes = [ ];
          submaps = { };
          extraLuaFiles = { };
          systemd = {
            enable = false;
            variables = [ ];
            extraCommands = [ ];
          };
          inherit (cfg.hyprland) settings;
          extraConfig = ''
            hl.on("hyprland.start", (function()
            ${lib.concatMapStrings (c: "  hl.exec_cmd(${toLua c})\n") cfg.hyprland.execOnce}end))
          '';
        };
      };
    in
    lib.mkIf (cfg.enable && cfg.compositor == "hyprland") {
      services.displayManager.regreet.hyprland.execOnce = [
        "${lib.getExe cfg.package}; ${getHyprlandExe "hyprctl"} dispatch exit"
      ];

      services.greetd.settings.default_session.command =
        let
          hyprlandConfig = pkgs.writeTextFile {
            name = "greetd-hyprland.lua";
            text =
              (hyprlandLib.luaConfig {
                reloadConfig = "";
                xdgConfigHome = "";
              }).content.text;
          };
        in
        "${lib.getExe' pkgs.dbus "dbus-run-session"} ${getHyprlandExe "start-hyprland"} -- --config ${hyprlandConfig}";
    };
}
