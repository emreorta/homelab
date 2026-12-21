{ ... }:
{
  networking.hostName = "simit";
  homelab.k3s.clusterInit = true;
  homelab.dataBackup.enable = true;
}
