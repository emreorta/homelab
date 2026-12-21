{ ... }:
{
  networking.hostName = "pancake";

  homelab.disk = "/dev/nvme0n1"; # ~512 GB
  homelab.rootSize = "40G";
  homelab.network.nic = "enp1s0";
  homelab.vfio.pciId = "8086:3e92";

  homelab.imageBackup.vms = [ "cuernito" ];

  homelab.incus.guests.cuernito = {
    cpu = 5;
    memory = "13GiB";
    disk = "150GiB";
  };
}
