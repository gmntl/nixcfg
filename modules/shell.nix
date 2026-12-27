top:
{
  flake.modules.homeManager.shell =
    { pkgs, config, lib, ... }:
    let
      openCommand = if pkgs.stdenv.hostPlatform.isDarwin then "open" else "xdg-open";
      zedCommand =
        if pkgs.stdenv.hostPlatform.isDarwin then
          ''^"${config.home.homeDirectory}/Applications/Home Manager Apps/Zed.app/Contents/MacOS/cli"''
        else
          "zeditor";
      jjPromptTemplate = ''
        separate(
          " ",
          if(empty, label("empty", "(empty)")),
          if(!empty, separate(
            " ",
            label("diff modified", "Δ" ++ self.diff().files().len()),
            label("diff added", "+" ++ self.diff().stat().total_added()),
            label("diff removed", "-" ++ self.diff().stat().total_removed()),
          )),
          coalesce(
            surround(
              "\"",
              "\"",
              if(
                description.first_line().substr(0, 24).starts_with(description.first_line()),
                description.first_line().substr(0, 24),
                description.first_line().substr(0, 23) ++ "…"
              )
            ),
            label(if(empty, "empty"), description_placeholder)
          ),
          bookmarks.join(", "),
          change_id.shortest(),
          commit_id.shortest(),
          if(conflict, label("conflict", "(conflict:" ++ self.conflicted_files().len() ++ ")")),
          if(divergent, label("divergent prefix", "(divergent)")),
          if(hidden, label("hidden prefix", "(hidden)")),
        )
      '';
    in
    {
      programs.direnv = {
        enable = true;
        nix-direnv.enable = true;
        enableNushellIntegration = true;
      };

      programs.nix-your-shell = {
        enable = true;
        enableNushellIntegration = true;
      };

      programs.nushell = {
        enable = true;
        loadSessionVariables = true;
        shellAliases = {
          zed = zedCommand;
          cd = "z";
          cat = "bat";
        };
        extraConfig = ''
          $env.config.show_banner = false

          def dstopall [] {
            docker ps -q | lines | each { |id| docker stop $id }
          }

          def cnew [name: string] {
            cargo new $"crates/($name)" --name $"(($env.PWD | path basename))-($name)" --lib
          }

          def vcompress [
            input: path
            size_mb: number
            --output (-o): path
            --audio-kbps: int = 128
          ] {
            let duration = (^ffprobe -v error -show_entries format=duration -of csv=p=0 $input | str trim | into float)
            let total_kbps = ($size_mb * 8000 * 0.97 / $duration)
            let video_kbps = (($total_kbps - $audio_kbps) | math floor)
            if $video_kbps <= 0 {
              error make { msg: $"($size_mb)MB is too small for a ($duration | math round)s video" }
            }
            let out = if $output == null {
              $input | path parse | update stem { |p| $"($p.stem)-($size_mb)mb" } | update extension "mp4" | path join
            } else { $output }
            let tmp = (mktemp -d)
            let passlog = ($tmp | path join "pass")
            ^ffmpeg -y -i $input -c:v libx264 -preset medium -b:v $"($video_kbps)k" -pass 1 -passlogfile $passlog -an -f null /dev/null
            ^ffmpeg -y -i $input -c:v libx264 -preset medium -b:v $"($video_kbps)k" -pass 2 -passlogfile $passlog -c:a aac -b:a $"($audio_kbps)k" -movflags +faststart $out
            rm -rf $tmp
            print $"($out): (ls $out | get 0.size)"
          }

          def --wrapped claude [model: string, ...rest] {
            npx @anthropic-ai/claude-code@latest --model $model --dangerously-skip-permissions ...$rest
          }
        '';
      };

      programs.ssh = {
        enable = true;
        package = pkgs.openssh;
        enableDefaultConfig = false;
        settings.ph = {
          HostName = "phack.sh";
          User = "gabriel";
          Port = 10022;
          SetEnv.TERM = "xterm-256color";
        };
        settings.caritas = {
          HostName = top.config.flake.serverAddress.ipv4;
          User = "gabriel";
          SetEnv.TERM = "xterm-256color";
        };
        settings.data = {
          HostName = "data.cs.purdue.edu";
          User = "gminatel";
          SetEnv.TERM = "xterm-256color";
        };
      };

      programs.zoxide = {
        enable = true;
        enableNushellIntegration = true;
      };

      programs.starship = {
        enable = true;
        enableNushellIntegration = true;
        settings = {
          right_format = "\${custom.jj}";
          custom.jj = {
            command = "jj --ignore-working-copy --no-integrate-operation --quiet --color always log --no-graph --revisions @ --template ${lib.escapeShellArg jjPromptTemplate}";
            when = true;
            shell = [ "sh" ];
            format = "$output";
          };
        };
      };

      programs.yazi = {
        enable = true;
        shellWrapperName = "y";
        settings = {
          manager.editor = "hx";
          opener = {
            image = [
              {
                run = ''${openCommand} "$@"'';
                desc = "Open";
                orphan = true;
              }
            ];
            video = [
              {
                run = ''${openCommand} "$@"'';
                desc = "Open";
                orphan = true;
              }
            ];
          };
          open.rules = [
            {
              mime = "image/*";
              use = "image";
            }
            {
              mime = "video/*";
              use = "video";
            }
          ];
        };
      };
    };
}
