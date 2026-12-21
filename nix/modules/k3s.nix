{
  config,
  lib,
  ...
}:
let
  cfg = config.homelab.k3s;
in
{
  options.homelab.k3s = {
    clusterInit = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start the embedded etcd cluster.";
    };

    serverAddr = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = ''
        k3s server to join.
      '';
    };

    extraFlags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra flags passed to k3s on this node.";
    };
  };

  config = {
    # `/data` is where all the application data is stored
    systemd.tmpfiles.rules = [ "d /data 0755 root root -" ];

    services.k3s = {
      enable = true;
      role = "server";
      inherit (cfg) clusterInit serverAddr;
      tokenFile = config.sops.secrets."k3s-token".path;
      configPath = config.sops.secrets."k3s-config".path;
      disable = [
        "traefik"
        "servicelb"
      ];
      extraFlags = cfg.extraFlags ++ [
        "--write-kubeconfig-mode=644"
        "--kube-proxy-arg=ipvs-strict-arp=true"
        "--cluster-cidr=10.42.0.0/16,fd00:42::/56"
        "--service-cidr=10.43.0.0/16,fd00:43::/112"
      ];
    };

    sops.secrets."k3s-token" = {
      sopsFile = ../secrets/k3s.yaml;
      key = "token";
      mode = "0400";
    };

    sops.secrets."k3s-config" = {
      sopsFile = ../secrets/k3s.yaml;
      key = config.networking.hostName;
    };
  };
}
