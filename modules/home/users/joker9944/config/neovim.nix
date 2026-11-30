_:
{
  lib,
  config,
  pkgs,
  ...
}:
{
  config = lib.mkIf config.programs.neovim.enable {
    programs.neovim.plugins = with pkgs.vimPlugins; [
      # hardtime dependency, not propagated by nixpkgs
      nui-nvim
      {
        plugin = hardtime-nvim;
        type = "lua";
        config = ''require("hardtime").setup()'';
      }
      {
        plugin = precognition-nvim;
        type = "lua";
        config = ''require("precognition").setup()'';
      }
    ];
  };
}
