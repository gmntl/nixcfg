top: {
  flake.headscaleUrl = "https://headscale.minatel.dev";

  flake.modules.nixos.headscale =
    { config, lib, ... }:
    let
      domain = lib.removePrefix "https://" top.config.flake.headscaleUrl;
      cfg = config.services.headscale;
    in
    {
      services.headscale = {
        enable = true;
        address = "127.0.0.1";
        port = 8080;
        settings = {
          server_url = top.config.flake.headscaleUrl;
          dns = {
            magic_dns = true;
            base_domain = "tail.minatel.dev";
            extra_records =
              map
                (name: {
                  inherit name;
                  type = "A";
                  value = top.config.flake.tailnet.caritas;
                })
                [
                  "ollama"
                  "ollama.tail.minatel.dev"
                  "darkspace.minatel.dev"
                  "rakazo.minatel.dev"
                  "adguard"
                  "adguard.tail.minatel.dev"
                  "chat"
                  "chat.tail.minatel.dev"
                  "books"
                  "books.tail.minatel.dev"
                  "grafana"
                  "grafana.tail.minatel.dev"
                ];
            nameservers.global = [ top.config.flake.tailnet.caritas ];
          };
        };
      };

      services.nginx = {
        enable = true;
        virtualHosts.${domain} = {
          enableACME = true;
          forceSSL = true;
          locations."/" = {
            proxyPass = "http://${cfg.address}:${toString cfg.port}";
            proxyWebsockets = true;
          };
        };
      };

      security.acme.acceptTerms = true;

      networking.firewall.allowedTCPPorts = [
        80
        443
      ];
    };
}
