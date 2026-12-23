{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.homelab.network;
in
{
  options.homelab.network = {
    nic = lib.mkOption {
      type = lib.types.str;
      description = "Physical NIC for br0.";
      example = "enp5s0";
    };
  };

  config = {
    networking.useNetworkd = true;
    systemd.network.enable = true;

    # useful tools for debugging when things go wrong
    environment.systemPackages = with pkgs; [
      dnsutils
      ethtool
      nvme-cli
      pciutils
      smartmontools
    ];

    systemd.network = {
      netdevs."20-br0".netdevConfig = {
        Name = "br0";
        Kind = "bridge";
      };

      # due to an actual bug, the intel nics hang after a while with these on
      links."10-nic" = {
        matchConfig.OriginalName = cfg.nic;
        linkConfig = {
          TCPSegmentationOffload = false;
          TCP6SegmentationOffload = false;
          GenericSegmentationOffload = false;
          GenericReceiveOffload = false;
        };
      };

      networks."10-nic" = {
        matchConfig.Name = cfg.nic;
        networkConfig.Bridge = "br0";
        linkConfig.RequiredForOnline = "enslaved";
      };
    };

    sops.secrets."networkd" = {
      sopsFile = ../secrets/networkd.yaml;
      key = config.networking.hostName;
    };

    sops.templates."30-br0.network".content = config.sops.placeholder."networkd";

    systemd.services.networkd-br0 = {
      description = "Install the br0 static IP config";
      after = [ "sops-nix.service" ];
      wants = [ "sops-nix.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        mkdir -p /run/systemd/network
        install -m 644 ${config.sops.templates."30-br0.network".path} \
          /run/systemd/network/30-br0.network
        ${pkgs.systemd}/bin/networkctl reload
        ${pkgs.systemd}/bin/networkctl reconfigure br0
      '';
    };
  };
}
