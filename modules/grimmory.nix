top@{ inputs, ... }:
let
  tailnet = top.config.flake.tailnet;
  domain = "books.tail.minatel.dev";
  port = 6060;
  passwordFile = "/var/lib/grimmory-db-password";
in
{
  flake.modules.nixos.grimmory =
    { lib, pkgs, ... }:
    {
      imports = [ "${inputs.nixpkgs}/nixos/modules/services/web-apps/grimmory.nix" ];

      services.grimmory = {
        enable = true;
        package = inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.grimmory;
        host = "127.0.0.1";
        inherit port;
        database = { inherit passwordFile; };
      };

      systemd.services.grimmory.serviceConfig.StateDirectory = lib.mkForce [
        "grimmory"
        "grimmory/books"
        "grimmory/bookdrop"
      ];

      systemd.services.grimmory-db-password = {
        requiredBy = [ "grimmory.service" ];
        before = [ "grimmory.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          UMask = "0077";
        };
        script = ''
          [ -s ${passwordFile} ] || head -c 32 /dev/urandom | base64 | tr -d '\n' > ${passwordFile}
        '';
      };

      services.nginx = {
        enable = true;
        virtualHosts.${domain} = {
          serverAliases = [ "books" ];
          listen = [
            {
              addr = tailnet.caritas;
              port = 80;
            }
          ];
          locations."/" = {
            proxyPass = "http://127.0.0.1:${toString port}";
            proxyWebsockets = true;
            extraConfig = ''
              proxy_buffering off;
              proxy_read_timeout 900s;
              client_max_body_size 2g;
            '';
          };
        };
      };
    };
}
