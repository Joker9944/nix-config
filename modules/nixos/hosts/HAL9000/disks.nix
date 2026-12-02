_: {
  custom.disko.layout.desktop = {
    enable = true;
    device = "/dev/nvme1n1";
    size = {
      main = "-100G"; # 100G over provisioning
      # TODO Change to 38G if ever reformatting
      swap = "40G";
    };
  };

  disko.devices.disk.games = {
    device = "/dev/nvme0n1";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        # TODO rename to main if ever reformatting
        games = {
          end = "-100G"; # 100G over provisioning
          content = {
            type = "filesystem";
            format = "xfs";
            mountpoint = "/mnt/games";
            mountOptions = [
              "defaults"
              "nofail"
            ];
          };
        };
      };
    };
  };
}
