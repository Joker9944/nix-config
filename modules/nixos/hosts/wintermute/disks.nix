_: {
  custom.disko.layout.desktop = {
    enable = true;
    device = "/dev/nvme0n1";
    size = {
      main = "-228G"; # 100G over provisioning + 128G Windows
      swap = "20G";
    };
  };
}
