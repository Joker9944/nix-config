{ flake, ... }@args:
flake.lib.modules.mkDefaultModule
  {
    dir = ./.;
    inherit args;
  }
  {
    boot.loader.limine.style.interface.brandingColor = "#FF0000";

    hardware.nvidia = {
      # Saves the whole VRAM across suspend, which fixes corruption and crashes
      # on wake. Only meaningful on a machine that suspends.
      powerManagement.enable = true;
      nvidiaSettings = true;
    };

    services = {
      xserver.xkb = {
        layout = "de";
        variant = "us";
      };

      tailscale = {
        useRoutingFeatures = "client";
        extraSetFlags = [ "--accept-routes" ];
      };
    };

    services.displayManager.regreet.hyprland.settings.window_rule = [
      {
        match.initial_class = "apps\\.regreet";
        monitor = "DP-2";
      }
    ];

    # This value determines the NixOS release from which the default
    # settings for stateful data, like file locations and database versions
    # on your system were taken. It‘s perfectly fine and recommended to leave
    # this value at the release version of the first install of this system.
    # Before changing this value read the documentation for this option
    # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
    system.stateVersion = "24.05"; # Did you read the comment?
  }
