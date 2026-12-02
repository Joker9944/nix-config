_:
{ lib, config, ... }:
let
  cfg = config.custom.disko.layout.server;
  inherit (import ./options.nix { inherit lib; }) mkLayoutOptions;

  btrfsMountOptions = [
    "compress=zstd"
    "noatime"
  ];
in
{
  options.custom.disko.layout.server = mkLayoutOptions {
    description = "Server disk layout: plain btrfs with an optional Longhorn partition";
    sizes = {
      boot = "1G";
      longhorn = null;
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
              size = cfg.size.boot;
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "umask=0077" ];
              };
            };

            # Dedicated plain-xfs partition for Longhorn replicas. Leave
            # `size.longhorn` null once a dedicated Longhorn disk exists, then mount
            # /var/lib/longhorn from a sibling disk block in the host's disks.nix.
            longhorn = lib.mkIf (cfg.size.longhorn != null) {
              size = cfg.size.longhorn;
              content = {
                type = "filesystem";
                format = "xfs";
                mountpoint = "/var/lib/longhorn";
                mountOptions = [
                  "defaults"
                  "nofail"
                ];
              };
            };

            main = {
              size = "100%";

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
}
