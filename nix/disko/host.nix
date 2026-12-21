{
  config,
  lib,
  ...
}:
{
  options = {
    homelab.disk = lib.mkOption {
      type = lib.types.str;
      description = "Disk to install on.";
      example = "/dev/nvme0n1";
    };

    homelab.rootSize = lib.mkOption {
      type = lib.types.str;
      default = "150G";
      description = "Size of the btrfs root partition.";
    };
  };

  config = {
    boot.loader.systemd-boot.enable = true;

    boot.initrd.availableKernelModules = [
      "nvme"
      "ahci"
      "sd_mod"

      # virtio_* are enabled so that the config can be tested in a vm
      "virtio_pci"
      "virtio_blk"
      "virtio_scsi"
    ];

    # enables the emergency shell in case of an issue during the bootup
    boot.initrd.systemd.emergencyAccess = true;

    disko.devices = {
      disk.main = {
        type = "disk";
        device = config.homelab.disk;
        content = {
          type = "gpt";
          partitions = {
            esp = {
              size = "512M";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "umask=0077" ];
              };
            };
            root = {
              size = config.homelab.rootSize;
              content = {
                type = "btrfs";
                extraArgs = [ "-f" ];
                subvolumes = {
                  "/@" = {
                    mountpoint = "/";
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                    ];
                  };
                  "/@nix" = {
                    mountpoint = "/nix";
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                    ];
                  };
                  "/@log" = {
                    mountpoint = "/var/log";
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                    ];
                  };
                };
              };
            };
            lvm = {
              size = "100%";
              content = {
                type = "lvm_pv";
                vg = "incus";
              };
            };
          };
        };
      };

      lvm_vg.incus = {
        type = "lvm_vg";
        lvs = { };
      };
    };
  };
}
