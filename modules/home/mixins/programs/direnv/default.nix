{ mkMixinModule, ... }:
{
  lib,
  pkgs,
  config,
  ...
}:
let
  inheritAllow = pkgs.writeShellApplication {
    name = "direnv-inherit-allow";

    runtimeInputs = [
      config.programs.direnv.package
      config.programs.git.package
      pkgs.jq
      pkgs.diffutils
    ];

    text = builtins.readFile ./files/inherit-allow.sh;
  };
in
mkMixinModule "direnv" {
  programs = {
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };

    # Config-defined hooks run alongside a repo's own .git/hooks, unlike core.hooksPath.
    git.settings.hook.direnv-inherit-allow = {
      event = "post-checkout";
      command = lib.getExe inheritAllow;
    };
  };

  home.sessionVariables.DIRENV_WARN_TIMEOUT = "1m";
}
