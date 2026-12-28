{ mkMixinModule, ... }:
mkMixinModule "jetbrains-webstorm" {
  programs = {
    jetbrains.webstorm = {
      enable = true;

      vmoptions = [
        "-Xmx4096m"
        { "-Dawt.toolkit.name" = "WLToolkit"; }
      ];
    };
  };
}
