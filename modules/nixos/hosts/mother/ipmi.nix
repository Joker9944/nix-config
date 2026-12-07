_:
{ pkgs, ... }:
{
  # The BMC's event log labels ECC errors by DIMM slot, which EDAC cannot.
  # Arguments pinned so `sel clear` and every write stay behind a password.
  environment.systemPackages = [ pkgs.ipmitool ];

  security.sudo.extraRules = [
    {
      groups = [ "wheel" ];
      commands =
        map
          (args: {
            command = "/run/current-system/sw/bin/ipmitool ${args}";
            options = [ "NOPASSWD" ];
          })
          [
            "sel elist"
            "sdr elist"
          ];
    }
  ];
}
