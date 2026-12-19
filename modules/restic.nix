{
  flake.modules.nixos.restic =
    { pkgs, ... }:
    let
      snapshot = "/.restic-snapshot";
      passwordFile = "/var/lib/restic-password";
      rcloneConfigFile = "/var/lib/restic-rclone.conf";
      btrfs = "${pkgs.btrfs-progs}/bin/btrfs";
      stateDirs =
        names:
        builtins.concatMap (n: [
          "${snapshot}/var/lib/${n}"
          "${snapshot}/var/lib/private/${n}"
        ]) names;
    in
    {
      environment.systemPackages = [ pkgs.rclone ];

      services.restic.backups.offsite = {
        repository = "rclone:backup:caritas";
        inherit passwordFile rcloneConfigFile;
        initialize = true;

        backupPrepareCommand = ''
          if [ -e ${snapshot} ]; then ${btrfs} subvolume delete ${snapshot}; fi
          ${btrfs} subvolume snapshot -r / ${snapshot}
        '';
        backupCleanupCommand = ''
          if [ -e ${snapshot} ]; then ${btrfs} subvolume delete ${snapshot}; fi
        '';

        paths = [
          "${snapshot}/var/lib"
          "${snapshot}/srv"
        ];
        exclude =
          stateDirs [
            "ollama"
            "open-webui/hf_home"
            "open-webui/transformers_home"
            "open-webui/data/cache"
            "AdGuardHome/data/filters"
            "victoriametrics"
          ]
          ++ map (d: "${snapshot}/var/lib/docker/${d}") [
            "overlay2"
            "image"
            "containers"
            "buildkit"
            "tmp"
          ]
          ++ [
            "${snapshot}/var/lib/systemd/coredump"
            "${snapshot}/var/lib/nixos-containers"
          ];
        extraBackupArgs = [ "--exclude-caches" ];

        timerConfig = {
          OnCalendar = "04:00";
          RandomizedDelaySec = "1h";
          Persistent = true;
        };
        pruneOpts = [
          "--keep-daily 7"
          "--keep-weekly 4"
          "--keep-monthly 6"
        ];
        runCheck = true;
        checkOpts = [ "--read-data-subset=1%" ];
      };

      systemd.services.restic-backups-offsite.unitConfig = {
        ConditionPathExists = [
          passwordFile
          rcloneConfigFile
        ];
        OnFailure = "notify-failure@%n.service";
      };
    };
}
