_: {
  # OS SSD only. The chronos pool (8×HDD + an Optane SLOG on nvme1n1) is an
  # existing pool, imported via boot.zfs.extraPools in default.nix — never
  # disko-managed. Addressed by-id because the machine has two NVMe devices and
  # only one of them may be wiped.
  custom.disko.layout.server = {
    enable = true;
    device = "/dev/disk/by-id/nvme-WD_Red_SN700_1000GB_23403L800001";
    size.longhorn = "300G";
  };
}
