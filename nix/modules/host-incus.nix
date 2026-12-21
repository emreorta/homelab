{
  config,
  lib,
  pkgs,
  ...
}:
let
  # each guest gets an incus profile with its cpu, memory, and disk size
  guestProfiles = lib.mapAttrsToList (
    name: guest: {
      inherit name;
      description = "Resource configuration for the ${name} VM";
      config = {
        "limits.cpu" = toString guest.cpu;
        "limits.memory" = guest.memory;
      };
      devices = {
        root = {
          type = "disk";
          path = "/";
          pool = "default";
          size = guest.disk;
        };
      };
    }
  ) config.homelab.incus.guests;
in
{
  options.homelab.incus.guests = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          cpu = lib.mkOption {
            type = lib.types.int;
            description = "Cores given to the VM.";
          };
          memory = lib.mkOption {
            type = lib.types.str;
            description = "Memory given to the VM.";
          };
          disk = lib.mkOption {
            type = lib.types.str;
            description = "Root disk size of the VM.";
          };
        };
      }
    );
    default = { };
    description = "Guests running on this host and their sizes.";
  };

  config = {
    networking.nftables.enable = true;

    boot.kernelModules = [
      "dm_mod"
      "dm_thin_pool"
      "dm_snapshot"
    ];

    virtualisation.incus = {
      enable = true;
      preseed = {
        storage_pools = [
          {
            name = "default";
            driver = "lvm";
            config = {
              source = "incus";
              "lvm.thinpool_name" = "IncusThinPool";
            };
          }
        ];
        profiles = [
          {
            name = "default";
            description = "Default profile";
            config = {
              "snapshots.schedule" = "0 3 * * *";
              "snapshots.expiry" = "7d";
            };
            devices = {
              eth0 = {
                type = "nic";
                name = "eth0";
                nictype = "bridged";
                parent = "br0";
              };
              root = {
                type = "disk";
                path = "/";
                pool = "default";
              };
            };
          }
        ] ++ guestProfiles;
      };
    };

    environment.etc."lvm/lvmlocal.conf".text = ''
      activation {
          thin_pool_autoextend_threshold = 80
          thin_pool_autoextend_percent = 20
      }
    '';

    sops.secrets."ntfy-url".sopsFile = ../secrets/alerting.yaml;

    systemd.services.incus-thinpool-check = {
      description = "Check the incus thin pool and send an alert if it's above 80%";
      serviceConfig.Type = "oneshot";
      script = ''
        percent=$(${pkgs.lvm2}/bin/lvs --noheadings --nosuffix -o data_percent incus/IncusThinPool 2>/dev/null | tr -d ' ') || exit 0
        if ${pkgs.gawk}/bin/awk -v p="''${percent:-0}" 'BEGIN { exit !(p > 80) }'; then
          ${pkgs.curl}/bin/curl -sf -X POST \
            -d "incus thin pool on ${config.networking.hostName} at $percent%" \
            "$(cat ${config.sops.secrets."ntfy-url".path})"
        fi
      '';
    };

    systemd.timers.incus-thinpool-check = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "hourly";
        Persistent = true;
      };
    };
  };
}
