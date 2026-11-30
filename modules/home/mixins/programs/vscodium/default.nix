{ inputs, mkMixinModule, ... }:
{
  lib,
  pkgs,
  pkgs-unstable,
  config,
  ...
}:
mkMixinModule "vscodium" {
  config =
    let
      vscodiumPackage = pkgs-unstable.vscodium.fhsWithPackages (
        ps: with ps; [
          fluxcd # k8s -> vscode-gitops-tools extension
          grafana-alloy # k8s -> grafana-alloy extension
          texliveFull # quarto -> quarto extension
          # WORKAROUND In a FHS files are either owned by the user or nobody since the ssh config
          # is linked into the user home from the nix store meaning the file is owner by root outside
          # of the FHS and by nobody in the FHS. This leads openssh to complain about insecure ssh
          # config ownership which is actually fine. So let's just disable the check.
          # https://github.com/nix-community/home-manager/issues/322#issuecomment-1454284183
          (ps.openssh.overrideAttrs (prev: {
            patches = (prev.patches or [ ]) ++ [ ./openssh-no-checkperm.patch ]; # cSpell:ignore checkperm
          }))
        ]
      );

      inherit (inputs.nix-vscode-extensions.extensions.${pkgs-unstable.stdenv.hostPlatform.system})
        forVSCodeVersion
        ;

      vscodeExtensions = forVSCodeVersion pkgs-unstable.vscodium.vscodeVersion;

      inherit (vscodeExtensions) open-vsx-release;

      # HACK open-vsx release 1.7.8 declares `engines.vscode = "^1.138.0"`, ahead of any
      # released VS Code, so `forVSCodeVersion` drops the attribute entirely. Pin the last release
      # this vscodium can actually load; drop this once upstream corrects the manifest.
      intellij-idea-keybindings = pkgs-unstable.vscode-utils.buildVscodeMarketplaceExtension {
        mktplcRef = {
          publisher = "k--kato"; # cSpell:words k--kato
          name = "intellij-idea-keybindings";
          version = "1.7.7";
        };
        vsix = pkgs-unstable.fetchurl {
          url = "https://open-vsx.org/api/k--kato/intellij-idea-keybindings/1.7.7/file/k--kato.intellij-idea-keybindings-1.7.7.vsix";
          hash = "sha256-YJsL2vQWmpNfCzjpzHnlFDSqnmjaQVfRuRgOg5/Is+g=";
        };
      };

      commonProfiles = [
        {
          # user preferences
          userSettings = {
            "diffEditor.ignoreTrimWhitespace" = false;
            "editor.fontFamily" = "monospace, emoji";
            "editor.renderWhitespace" = "boundary";
            "editor.tabSize" = 2;
            "files.autoSave" = "afterDelay";
            "files.insertFinalNewline" = true;
            "files.trimFinalNewlines" = true;
            "git.path" = lib.getExe config.programs.git.package;
            "git.enableCommitSigning" = true;
            "git.defaultCloneDirectory" = "~/Workspace";
            "git.confirmSync" = false;
            "git.blame.editorDecoration.enabled" = true;
            "git.autofetch" = true; # cSpell:ignore autofetch
            "telemetry.feedback.enabled" = false;
          };

          extensions = [
            intellij-idea-keybindings
            open-vsx-release.editorconfig.editorconfig
            open-vsx-release.mkhl.direnv
          ];
        }
        {
          # spell checking
          extensions = [
            open-vsx-release.streetsidesoftware.code-spell-checker
          ];

          # Shared dictionaries live in a plain writable clone at ~/Workspace/cspell-dicts
          # (git-synced across machines/repos), not a submodule. "Add word" targets the
          # shared user dictionary so new terms propagate to every repo.
          userSettings =
            let
              cspellDicts = "${config.home.homeDirectory}/Workspace/cspell-dicts";
            in
            {
              "cSpell.import" = [ "${cspellDicts}/cspell.yaml" ];
              "cSpell.customDictionaries".shared = {
                name = "shared";
                path = "${cspellDicts}/dictionaries/user.txt";
                addWords = true;
                scope = "user";
              };
            };
        }
        {
          # lang javascript
          extensions = [
            open-vsx-release.esbenp.prettier-vscode # cSpell:words esbenp
          ];

          userSettings =
            lib.pipe
              [
                "markdown"
                "json"
                "jsonc"
                "yaml"
                "typescript"
                "typescriptreact"
                "scss"
              ]
              [
                (lib.map (filetype: "[${filetype}]"))
                (lib.map (filetype: {
                  name = filetype;
                  value = {
                    "editor.defaultFormatter" = "esbenp.prettier-vscode";
                  };
                }))
                lib.listToAttrs
              ];
        }
        {
          # lang json5
          extensions = [
            open-vsx-release.blueglassblock.better-json5
          ];

          userSettings = {
            "[json5]" = {
              "editor.defaultFormatter" = "BlueGlassBlock.better-json5";
            };
          };
        }
        {
          # lang shell
          extensions = [
            open-vsx-release.mkhl.shfmt # cSpell:ignore mkhl
            open-vsx-release.timonwong.shellcheck # cSpell:ignore timonwong
          ];
        }
        {
          # lang python
          extensions = with open-vsx-release; [
            # dependency for `debugpy`
            ms-python.python
            # debug python apps
            ms-python.debugpy # cSpell:ignore debugpy
            # python lsp
            astral-sh.ty
            # python linter & formatter
            charliermarsh.ruff # cSpell:ignore charliermarsh
          ];

          userSettings = {
            "python.languageServer" = "None";
            "ty.path" = [ (lib.getExe pkgs.ty) ];
            "ruff.path" = [ (lib.getExe pkgs.ruff) ];
            "[python]" = {
              "editor.defaultFormatter" = "charliermarsh.ruff";
            };
          };
        }
        {
          # lang lua
          extensions = [
            open-vsx-release.sumneko.lua # cSpell:ignore sumneko
          ];
        }
        {
          # lang haskell
          extensions = with open-vsx-release; [
            haskell.haskell
            haskell.language-haskell
          ];

          userSettings = {
            "haskell.serverExecutablePath" =
              lib.getExe' pkgs.haskellPackages.haskell-language-server "haskell-language-server-wrapper";
          };
        }
        {
          # lang nix
          extensions = [
            open-vsx-release.jnoortheen.nix-ide # cSpell:words jnoortheen
          ];

          userSettings = {
            "nix.enableLanguageServer" = true;
            "nix.formatterPath" = lib.getExe pkgs.nixfmt;
            "nix.serverPath" = lib.getExe pkgs.nil;
            "nix.serverSettings".nil = {
              formatting.command = [ (lib.getExe pkgs.nixfmt) ];
              nix = {
                maxMemoryMB = 8192;
                flake = {
                  autoArchive = true;
                  autoEvalInputs = true;
                };
              };
            };
            "[nix]" = {
              "editor.tabSize" = 2;
              "editor.defaultFormatter" = "jnoortheen.nix-ide";
              "editor.formatOnSave" = true;
              "editor.formatOnType" = true;
              "editor.selectionHighlight" = false;
              "editor.tabCompletion" = "onlySnippets";
              "editor.wordBasedSuggestions" = "off";
            };
          };
        }
      ];

      mergeProfiles =
        lib.foldl
          (
            acc: el:
            lib.recursiveUpdate acc el
            // {
              extensions = acc.extensions ++ el.extensions or [ ];
            }
          )
          {
            extensions = [ ];
            userSettings = { };
          };

      mkProfile =
        profiles:
        if lib.isList profiles then
          mergeProfiles (commonProfiles ++ profiles)
        else
          mergeProfiles (commonProfiles ++ [ profiles ]);

      vscodiumProfiles = {
        default = mkProfile {
          enableUpdateCheck = false;
          enableExtensionUpdateCheck = false;
        };

        notes = mkProfile [
          {
            extensions = [
              open-vsx-release.foam.foam-vscode
              open-vsx-release.yzhang.markdown-all-in-one # cSpell:words yzhang
            ];
          }
        ];

        quarto = mkProfile [
          {
            extensions = [
              open-vsx-release.quarto.quarto
            ];

            userSettings = {
              "quarto.path" = lib.getExe pkgs.quarto;
            };
          }
        ];

        k8s = mkProfile [
          {
            extensions = [
              open-vsx-release.ms-kubernetes-tools.vscode-kubernetes-tools
              open-vsx-release.weaveworks.vscode-gitops-tools
              open-vsx-release.grafana.grafana-alloy
            ];

            userSettings = {
              "vs-kubernetes" = {
                "vs-kubernetes.crd-code-completion" = "enabled";
                # unstable: stays within ±1 minor of the cluster's k3s, which moves independently
                "vs-kubernetes.kubectl-path" = lib.getExe pkgs-unstable.kubectl;
                "vs-kubernetes.helm-path" = lib.getExe pkgs.kubernetes-helm;
              };
            };
          }
          {
            extensions = [
              open-vsx-release.redhat.vscode-yaml
            ];

            userSettings = {
              "redhat.telemetry.enabled" = false;
              "[yaml]" = {
                "editor.defaultFormatter" = "redhat.vscode-yaml";
              };
            };
          }
          {
            extensions = [
              open-vsx-release.cuelangorg.vscode-cue
            ];

            userSettings = {
              "cue.cueCommand" = lib.getExe pkgs.cue;
            };
          }
        ];

        pbmn = mkProfile {
          extensions = [
            open-vsx-release.redhat.vscode-extension-bpmn-editor
          ];

          userSettings = {
            "redhat.telemetry.enabled" = false;
          };
        };

        flutter = mkProfile {
          extensions = with open-vsx-release; [
            dart-code.flutter
            dart-code.dart-code
          ];

          userSettings = {
            "debug.internalConsoleOptions" = "openOnSessionStart";

            "[dart]" = {
              "editor.formatOnSave" = true;
              "editor.formatOnType" = true;
              "editor.rulers" = [ 80 ];
              "editor.selectionHighlight" = false;
              "editor.tabCompletion" = "onlySnippets";
              "editor.wordBasedSuggestions" = "off";
            };
          };
        };
      };
    in
    {
      home.shellAliases.code = "codium";

      schemes.vscodium = {
        enable = true;
        profiles = lib.attrNames vscodiumProfiles;
      };

      programs.vscodium = {
        enable = true;
        package = vscodiumPackage;

        profiles = vscodiumProfiles;
      };
    };
}
