{ config, inputs, ... }:
{
  flake.modules.darwin.core =
    { lib, pkgs, ... }:
    {
      nix.enable = false;

      nixpkgs.config.allowUnfree = true;

      system.primaryUser = "gabriel";
      users.knownUsers = [ "gabriel" ];
      users.users.gabriel = {
        name = "gabriel";
        uid = 501;
        gid = 20;
        home = "/Users/gabriel";
        shell = pkgs.nushell;
      };

      environment.systemPackages = with pkgs; [
        git
        nushell
        helix
        jujutsu
        gnumake
        pkg-config
        cmake
      ];

      environment.shells = [
        pkgs.nushell
        pkgs.zsh
      ];

      programs.zsh.enable = true;

      environment.systemPath = lib.mkOrder 1100 [
        "/opt/homebrew/bin"
        "/opt/homebrew/sbin"
      ];

      system.defaults.dock = {
        wvous-bl-corner = 4;
        wvous-br-corner = 2;
        wvous-tr-corner = 5;
      };

      system.defaults.CustomUserPreferences."com.apple.loginwindow" = {
        TALLogoutSavesState = false;
        LoginwindowLaunchesRelaunchApps = false;
      };

      documentation.doc.enable = false;
      system.tools.darwin-uninstaller.enable = false;

      fonts.packages = with pkgs; [
        noto-fonts
        noto-fonts-cjk-sans
        noto-fonts-color-emoji
        nerd-fonts.jetbrains-mono
      ];

      time.timeZone = config.flake.timeZone;
    };

  flake.modules.darwin.homebrew =
    { ... }:
    {
      homebrew = {
        enable = true;

        onActivation = {
          cleanup = "uninstall";
          autoUpdate = false;
          upgrade = false;
        };

        casks = [
          "microsoft-office"
        ];

        masApps = {
          Xcode = 497799835;
          "uBlock Origin Lite" = 6745342698;
        };
      };
    };

  flake.modules.homeManager.darwin =
    { lib, pkgs, ... }:
    let
      tomlFormat = pkgs.formats.toml { };
      jsonFormat = pkgs.formats.json { };

      startupApps = {
        omniwm = "OmniWM";
        ticktick = "TickTick";
        linearmouse = "LinearMouse";
        tinycast = "tinycast";
      };

      omniwmDefaults = fromTOML (builtins.readFile ../omniwm.toml);

      numbered =
        prefix: f:
        builtins.listToAttrs (
          map (n: {
            name = "${prefix}.${toString (n - 1)}";
            value = f n;
          }) (lib.range 1 9)
        );

      hotkeys = {
        "focus.left" = "Option+Left Arrow";
        "focus.down" = "Option+Down Arrow";
        "focus.up" = "Option+Up Arrow";
        "focus.right" = "Option+Right Arrow";

        "moveColumn.left" = "Control+Option+Left Arrow";
        "moveColumn.right" = "Control+Option+Right Arrow";
        "move.down" = "Control+Option+Down Arrow";
        "move.up" = "Control+Option+Up Arrow";

        "moveWindowToMonitor.left" = "Control+Option+Shift+Left Arrow";
        "moveWindowToMonitor.down" = "Control+Option+Shift+Down Arrow";
        "moveWindowToMonitor.up" = "Control+Option+Shift+Up Arrow";
        "moveWindowToMonitor.right" = "Control+Option+Shift+Right Arrow";
        "moveWindowToWorkspaceDown" = "Unassigned";
        "moveWindowToWorkspaceUp" = "Unassigned";

        "switchWorkspace.next" = "Option+U";
        "switchWorkspace.previous" = "Option+I";
        "moveColumnToWorkspaceDown" = "Control+Option+U";
        "moveColumnToWorkspaceUp" = "Control+Option+I";

        "consumeWindowIntoColumn" = "Option+Comma";
        "expelWindowFromColumn" = "Option+Period";

        "cycleSizeForward" = "Option+R";
        "cycleWindowSecondarySpanForward" = "Option+Shift+R";
        "toggleContainerFullPrimarySpan" = "Option+F";
        "toggleFullscreen" = "Option+Shift+F";
        "centerColumn" = "Option+C";
        "centerVisibleColumns" = "Control+Option+C";
        "toggleFocusedWindowFloating" = "Option+V";
        "toggleColumnTabbed" = "Option+W";

        "toggleOverview" = "Option+O";
        "openCommandPalette" = "Option+D";
        "toggleQuakeTerminal" = "Option+T";
        "focusMonitorNext" = "Option+Tab";

        "focusPrevious" = "Unassigned";
        "cycleSizeBackward" = "Unassigned";
        "raiseAllFloatingWindows" = "Unassigned";
      }
      // numbered "focusColumn" (_: "Unassigned")
      // numbered "moveColumnToWorkspace" (n: "Control+Option+${toString n}");

      omniwmSettings =
        (lib.recursiveUpdate omniwmDefaults {
          general.ipcEnabled = true;
          workspaceBar.enabled = false;
          gestures = {
            workspaceSwipeEnabled = true;
            workspaceSwipeAxis = "vertical";
            workspaceSwipeFingerCount = 3;
          };
          borders = {
            width = 2.0;
            color = {
              red = 0.776;
              green = 0.627;
              blue = 0.965;
              alpha = 1.0;
            };
          };
        })
        // {
          hotkeys = map (
            h: h // lib.optionalAttrs (hotkeys ? ${h.id}) { binding = hotkeys.${h.id}; }
          ) omniwmDefaults.hotkeys;
        };
    in
    {
      nixpkgs.overlays = [
        inputs.brew-nix.overlays.default
        (_: prev: {
          gfxstream = prev.gfxstream.overrideAttrs (old: {
            env = old.env // {
              NIX_CFLAGS_COMPILE = "-Wno-error=incompatible-pointer-types";
            };
          });
        })
      ];

      programs.nushell.extraEnv = ''
        use std/util "path add"
        path add [
          ($nu.home-dir | path join ".nix-profile" "bin")
          "/run/current-system/sw/bin"
          "/nix/var/nix/profiles/default/bin"
          "/opt/homebrew/bin"
          "/opt/homebrew/sbin"
          "/usr/local/bin"
        ]
      '';

      launchd.agents = lib.mapAttrs (_: app: {
        enable = true;
        config = {
          ProgramArguments = [
            "/usr/bin/open"
            "-a"
            app
          ];
          RunAtLoad = true;
        };
      }) startupApps;

      home.activation.pruneLoginItems = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run /usr/bin/osascript -e ${
          lib.escapeShellArg (
            "tell application \"System Events\" to delete (every login item whose "
            + lib.concatMapStringsSep " and " (app: "name is not \"${app}\"") (lib.attrValues startupApps)
            + ")"
          )
        } || echo "warning: could not prune login items" >&2
      '';

      home.activation.defaultTerminal = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        for uti in public.unix-executable public.shell-script com.apple.terminal.shell-script; do
          run ${lib.getExe' pkgs.duti "duti"} -s com.mitchellh.ghostty "$uti" all \
            || echo "warning: could not set ghostty as the handler for $uti" >&2
        done
      '';

      xdg.configFile."ghostty/config".text = ''
        background-opacity = 0.95
        background-blur-radius = 20
        macos-option-as-alt = true
        macos-titlebar-style = tabs
      '';

      xdg.configFile."linearmouse/linearmouse.json".source = jsonFormat.generate "linearmouse.json" {
        "$schema" = "https://schema.linearmouse.app/0.11.4";
        schemes = [
          {
            "if" = {
              device.category = "mouse";
            };
            scrolling = {
              reverse.vertical = true;
            };
          }
        ];
      };

      home.packages = with pkgs; [
        ghostty-bin
        spotify
        signal-desktop
        obsidian
        protonmail-desktop
        nom
        spicetify-cli
        docker
        docker-compose
        colima
        nh
        brewCasks.tinycast
        brewCasks.bitwarden
        (brewCasks.airmedia.overrideAttrs (old: {
          src = old.src.overrideAttrs { curlOptsList = [ "--user-agent" "Mozilla/5.0" ]; };
        }))
        brewCasks.ticktick
        brewCasks.whatsapp
        brewCasks.linearmouse
        brewCasks.zed-delta
        (brewCasks.rex-app.overrideAttrs {
          dontCheckForBrokenSymlinks = true;
        })
        (brewCasks.omniwm.overrideAttrs {
          postFixup = "find $out -name '._*' -delete";
        })
        brewCasks.jetbrains-toolbox
        brewCasks.obs
        brewCasks.claude
        brewCasks.helium-browser
        (lib.hiPrio dioxus-cli)
      ];

      xdg.configFile."omniwm/settings.toml".source =
        tomlFormat.generate "omniwm-settings.toml" omniwmSettings;
    };
}
