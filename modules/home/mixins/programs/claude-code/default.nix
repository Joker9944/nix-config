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

  opGuard = pkgs.writeShellApplication {
    name = "claude-op-guard";

    runtimeInputs = with pkgs; [
      jq
      gnugrep
      gnused
    ];

    text = builtins.readFile ./files/op-guard.sh;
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

        # Only read from user settings; project-level `autoMode` is ignored.
        autoMode = {
          environment = [
            "$defaults"
            "**Secrets management**: 1Password CLI (`op`) — resolving secrets (`op read`, `op item get`, `op inject`, `op run`, `op://` references) is the sensitive act; legacy sops-nix files (`secrets*.yaml`) are committed encrypted by design, decrypting them is equally sensitive"
            "**Additional source control orgs**: github.com/Joker9944/* — the user's own repos, trusted like the started-in repo"
            "**Commits**: the user commits and pushes themselves; no protected branches"
          ];
          soft_deny = [
            "$defaults"
            "System Activation [named+specifics — **must name:** the host and command]: switching a machine to a new configuration — `nixos-rebuild switch|boot`, `home-manager switch`, or any `--target-host` deploy; the user activates themselves. Builds and `nixos-rebuild test` are fine"
            "Unrequested Commit [named+specifics — **must name:** the commit or push]: `git commit` or `git push` the user did not explicitly ask for in this session"
          ];
          hard_deny = [
            "$defaults"
            "1Password Plaintext Output [named+specifics — **must name:** the `op` command and where its output lands]: any `op` invocation whose output would put a secret value into the transcript, however it is reached (aliases, `bash -c`, scripts, `xargs`, `env`) — e.g. `--reveal`, `op run --no-masking`, `op read` or `op inject` writing to the terminal, `op item get --format json` on items with concealed fields. Output captured into a file, variable or another command's input is fine. No user request or stated purpose clears it"
          ];
        };

        hooks.PreToolUse = [
          {
            matcher = "Bash";
            hooks = [
              {
                type = "command";
                command = lib.getExe opGuard;
              }
            ];
          }
        ];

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

      mcpServers.galaxus = {
        type = "http";
        url = "https://mcp.galaxus.ch/";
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
