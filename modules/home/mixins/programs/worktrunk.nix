{ mkMixinModule, ... }:
mkMixinModule "worktrunk" {
  programs.worktrunk = {
    enable = true;

    claudeCodeIntegration = {
      enable = true;
      # The claude-code mixin ships its own statusline.
      statusLine = false;
    };
  };
}
