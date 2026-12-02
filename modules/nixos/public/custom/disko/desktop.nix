_:
{ lib, config, ... }:
let
  cfg = config.custom.disko.layout.desktop;
  inherit (import ./options.nix { inherit lib; }) mkLayoutOptions;

  btrfsMountOptions = [
    "compress=zstd"
    "noatime"
  ];
in
{
  options.custom.disko.layout.desktop = mkLayoutOptions {
    description = "Desktop disk layout: LUKS btrfs with an optional swapfile";
    sizes = {
      boot = "1G";
      main = "100%";
      swap = null;
    };
  };

  config = lib.mkIf cfg.enable {
    disko.devices = {
      disk.main = {
        inherit (cfg) device;
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              end = cfg.size.boot;
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "umask=0077" ];
              };
            };

            luks = {
              end = cfg.size.main;

              content = {
                type = "luks";
                name = "crypted";
                settings = {
                  allowDiscards = true;
                  bypassWorkqueues = true;
                };

                content = {
                  type = "btrfs";
                  extraArgs = [ "--force" ]; # Override existing partition

                  subvolumes = {
                    "root" = {
                      mountpoint = "/";
                      mountOptions = btrfsMountOptions;
                    };

                    "home" = {
                      mountpoint = "/home";
                      mountOptions = btrfsMountOptions;
                    };

                    "nix" = {
                      mountpoint = "/nix";
                      mountOptions = btrfsMountOptions;
                    };

                    "swap" = lib.mkIf (cfg.size.swap != null) {
                      mountpoint = "/swap";
                      swap.swapfile.size = cfg.size.swap;
                    };
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
