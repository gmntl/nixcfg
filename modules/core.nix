top:
{
  flake.modules.nixos.core =
    { pkgs, ... }:
    {
      imports = [ top.config.flake.modules.nixos.base ];

      networking.networkmanager = {
        enable = true;
        wifi.powersave = false;
        dns = "none";
      };
      networking.nameservers = [
        "1.1.1.1"
        "8.8.8.8"
      ];
      services.nscd.enableNsncd = true;
      networking.hosts = with top.config.flake.serverAddress; {
        ${ipv4} = [ "server" ];
        ${ipv6} = [ "server" ];
      };

      time.timeZone = top.config.flake.timeZone;
      i18n.defaultLocale = "en_US.UTF-8";
      i18n.extraLocaleSettings = {
        LC_ADDRESS = "pt_BR.UTF-8";
        LC_IDENTIFICATION = "pt_BR.UTF-8";
        LC_MEASUREMENT = "pt_BR.UTF-8";
        LC_MONETARY = "pt_BR.UTF-8";
        LC_NAME = "pt_BR.UTF-8";
        LC_NUMERIC = "pt_BR.UTF-8";
        LC_PAPER = "pt_BR.UTF-8";
        LC_TELEPHONE = "pt_BR.UTF-8";
        LC_TIME = "pt_BR.UTF-8";
      };
      i18n.inputMethod = {
        enable = true;
        type = "ibus";
      };

      virtualisation.docker.enable = true;
      virtualisation.podman.enable = true;

      users.users.gabriel = {
        isNormalUser = true;
        description = "Gabriel";
        extraGroups = [
          "networkmanager"
          "wheel"
          "docker"
        ];
      };

      environment.systemPackages = with pkgs; [
        ghostty
        usbutils
        clang
        clang-tools
        libgcc
        gcc
        llvm
        ouch-rar
        xwayland-satellite
        grim
        slurp
        satty
      ];

      programs.nix-ld = {
        enable = true;
        libraries = with pkgs; [
          ncurses
          gmp
        ];
      };
      programs.mtr.enable = true;
      programs.gnupg.agent = {
        enable = true;
        enableSSHSupport = true;
      };
      programs.kdeconnect.enable = true;

      services = {
        openssh.enable = true;
        accounts-daemon.enable = true;
        power-profiles-daemon.enable = true;
        printing.enable = true;
        syncthing = {
          enable = true;
          user = "gabriel";
          group = "users";
          dataDir = "/home/gabriel";
          configDir = "/home/gabriel/.config/syncthing";
          openDefaultPorts = true;
        };
      };

      hardware.bluetooth = {
        enable = true;
        powerOnBoot = true;
      };

      nixpkgs.config.allowUnfree = true;
    };

  flake.modules.homeManager.core =
    { pkgs, ... }:
    {
      imports = with top.config.flake.modules.homeManager; [
        base
        editors
      ];

      home.stateVersion = "25.11";
      home.sessionVariables.TERMINAL = "ghostty";

      home.packages = [ pkgs.binocle ];
    };
}
