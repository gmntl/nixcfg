top:
let
  name = "assistant";
  model = "gpt-oss:20b";
  gpuModel = "hf.co/unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_XL";
  healthModel = "smollm2:135m";
  port = 11434;
  commonEnv = {
    OLLAMA_CONTEXT_LENGTH = "32768";
    OLLAMA_NUM_PARALLEL = "1";
    OLLAMA_FLASH_ATTENTION = "1";
    OLLAMA_KV_CACHE_TYPE = "q8_0";
  };
in
{
  flake.ollama = {
    inherit
      name
      model
      gpuModel
      healthModel
      port
      ;
  };

  flake.modules.nixos.ollama =
    { pkgs, ... }:
    {
      services.ollama = {
        enable = true;
        package = pkgs.ollama;
        host = "127.0.0.1";
        inherit port;
        loadModels = [ model ];
        environmentVariables = commonEnv // {
          OLLAMA_KEEP_ALIVE = "30m";
          OLLAMA_MAX_LOADED_MODELS = "1";
        };
      };
    };

  flake.modules.nixos.ollama-desktop =
    { pkgs, ... }:
    let
      systemctl = "${pkgs.systemd}/bin/systemctl";
    in
    {
      services.ollama = {
        enable = true;
        package = pkgs.ollama-rocm;
        host = "0.0.0.0";
        inherit port;
        loadModels = [
          gpuModel
          healthModel
        ];
        environmentVariables = commonEnv // {
          OLLAMA_KEEP_ALIVE = "5m";
        };
      };

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ port ];

      programs.gamemode.settings.custom = {
        start = "${systemctl} stop ollama.service";
        end = "${systemctl} start ollama.service";
      };

      security.polkit.extraConfig = ''
        polkit.addRule(function(action, subject) {
          if (action.id == "org.freedesktop.systemd1.manage-units" &&
              action.lookup("unit") == "ollama.service" &&
              subject.user == "gabriel") {
            return polkit.Result.YES;
          }
        });
      '';
    };

  flake.modules.darwin.ollama =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.ollama ];

      launchd.user.agents.ollama.serviceConfig = {
        ProgramArguments = [
          "${pkgs.ollama}/bin/ollama"
          "serve"
        ];
        EnvironmentVariables = commonEnv // {
          OLLAMA_HOST = "${top.config.flake.tailnet.fortitudo}:${toString port}";
          OLLAMA_KEEP_ALIVE = "5m";
        };
        RunAtLoad = true;
        KeepAlive = true;
        StandardOutPath = "/Users/gabriel/Library/Logs/ollama.log";
        StandardErrorPath = "/Users/gabriel/Library/Logs/ollama.log";
      };
    };
}
