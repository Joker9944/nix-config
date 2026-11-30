{ mkMixinModule, ... }:
{
  lib,
  pkgs,
  pkgs-unstable,
  config,
  ...
}:
mkMixinModule "steam" {
  options.mixins.programs.steam.resolution = lib.mkOption {
    type = lib.types.str;
    default = "1920x1080";
    example = "2560x1440";
    description = ''
      Output resolution gamescope is launched at.
    '';
  };

  custom.nixpkgsCompat.allowUnfreePackages = [
    "steam"
    "steam-unwrapped"
  ];

  programs = {
    steam = {
      enable = true;

      remotePlay.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;

      # unstable: new GE builds carry fixes for current game releases
      extraCompatPackages = with pkgs-unstable; [ proton-ge-bin ];
      extraPackages = with pkgs; [ libstrangle ];

      protontricks.enable = true;
    };

    gamescope = {
      enable = true;
      args =
        let
          _resolution = lib.splitString "x" config.mixins.programs.steam.resolution;
        in
        [
          "--output-width=${lib.elemAt _resolution 0}"
          "--output-height=${lib.elemAt _resolution 1}"
          "--rt"
          "--expose-wayland"
          "--adaptive-sync"
        ];
      capSysNice = false;
    };

    gamemode = {
      enable = true;
      settings.general.renice = 20;
    };
  };

  services.ananicy = {
    enable = true;
    package = pkgs.ananicy-cpp;
    rulesProvider = pkgs.ananicy-rules-cachyos;

    # WORKAROUND moves realtime tasks to the root cgroup to move them to the ananicy-cpp controlled cgroups.
    # That pulls them out of their session or user-service cgroup (PipeWire's rtkit data loops today; Hyprland
    # when it ran realtime), which breaks logind/polkit session association.
    settings.cgroup_realtime_workaround = lib.mkForce false;
  };

  environment = with pkgs; {
    systemPackages = [
      mangohud
      pkgs.r2modman
    ];
  };

  # Support for 32-bit games
  hardware.graphics.enable32Bit = true;

  services.udev.dualsenseFix = true;
}
