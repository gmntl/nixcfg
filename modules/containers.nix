let
  defaults = {
    disk = "20G";
    tcpPorts = [ ];
    udpPorts = [ ];
  };
  containers = builtins.mapAttrs (_: c: defaults // c) {
    codemygame = {
      id = 1;
      sshKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICvByfS94vF5SlYEgfyGH1Sf/q93qle8m3gPy0eh0LaU"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICwTfQhvSGHgPsZ9AzRLp5B8WSsbcwqu4j9nS8CY+0gG"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOHrE2hP8hkZnkHKNn+7F9WhF87O4jRnsHOfVCmBn+fT"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFpB8+EDCS+lLG9VNVlrfRc5lufJDpuDP2AgWZUkwTyD"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDaoLLfCSYohNm1t/o0bTnlGmhIziBhWylEh8+/1zeon"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICwSyqo6+z5n76qV7WD4/HO2YjE9q5z6rmonk4mSUzcr"
      ];
    };
    arhan = {
      id = 2;
      sshKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOszoxjIL7TtLJFZMThas9x573iKRnqkcy4HP4YyCAGz"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC5D/Bi471K5w8sKEc15G/EMQB1uq9LgmrsA+WpHiAi+"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICAxSQ93uNCnzP0erP5fg4kZRASi1IOsOXvLITS/Nav8"
      ];
    };
    lavender = {
      id = 3;
      sshKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO8GXCUk/CGL/1oolj+gnQq4LT0M04UrxIJZdr9FrIIw"
      ];
    };
  };
  sshPort = c: 2200 + c.id;
  interfaces = map (name: "ve-${name}") (builtins.attrNames containers);
in
{
  flake.modules.nixos.containers =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      assertions =
        let
          list = builtins.attrValues containers;
          tcp = lib.concatMap (c: [ (sshPort c) ] ++ c.tcpPorts) list;
          udp = lib.concatMap (c: c.udpPorts) list;
          fw = config.networking.firewall;
          ifaces = builtins.attrValues fw.interfaces;
          hostTcp = fw.allowedTCPPorts ++ lib.concatMap (i: i.allowedTCPPorts) ifaces;
          hostUdp = fw.allowedUDPPorts ++ lib.concatMap (i: i.allowedUDPPorts) ifaces;
        in
        [
          {
            assertion = lib.allUnique (map (c: c.id) list);
            message = "containers: two containers have the same id";
          }
          {
            assertion = lib.allUnique tcp && lib.allUnique udp;
            message = "containers: two containers use the same port";
          }
          {
            assertion = !lib.any (p: lib.elem p hostTcp) tcp && !lib.any (p: lib.elem p hostUdp) udp;
            message = "containers: a container port is already used by caritas";
          }
          {
            assertion = lib.all (p: p >= 1024) (tcp ++ udp);
            message = "containers: ports must be 1024 or higher, because container users do not have root";
          }
        ];

      networking.nat = {
        enable = true;
        internalInterfaces = interfaces;
      };

      networking.firewall.extraCommands = ''
        iptables -w -t raw -N containers 2>/dev/null || iptables -w -t raw -F containers
        iptables -w -t raw -C PREROUTING -j containers 2>/dev/null || iptables -w -t raw -A PREROUTING -j containers
      ''
      + lib.concatMapStrings (iface: ''
        iptables -w -t raw -A containers -i ${iface} -d 100.64.0.0/10 -j DROP
        iptables -w -t raw -A containers -i ${iface} -p tcp --dport 25 -j DROP
      '') interfaces;
      networking.firewall.extraStopCommands = ''
        iptables -w -t raw -D PREROUTING -j containers 2>/dev/null || true
        iptables -w -t raw -F containers 2>/dev/null || true
        iptables -w -t raw -X containers 2>/dev/null || true
      '';

      systemd.slices.machine-containers.sliceConfig = {
        CPUWeight = 20;
        IOWeight = 20;
        MemoryMax = "25%";
      };

      systemd.services = lib.mapAttrs' (
        name: c:
        lib.nameValuePair "container@${name}" {
          serviceConfig = {
            Slice = lib.mkForce "machine-containers.slice";
            ExecStartPre = lib.mkBefore [
              (pkgs.writeShellScript "container-disk-${name}" ''
                set -eu
                PATH=${
                  lib.makeBinPath [
                    pkgs.btrfs-progs
                    pkgs.coreutils
                  ]
                }
                dir=/var/lib/nixos-containers/${name}
                btrfs qgroup show / >/dev/null 2>&1 || btrfs quota enable --simple /
                mkdir -p /var/lib/nixos-containers
                btrfs subvolume show "$dir" >/dev/null 2>&1 || btrfs subvolume create "$dir"
                btrfs qgroup limit ${c.disk} "$dir"
              '')
            ];
          };
        }
      ) containers;

      containers = lib.mapAttrs (name: c: {
        autoStart = true;
        privateNetwork = true;
        privateUsers = "pick";
        hostAddress = "10.250.${toString c.id}.1";
        localAddress = "10.250.${toString c.id}.2";
        forwardPorts = [
          {
            hostPort = sshPort c;
            containerPort = 22;
          }
        ]
        ++ map (port: {
          hostPort = port;
          protocol = "tcp";
        }) c.tcpPorts
        ++ map (port: {
          hostPort = port;
          protocol = "udp";
        }) c.udpPorts;

        config =
          { lib, pkgs, ... }:
          {
            system.stateVersion = "26.05";

            networking.useHostResolvConf = lib.mkForce false;
            networking.nameservers = [
              "1.1.1.1"
              "9.9.9.9"
            ];
            services.resolved.enable = true;

            networking.firewall.allowedTCPPorts = c.tcpPorts;
            networking.firewall.allowedUDPPorts = c.udpPorts;

            services.openssh = {
              enable = true;
              settings = {
                PasswordAuthentication = false;
                KbdInteractiveAuthentication = false;
                PermitRootLogin = "no";
              };
            };

            users.users.${name} = {
              isNormalUser = true;
              linger = true;
              openssh.authorizedKeys.keys = c.sshKeys;
            };

            users.motd =
              ''
                Hey, ${name}!

                To install tools:
                  nix shell nixpkgs#<pkg>          for this shell only
                  nix profile add nixpkgs#<pkg>    keep it installed
                  echo "use flake" > .envrc        per project with direnv

                If you need any forwarded ports just let me know!
              '';

            systemd.tmpfiles.rules = [
              "d /nix/var/nix/profiles/per-user 0755 root root -"
              "d /nix/var/nix/profiles/per-user/${name} 0755 ${name} users -"
              "L /home/${name}/.nix-profile - - - - /nix/var/nix/profiles/per-user/${name}/profile"
            ];

            nix.settings.experimental-features = [
              "nix-command"
              "flakes"
            ];

            programs.direnv.enable = true;

            environment.systemPackages = with pkgs; [
              git
              helix
              tmux
              htop
            ];
          };
      }) containers;
    };
}
