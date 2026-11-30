_:
{ lib, pkgs, ... }:
{
  home = {
    packages = [ pkgs.moor ];

    sessionVariables.PAGER = "moor";

    shellAliases.less = "moor";

    shellAbbrs = {
      ".." = "cd ..";
      "..." = "cd ../..";
      cls = "clear";
      mktar = "tar -czvf"; # cSpell:words mktar cSpell:ignore czvf
      untar = "tar -xvf"; # cSpell:words untar
      open = "xdg-open";
      caffeine = "systemd-inhibit --no-ask-password --what=idle --who=user --why=caffeine sleep infinity";
    };
  };

  # before atuin's init, which only binds insert mode if it already exists
  programs.fish.interactiveShellInit = lib.mkBefore ''
    set -g fish_key_bindings fish_vi_key_bindings
  '';
}
