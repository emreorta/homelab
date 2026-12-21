# shared config for all incus vms.

{
  config,
  lib,
  pkgs,
  ...
}:
{
  users.users.root.initialHashedPassword = lib.mkForce "!";
  services.openssh.settings.PasswordAuthentication = false;

  time.timeZone = "Europe/Berlin";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # it sometimes takes a while to update the cache,
  # so always resolve the branch ref fresh instead
  nix.settings.tarball-ttl = 0;

  # disable firewall in guests. the k8s cluster needs
  # several ports open
  networking.firewall.enable = false;

  sops.age.keyFile = "/var/lib/sops-nix/key.txt";
  sops.age.generateKey = false;

  networking.useNetworkd = true;
  systemd.network.enable = true;

  sops.secrets."networkd" = {
    sopsFile = ../secrets/networkd.yaml;
    key = config.networking.hostName;
  };

  sops.templates."30-eth0.network".content = config.sops.placeholder."networkd";

  systemd.services.networkd-eth0 = {
    description = "Install the static IP config";
    after = [ "sops-nix.service" ];
    wants = [ "sops-nix.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      mkdir -p /run/systemd/network
      install -m 644 ${config.sops.templates."30-eth0.network".path} \
        /run/systemd/network/30-eth0.network
      ${pkgs.systemd}/bin/networkctl reload

      # reload only re-reads config, so existing links must be reconfigured.
      for link in $(${pkgs.systemd}/bin/networkctl list --no-legend \
        | ${pkgs.gawk}/bin/awk '$2 ~ /^(en|eth)/ { print $2 }'); do
        ${pkgs.systemd}/bin/networkctl reconfigure "$link"
      done
    '';
  };

  system.stateVersion = "26.05";
}
