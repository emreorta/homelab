{ ... }:
{
  networking.hostName = "utility";
  homelab.dataBackup.enable = true;
  homelab.dataBackup.paths = [ "/home/syncthing" ];

  services.syncthing = {
    enable = true;
    dataDir = "/home/syncthing";
    openDefaultPorts = true;
    guiAddress = "0.0.0.0:8384";
  };

  # manual login is required after the first boot
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "server";
    extraSetFlags = [ "--advertise-routes=192.168.4.0/24" ];
  };
}
