top@{ inputs, ... }:
{
  flake.modules.generic.base =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        git
        jujutsu
        helix
        nushell
        gnumake
        cmake
      ];
      environment.shells = [ pkgs.nushell ];
      users.users.gabriel.shell = pkgs.nushell;
    };

  flake.modules.nixos.base =
    { ... }:
    {
      imports = [ top.config.flake.modules.generic.base ];

      nix.settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        auto-optimise-store = true;
      };
    };

  flake.modules.homeManager.base =
    { pkgs, ... }:
    {
      imports = with top.config.flake.modules.homeManager; [
        shell
        dev
        helix
      ];

      home.username = "gabriel";
      home.homeDirectory =
        if pkgs.stdenv.hostPlatform.isDarwin then "/Users/gabriel" else "/home/gabriel";
      home.sessionVariables = {
        EDITOR = "hx";
        VISUAL = "hx";
        GIT_EDITOR = "hx";
      };

      home.packages = with pkgs; [
        python3
        nixd
        nodejs
        nixfmt
        taplo
        (typeshare.overrideAttrs { doCheck = false; })
        typos
        bat
        ripgrep
        fd
        eza
        zoxide
        dust
        diskus
        hexyl
        hyperfine
        tokei
        just
        zellij
        numbat
        pastel
        bottom
        fastfetch
        rage
        aria2
        ngrok
        gh
        ffmpeg
        inputs.lexeme.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];

      nixpkgs.config.allowUnfree = true;
      programs.home-manager.enable = true;
    };
}
