{ config, inputs, ... }:
let
  nixos = config.flake.modules.nixos;
  hm = config.flake.modules.homeManager;
  sshKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKoIJOXJxo8qvxwGL/c2IFvNgNlXEI6564fcwVYAJhfE gabriel@minatel.dev"
    "ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBOaQl+6c95Y1pDqRwLU1c4jQVcJ6cuI5woLcJuqV8YhTtTe2cqLbfkZhWcs7DfiTA7C4SG35Op1Hde0tkIf0Bh8="
    "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAhuN80XulGmIitOkAvuO/fRa2PrSe9PXdePwEJI0HFrknC7AWxPy2bJ43+UZEVUVVUFYeQCcO1WDMmN5SGEX7/1mGwqb2bx+sopq5rkRurTqKmaaOegJX84R0ihhkhBS7yocuwjQ7ZmHJjoHRqvPP/6oYhLqTbFBRQyh3/hIwAxaKd8n2WhKd+eVPAsqhr/B+UZ13I8Y0oPC11C46X9lc2zA/GiLg7hV43Pj1nb5NOQOtuu/j/dDi7yA8Wt8aBmb3Og5I5vw7U/sZH5dZ7hOu25muG7uZGwOBsNhfovY77m9exjtagcIAfVc4iAxUdUAQstBpcByWQbCdKKWesHwDMEOZZ9LomageGa/6+ms0A9GIaS+F1+p78D5rRais07v72seYT8d2Lawd5d7AEZQBrGCh3mU37nlgjGZpTd6HkVoIKuR4nc0x/wLlebKABkDG9/MprG17qclw/rjOH895/pAX7aIsdKz9Rxi+ClSmxCq+M0Yfq6vqzJZDkdHRQQqGCZet33cwqRsFODgR/sfbTvce7iMmV8UE8J0RRGzC8TISvyKV36KtXG60J0gQTmutplgIlKS4OUvdbDrEa6hjuwB4RE6xMGbdFFy8O0+Dm7Qly3p+IPDm2m1bax3uETadh29JPW0i8XYWY8Q3t9DWH5WaNZS0FjXkVbrghMowj5ugUA1v73yxqsTiPu/e2ZcNeiwEQFmWDKyBWqu+LqpYSb6rnHcNjdIiGSkKNnjddnEq9xpfq8azzggBKRXw+zGKNY5IXjYwCa5dWsxujge6od7ieacXfN2T7CJZ3HCylJ73o+apqP+p605VYj3fcLEIdWC4FTDVFm/uNdxrKo1sNz2fUi2uTgqCsJUMG+/GkDal3Y9QxauqnW5mSnKjQlCwSA4q7bh3MHynDQ2tkoBeY/iyjCk1Ro6Ux8Mq/XOJGvjHHyjRjYLxOENTvSBBLlehMAIy/fTGez3QC1mfTvLMGIhc0NcYkgnMr80YFkGet7W3GgKIyiUiAEaI4LxhDmqv1PLL24mwtuN6oWQX9astsSBSXfxxK7eBY1Zd4CZyvLBnbrD9He6BlesuI3vzJB1hzrx3bbcldQH6J8Ns92CH+vzy4uTb9DsLR1k9wdS6/uHT6rihECQ/BtsfVGLA119YoMSY9SolMfVijeBSG7NI1xCah74Y6ddJJ+X6iznQSGjF6k+wN17LUQC9t5dlzyz5cUBSt4L0O6xT0eqjvu8Yly8lgD+ppqbzuAl+j0G1pH/TAUi6j7nboFa9mPgCwK8Ee7t4G+Xa7yQcSWMlVxGuLqrewoOeFiYbY81x4vZx9HRbeaieAeC+E+E17bgw9A6NVjwcRz2N5bqiadNgJ24KSZDkqwIb6+1ybZQwiUku9cshWOp8STIv1Bv3QWETNxw0ELaXwrMP+NbcWzKJN73QPLjZJT0Eov+rwIASiXAD3PE5V47eisQiX+wLZtMp3prDTBoaIOfrs4uYw/fKSYYU+MHJshIRx+T6qbVBbqIezkaCgYfK7GEKmmBl35+h+FCeIsU5cu2pFqGSy4rdPMtjxXpOOFER24lzHoVSqYj/dV1dfoVtMRdAeb3Pk8VeqzCP/1knFWWLCts8obOkcHC4b4QYpxBNywT28fsZKY6wHVZXaTOeBm36tWI6modMmqs/twg0ulVbPqAz1P2OWV5+Mbf0cH4c92oc08VEOg96oTWQHDyelatqpJnDFo9SPX6VKGhw2uWeQAsZOX6+585b5qOTCbfS66IWClVKGeWHPnDzmMIXBHYIPMSRtRtNbJS3 gabriel@minatel.dev"
  ];
  address = config.flake.serverAddress;
