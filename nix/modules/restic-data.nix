{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.homelab.dataBackup;
  node = config.networking.hostName;
in
{
  options.homelab.dataBackup = {
    enable = lib.mkEnableOption "nightly restic backup to the Storage Box";

    paths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "/data" ];
      description = "Paths to back up.";
    };

    resticHost = lib.mkOption {
      type = lib.types.str;
      default = config.networking.hostName;
      defaultText = "config.networking.hostName";
      description = "Host name restic uses on snapshots.";
    };
  };

  config = lib.mkIf cfg.enable {
    sops.secrets."restic-data-repo-${node}".sopsFile = ../secrets/restic.yaml;
    sops.secrets."restic-data-password-${node}".sopsFile = ../secrets/restic.yaml;

    systemd.services.restic-data = {
      description = "restic backup to the Storage Box";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      serviceConfig = {
        Type = "oneshot";
        Nice = 10;
        IOSchedulingClass = "idle";
        Environment = "HOME=/root";
      };
      script =
        let
          repo = config.sops.secrets."restic-data-repo-${node}".path;
          password = config.sops.secrets."restic-data-password-${node}".path;
          sftpConfig = "sftp.args=-F ${config.sops.secrets."storagebox-ssh-config".path}";
        in
        ''
          export RESTIC_REPOSITORY_FILE="${repo}"
          export RESTIC_PASSWORD_FILE="${password}"

          # a leftover lock from a killed run blocks forget/prune forever
          ${pkgs.restic}/bin/restic -o "${sftpConfig}" unlock

          ${pkgs.restic}/bin/restic -o "${sftpConfig}" backup ${lib.concatStringsSep " " cfg.paths} --tag scheduled --verbose --host "${cfg.resticHost}"
          ${pkgs.restic}/bin/restic -o "${sftpConfig}" forget --prune --keep-daily 3 --host "${cfg.resticHost}"
        '';
    };

    systemd.timers.restic-data = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*-*-* 01:00:00";
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
    };
  };
}
