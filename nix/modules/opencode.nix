{ config, pkgs, ... }:
let
  opencode = pkgs.opencode;
  workspace = "/home/opencode/playground";
in
{
  users.users.opencode = {
    isNormalUser = true;
    uid = 1000;
    group = "users";
    home = "/home/opencode";
    description = "OpenCode server";
  };

  environment.systemPackages = [ opencode ];

  sops.secrets."opencode-password" = {
    sopsFile = ../secrets/opencode.yaml;
    key = "opencode-password";
  };

  sops.templates."opencode.env" = {
    content = "OPENCODE_PASSWORD=${config.sops.placeholder."opencode-password"}\n";
    restartUnits = [ "opencode.service" ];
  };

  systemd.tmpfiles.rules = [
    "d ${workspace} 0755 opencode users -"
  ];

  systemd.services.opencode = {
    description = "OpenCode server";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" "sops-nix.service" ];
    wants = [ "network-online.target" "sops-nix.service" ];

    environment = {
      HOME = "/home/opencode";
    };

    serviceConfig = {
      Type = "simple";
      User = "opencode";
      Group = "users";
      WorkingDirectory = workspace;
      EnvironmentFile = config.sops.templates."opencode.env".path;
      ExecStartPre = "${opencode}/bin/opencode service set disabled true";
      ExecStart = "${opencode}/bin/opencode serve --hostname 127.0.0.1 --port 4096";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
