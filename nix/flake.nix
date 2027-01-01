{
  description = "NixOS hosts and Incus guests for the homelab";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    nixpkgsUnstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgsUnstable,
      disko,
      sops-nix,
      ...
    }:
    let
      system = "x86_64-linux";

      commonHost = {
        time.timeZone = "Europe/Berlin";

        sops.age.keyFile = "/var/lib/sops-nix/key.txt";
        sops.age.generateKey = false;

        nix.settings.experimental-features = [
          "nix-command"
          "flakes"
        ];

        # it sometimes takes a while to update the cache,
        # so always resolve the branch ref fresh instead
        nix.settings.tarball-ttl = 0;

        services.openssh = {
          enable = true;
          settings.PasswordAuthentication = false;
        };

        services.fail2ban = {
          enable = true;
          jails.sshd.settings = {
            enabled = true;
            mode = "aggressive";
          };
        };

        # sudo without a password. ideally, there should be a password
        # but the login is only allowed via the ssh key.
        security.sudo.wheelNeedsPassword = false;

        users.users.emre = {
          isNormalUser = true;
          extraGroups = [
            "wheel"
            "incus-admin"
          ];
          openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAZtlhxQgHNCjzTkkW4kiVhv41Itgh8T5TRjgHbDCFQn homelab"
          ];
        };

        # needed for remote administration from the workstation via incus
        networking.firewall.allowedTCPPorts = [ 8443 ];

        system.stateVersion = "26.05";
      };

      mkHost =
        extraModules:
        nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            commonHost
            disko.nixosModules.disko
            sops-nix.nixosModules.sops
            ./disko/host.nix
            ./modules/host-incus.nix
            ./modules/host-network.nix
            ./modules/host-backup.nix
            ./modules/storagebox.nix
          ] ++ extraModules;
        };

      mkGuest =
        extraModules:
        nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            (nixpkgs + "/nixos/modules/virtualisation/incus-virtual-machine.nix")
            sops-nix.nixosModules.sops
            ./modules/guest-common.nix
            ./modules/storagebox.nix
          ] ++ extraModules;
        };
    in
    {
      nixosConfigurations = {
        waffle = mkHost [
          ./hosts/waffle.nix
          ./modules/vfio-intel.nix
        ];
        pancake = mkHost [
          ./hosts/pancake.nix
          ./modules/vfio-intel.nix
        ];
        donut = mkHost [ ./hosts/donut.nix ];

        simit = mkGuest [
          ./guests/simit.nix
          ./modules/k3s.nix
          ./modules/restic-data.nix
        ];
        cuernito = mkGuest [
          ./guests/cuernito.nix
          ./modules/k3s.nix
          ./modules/restic-data.nix
        ];
        schnecke = mkGuest [
          ./guests/schnecke.nix
          ./modules/k3s.nix
          ./modules/restic-data.nix
        ];
        utility = mkGuest [
          ./guests/utility.nix
          ./modules/restic-data.nix
          ./modules/opencode.nix
          {
            nixpkgs.overlays = [
              (_final: _prev: {
                opencode = nixpkgsUnstable.legacyPackages.${system}.opencode;
              })
            ];
          }
        ];
      };
    };
}
