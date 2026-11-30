{ inputs, mkMixinModule, ... }:
{
  lib,
  pkgs,
  pkgs-unstable,
  config,
  ...
}:
let
  statusline = pkgs.writeShellApplication {
    name = "claude-statusline";

    runtimeInputs = with pkgs; [
      jq
      coreutils
    ];

    text = builtins.readFile ./files/statusline.sh;
  };
in
mkMixinModule "claude-code" {
  programs = {
    claude-code = {
      enable = true;
      # unstable: ships near-daily
      package = pkgs-unstable.claude-code;

      context = ./files/CLAUDE.md;

      enableMcpIntegration = lib.mkDefault config.programs.mcp.enable;

      # Declared keys are re-applied on every activation; anything `/config` or `/model` writes to
      # an undeclared key persists, and dropping a declaration leaves the key in the file.
      mutableSettings = true;
      settings = {
        model = "opus";
        effortLevel = "medium";
        tui = "fullscreen";
        skipAutoPermissionPrompt = true;

        statusLine = {
          type = "command";
          command = lib.getExe statusline;
          # The reset countdowns are time-based; event-driven updates stall while the session idles.
          refreshInterval = 60;
        };
      };

      skills.nix-packages = ./files/skills/nix-packages;

      plugins = {
        skill-creator = "${inputs.claude-plugins-official}/plugins/skill-creator";
        code-review = "${inputs.claude-plugins-official}/plugins/code-review";
        okf-skills = "${inputs.claude-okf-skills}";
      };

      lspServers = {
        nix = {
          command = lib.getExe pkgs.nil;
          extensionToLanguage.".nix" = "nix";
        };

        haskell = {
          command = lib.getExe' pkgs.haskellPackages.haskell-language-server "haskell-language-server-wrapper";
          args = [ "--lsp" ];
          extensionToLanguage = {
            ".hs" = "haskell";
            ".lhs" = "haskell";
          };
        };

        typescript = {
          args = [ "--stdio" ];
          command = lib.getExe pkgs.typescript-language-server;
          extensionToLanguage = {
            ".js" = "javascript";
            ".jsx" = "javascriptreact";
            ".ts" = "typescript";
            ".tsx" = "typescriptreact";
          };
        };

        cue = {
          command = lib.getExe pkgs.cuelsp;
          extensionToLanguage.".cue" = "cue";
        };

        python = {
          command = lib.getExe pkgs.ty;
          args = [ "server" ];
          extensionToLanguage = {
            ".py" = "python";
            ".pyi" = "python";
          };
        };
      };
    };

    uv = {
      enable = true;
      settings = {
        python-downloads = "never";
        python-preference = "only-system";
      };
    };
  };
}