in
{
  flake.serverAddress = {
    ipv4 = "158.69.26.57";
    ipv6 = "2607:5300:60:7f39::1";
  };

  flake.modules.nixos.server-disks =
    { ... }:
    let
      part = n: "/dev/disk/by-partlabel/disk-nvme${toString n}-root";
      btrfsOpts = [
        "compress=zstd"
        "noatime"
        "device=${part 0}"
        "device=${part 1}"
        "x-systemd.requires=${part 0}"
        "x-systemd.requires=${part 1}"
      ];
      subvol = mountpoint: {
        inherit mountpoint;
        mountOptions = btrfsOpts;
      };
      disk = device: esp: root: {
        type = "disk";
        inherit device;
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              size = "1G";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = esp;
                mountOptions = [
                  "umask=0077"
                  "nofail"
                ];
              };
            };
            root = {
              size = "100%";
            }
            // root;
          };
        };
      };
    in
    {
      disko.devices.disk = {
        nvme0 = disk "/dev/disk/by-id/nvme-SAMSUNG_MZVL2512HCJQ-00B07_S63CNX0Y909484" "/boot" { };
        nvme1 = disk "/dev/disk/by-id/nvme-SAMSUNG_MZVL2512HCJQ-00B07_S63CNX0YA00788" "/boot-fallback" {
          content = {
            type = "btrfs";
            extraArgs = [
              "-f"
              "-d"
              "raid1"
              "-m"
              "raid1"
              (part 0)
            ];
            subvolumes = {
              "@root" = subvol "/";
              "@nix" = subvol "/nix";
              "@home" = subvol "/home";
              "@log" = subvol "/var/log";
            };
          };
        };
      };

      services.btrfs.autoScrub = {
        enable = true;
        fileSystems = [ "/" ];
      };

      boot.initrd.systemd.emergencyAccess = true;

      boot.loader.grub = {
        enable = true;
        efiSupport = true;
        efiInstallAsRemovable = true;
        mirroredBoots = [
          {
            devices = [ "nodev" ];
            path = "/boot";
          }
          {
            devices = [ "nodev" ];
            path = "/boot-fallback";
          }
        ];
        configurationLimit = 10;
      };
      boot.loader.efi.canTouchEfiVariables = false;
    };

  flake.modules.nixos.server-host =
    { pkgs, ... }:
    {
      imports = [
        ./_server/hardware-configuration.nix
        nixos.base
      ];

      nixpkgs.hostPlatform = "x86_64-linux";
      networking.hostName = "caritas";
      system.stateVersion = "26.05";
      time.timeZone = "UTC";

      networking.useDHCP = false;
      networking.useNetworkd = true;
      systemd.network.networks."10-wan" = {
        matchConfig.MACAddress = "34:5a:60:01:5c:6c";
        address = [
          "${address.ipv4}/24"
          "${address.ipv6}/64"
        ];
        routes = [
          { Gateway = "158.69.26.254"; }
          {
            Gateway = "2607:5300:60:7fff:ff:ff:ff:ff";
            GatewayOnLink = true;
          }
        ];
        dns = [
          "213.186.33.99"
          "1.1.1.1"
          "2606:4700:4700::1111"
        ];
        networkConfig.IPv6AcceptRA = false;
        linkConfig.RequiredForOnline = "routable";
      };
      services.resolved.enable = true;

      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "prohibit-password";
        };
      };

      users.users.root.openssh.authorizedKeys.keys = sshKeys;
      users.users.gabriel = {
        isNormalUser = true;
        extraGroups = [ "wheel" ];
        openssh.authorizedKeys.keys = sshKeys;
      };
      security.sudo.wheelNeedsPassword = false;

      nix.settings.trusted-users = [
        "root"
        "@wheel"
      ];
      nix.gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 30d";
      };

      environment.systemPackages = with pkgs; [
        htop
        tmux
      ];
    };

  flake.modules.homeManager.server-host =
    { lib, ... }:
    {
      imports = [ hm.base ];

      home.stateVersion = "26.05";
      home.enableNixpkgsReleaseCheck = false;

      programs.git.signing.signByDefault = lib.mkForce false;
      programs.jujutsu.settings.revsets.git-sign-on-push = lib.mkForce "none()";
    };

  flake.nixosConfigurations.server = inputs.nixpkgs-stable.lib.nixosSystem {
    specialArgs = { inherit inputs; };
    modules = [
      inputs.disko.nixosModules.disko
      nixos.server-disks
      nixos.server-host
      nixos.vaultwarden
      nixos.headscale
      nixos.tailscale-exit-node
      nixos.stalwart
      nixos.ollama
      nixos.litellm
      nixos.rakazo
      nixos.darkspace
      nixos.adguardhome
      nixos.open-webui
      nixos.grimmory
      nixos.ntfy
      nixos.restic
      nixos.syncthing
      nixos.containers
      nixos.monitoring

      inputs.home-manager.nixosModules.home-manager
      {
        home-manager.users.gabriel = hm.server-host;
        home-manager.backupFileExtension = "hm-bak";
      }
    ];
  };
}
