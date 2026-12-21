{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.homelab.imageBackup;
  host = config.networking.hostName;
in
{
  options.homelab.imageBackup = {
    vms = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "VMs to back up as images.";
    };
  };

  config = lib.mkIf (cfg.vms != [ ]) {
    sops.secrets."restic-image-repo-${host}".sopsFile = ../secrets/restic.yaml;
    sops.secrets."restic-image-password-${host}".sopsFile = ../secrets/restic.yaml;

    systemd.services.incus-image-backup = {
      description = "Back up VM snapshots to the Storage Box";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      serviceConfig = {
        Type = "oneshot";
        Environment = "HOME=/root";
      };
      script =
        let
          repo = config.sops.secrets."restic-image-repo-${host}".path;
          password = config.sops.secrets."restic-image-password-${host}".path;
          sftpConfig = "sftp.args=-F ${config.sops.secrets."storagebox-ssh-config".path}";
          vms = lib.concatStringsSep " " cfg.vms;
        in
        ''
          export RESTIC_REPOSITORY_FILE="${repo}"
          export RESTIC_PASSWORD_FILE="${password}"

          # a leftover lock from a killed run blocks forget/prune forever
          ${pkgs.restic}/bin/restic -o "${sftpConfig}" unlock

          for vm in ${vms}; do
            # this retrieves the most recent snapshot. snapshots expire after 
            # 7 days but there is usually at least one snapshot.
            snap=$(${pkgs.incus}/bin/incus query "/1.0/virtual-machines/$vm/snapshots?recursion=1" \
              | ${pkgs.jq}/bin/jq -r 'sort_by(.created_at) | last | .name')
            [ "$snap" = "null" ] && { echo "no snapshot for $vm yet, skipping"; continue; }

            echo "backing up $vm@$snap"
            ${pkgs.incus}/bin/incus export "$vm/$snap" - --compression none \
              | ${pkgs.restic}/bin/restic backup -o "${sftpConfig}" \
                  --stdin --stdin-filename "$vm-$snap.tar" \
                  --host "${host}" --tag incus-image
          done

          ${pkgs.restic}/bin/restic -o "${sftpConfig}" forget --host "${host}" \
            --keep-daily 7 --keep-weekly 4
        '';
    };

    systemd.timers.incus-image-backup = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*-*-* 03:30:00";
        Persistent = true;
      };
    };

    # pruning tends to be slow, so it runs weekly rather than nightly
    systemd.services.incus-image-prune = {
      description = "Prune the image repo on the Storage Box";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      serviceConfig.Type = "oneshot";
      script = ''
        export RESTIC_REPOSITORY_FILE="${config.sops.secrets."restic-image-repo-${host}".path}"
        export RESTIC_PASSWORD_FILE="${config.sops.secrets."restic-image-password-${host}".path}"
        ${pkgs.restic}/bin/restic -o "sftp.args=-F ${config.sops.secrets."storagebox-ssh-config".path}" prune
      '';
    };

    systemd.timers.incus-image-prune = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "Sun *-*-* 05:00:00";
        Persistent = true;
      };
    };
  };
}
