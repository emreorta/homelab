{ ... }:
{
  networking.hostName = "donut";

  homelab.disk = "/dev/sda"; # ~120 GB
  homelab.rootSize = "40G";
  homelab.network.nic = "eno1";

  homelab.imageBackup.vms = [
    "schnecke"
    "utility"
  ];

  homelab.incus.guests = {
    schnecke = {
      cpu = 5;
      memory = "11GiB";
      disk = "45GiB";
    };
    utility = {
      cpu = 1;
      memory = "2GiB";
      disk = "15GiB";
    };
  };
}
