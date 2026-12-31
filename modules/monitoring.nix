top:
let
  tailnet = top.config.flake.tailnet;
  domain = "grafana.tail.minatel.dev";
  alertTokenFile = "/var/lib/ntfy-alert-token";
  textfileDir = "/var/lib/node-exporter-textfile";
  ports = {
    grafana = 3001;
    victoriametrics = 8428;
    node = 9100;
    cadvisor = 8091;
    ntfyBridge = 8092;
    blackbox = 9115;
  };
  local = port: "127.0.0.1:${toString port}";
  ds = {
    type = "prometheus";
    uid = "victoriametrics";
  };

  containersSlice = "/machine.slice/machine-containers.slice";
  containerUnits = ''id=~"${containersSlice}/container@[^/]+[.]service"'';
  serviceUnits = ''id=~"/system[.]slice/[^/]+[.]service"'';
  byContainer =
    expr: ''label_replace(${expr}, "container", "$1", "id", ".*/container@([^/]+)[.]service")'';
  byService =
    expr: ''label_replace(${expr}, "service", "$1", "id", "/system[.]slice/([^/]+)[.]service")'';
  byVeth = expr: ''label_replace(${expr}, "container", "$1", "device", "ve-(.+)")'';

  pos = x: y: w: h: {
    inherit
      x
      y
      w
      h
      ;
  };
  q = refId: legendFormat: expr: { inherit refId legendFormat expr; };
  row = y: title: {
    type = "row";
    inherit title;
    gridPos = pos 0 y 24 1;
    collapsed = false;
    panels = [ ];
  };
  panel = type: title: gridPos: defaults: targets: {
    inherit type title gridPos;
    datasource = ds;
    targets = map (t: { datasource = ds; } // t) targets;
    fieldConfig = {
      inherit defaults;
      overrides = [ ];
    };
  };
  percent = {
    unit = "percentunit";
    min = 0;
    max = 1;
  };

  dashboard = {
    uid = "caritas";
    title = "caritas";
    schemaVersion = 39;
    refresh = "1m";
    time = {
      from = "now-24h";
      to = "now";
    };
    panels = [
      (row 0 "Host")
      (panel "stat" "CPU used" (pos 0 1 6 4) percent [
        (q "A" "" ''1 - avg(rate(node_cpu_seconds_total{mode="idle"}[$__rate_interval]))'')
      ])
      (panel "stat" "Memory used" (pos 6 1 6 4) percent [
        (q "A" "" "1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes")
      ])
      (panel "stat" "Disk used" (pos 12 1 6 4) percent [
        (q "A" ""
          ''1 - node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}''
        )
      ])
      (panel "stat" "Uptime" (pos 18 1 6 4) { unit = "s"; } [
        (q "A" "" "time() - node_boot_time_seconds")
      ])

      (row 5 "Containers")
      (panel "timeseries" "CPU (cores)" (pos 0 6 12 8) { unit = "short"; } [
        (q "A" "{{container}}" (
          byContainer "rate(container_cpu_usage_seconds_total{${containerUnits}}[$__rate_interval])"
        ))
      ])
      (panel "timeseries" "Memory" (pos 12 6 12 8) { unit = "bytes"; } [
        (q "A" "{{container}}" (byContainer "container_memory_working_set_bytes{${containerUnits}}"))
        (q "B" "limit, all containers" ''container_spec_memory_limit_bytes{id="${containersSlice}"}'')
      ])
      (panel "bargauge" "Disk used of limit" (pos 0 14 12 8) percent [
        (q "A" "{{container}}" "nixos_container_disk_used_bytes / nixos_container_disk_limit_bytes")
      ])
      (panel "timeseries" "Network" (pos 12 14 12 8) { unit = "Bps"; } [
        (q "A" "{{container}} download" (
          byVeth ''rate(node_network_transmit_bytes_total{device=~"ve-.+"}[$__rate_interval])''
        ))
        (q "B" "{{container}} upload" (
          byVeth ''rate(node_network_receive_bytes_total{device=~"ve-.+"}[$__rate_interval])''
        ))
      ])

      (row 22 "Services")
      (panel "timeseries" "Top CPU (cores)" (pos 0 23 12 8) { unit = "short"; } [
        (q "A" "{{service}}" (
          byService "topk(8, rate(container_cpu_usage_seconds_total{${serviceUnits}}[$__rate_interval]))"
        ))
      ])
      (panel "timeseries" "Top memory" (pos 12 23 12 8) { unit = "bytes"; } [
        (q "A" "{{service}}" (byService "topk(8, container_memory_working_set_bytes{${serviceUnits}})"))
      ])
    ];
  };

  httpProbes = {
    AdGuard = "http://127.0.0.1:3000/";
    Chat = "http://127.0.0.1:8082/health";
    Darkspace = "https://darkspace.minatel.dev/";
    Grafana = "http://${local ports.grafana}/api/health";
    Headscale = "${top.config.flake.headscaleUrl}/health";
    LiteLLM = "http://127.0.0.1:4000/health/liveliness";
    Mail = "https://mail.minatel.dev/healthz/live";
    Ntfy = "https://ntfy.minatel.dev/v1/health";
    Rakazo = "https://rakazo.minatel.dev/";
    Vaultwarden = "https://vault.minatel.dev/alive";
  };

  uptimeQuery = ''
    WITH (
      up(w) = sum_over_time(probe_success[w] offset -1d) default 0,
      first = tfirst_over_time(probe_success[91d] offset -1d),
      end = clamp_max(time() + 86400, now() - 60),
      ratio(w, start) = clamp_max(up(w) * 30 / clamp_min(end - clamp_min(first, start), 30), 1),
      total = range_last(ratio(90d, time() - 89 * 86400)),
    )
    ratio(1d, time())
      * on(service) group_left(uptime)
      count_values("uptime", floor(total * 10000) / 100) by (service)
  '';

  statusDashboard = {
    uid = "status";
    title = "Status";
    schemaVersion = 39;
    refresh = "1m";
    time = {
      from = "now-89d/d";
      to = "now";
    };
    timezone = "utc";
    panels = [
      (
        panel "status-history" "Uptime, last 90 days" (pos 0 0 24 18) (
          percent
          // {
            decimals = 2;
            color.mode = "thresholds";
            custom = {
              fillOpacity = 100;
              lineWidth = 0;
            };
            thresholds = {
              mode = "absolute";
              steps = [
                {
                  color = "red";
                  value = null;
                }
                {
                  color = "orange";
                  value = 0.95;
                }
                {
                  color = "yellow";
                  value = 0.99;
                }
                {
                  color = "green";
                  value = 0.999;
                }
              ];
            };
          }
        ) [ (q "A" "{{service}}  {{uptime}}%" uptimeQuery // { interval = "1d"; }) ]
        // {
          options = {
            showValue = "never";
            rowHeight = 0.7;
            colWidth = 0.7;
            legend.showLegend = false;
            tooltip.mode = "single";
          };
        }
      )
    ];
  };

  rule = uid: title: expr: threshold: duration: summary: {
    inherit uid title;
    condition = "C";
    "for" = duration;
    noDataState = "OK";
    execErrState = "Error";
    annotations.summary = summary;
    data = [
      {
        refId = "A";
        datasourceUid = ds.uid;
        relativeTimeRange = {
          from = 600;
          to = 0;
        };
        model = {
          refId = "A";
          inherit expr;
          instant = true;
        };
      }
      {
        refId = "C";
        datasourceUid = "__expr__";
        model = {
          refId = "C";
          type = "threshold";
          expression = "A";
          conditions = [
            {
              evaluator = {
                type = "gt";
                params = [ threshold ];
              };
            }
          ];
        };
      }
    ];
  };
in
{
  flake.modules.nixos.monitoring =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      probeJob = module: targets: {
        job_name = "probe-${module}";
        metrics_path = "/probe";
        params.module = [ module ];
        static_configs = lib.mapAttrsToList (service: target: {
          targets = [ target ];
          labels = { inherit service; };
        }) targets;
        relabel_configs = [
          {
            source_labels = [ "__address__" ];
            target_label = "__param_target";
          }
          {
            source_labels = [ "__param_target" ];
            target_label = "instance";
          }
          {
            target_label = "__address__";
            replacement = local ports.blackbox;
          }
        ];
      };
      containerProbes = lib.mapAttrs' (
        name: c: lib.nameValuePair "Container ${name}" "${c.localAddress}:22"
      ) config.containers;
      grafanaDir = config.services.grafana.dataDir;
      dashboards = pkgs.linkFarm "grafana-dashboards" [
        {
          name = "node-exporter-full.json";
          path = pkgs.fetchurl {
            url = "https://raw.githubusercontent.com/rfmoz/grafana-dashboards/379822b9c49a10a3d42c3eec5ed8e6b24271c7bc/prometheus/node-exporter-full.json";
            hash = "sha256-wueaXq0VU34OvidqKHjJXWKGyhq42yzX9p1LqMB53n4=";
          };
        }
        {
          name = "caritas.json";
          path = pkgs.writeText "caritas.json" (builtins.toJSON dashboard);
        }
        {
          name = "status.json";
          path = pkgs.writeText "status.json" (builtins.toJSON statusDashboard);
        }
      ];
    in
    {
      services.victoriametrics = {
        enable = true;
        listenAddress = local ports.victoriametrics;
        retentionPeriod = "90d";
        prometheusConfig = {
          global.scrape_interval = "30s";
          scrape_configs =
            map
              (job: {
                job_name = job.name;
                static_configs = [
                  {
                    targets = [ (local job.port) ];
                    labels.instance = config.networking.hostName;
                  }
                ];
              })
              [
                {
                  name = "node";
                  port = ports.node;
                }
                {
                  name = "cadvisor";
                  port = ports.cadvisor;
                }
                {
                  name = "victoriametrics";
                  port = ports.victoriametrics;
                }
              ]
            ++ [
              (probeJob "http" httpProbes)
              (probeJob "ssh" containerProbes)
            ];
        };
      };

      services.prometheus.exporters.node = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = ports.node;
        extraFlags = [ "--collector.textfile.directory=${textfileDir}" ];
      };

      services.prometheus.exporters.blackbox = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = ports.blackbox;
        configFile = (pkgs.formats.yaml { }).generate "blackbox.yml" {
          modules = {
            http = {
              prober = "http";
              timeout = "10s";
              http = {
                preferred_ip_protocol = "ip4";
                valid_status_codes = [
                  200
                  401
                ];
              };
            };
            ssh = {
              prober = "tcp";
              timeout = "10s";
              tcp = {
                preferred_ip_protocol = "ip4";
                query_response = [ { expect = "^SSH-2.0-"; } ];
              };
            };
          };
        };
      };

      services.cadvisor = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = ports.cadvisor;
        extraOptions = [
          "-docker_only=true"
          "-raw_cgroup_prefix_whitelist=/system.slice/,/machine.slice/"
          "-housekeeping_interval=30s"
          "-enable_metrics=cpu,memory,diskIO,oom_event"
          "-store_container_labels=false"
        ];
      };

      systemd.tmpfiles.rules = [ "d ${textfileDir} 0755 root root -" ];

      systemd.services.container-disk-metrics = {
        serviceConfig.Type = "oneshot";
        path = [
          pkgs.btrfs-progs
          pkgs.gawk
          pkgs.coreutils
        ];
        script = ''
          tmp=$(mktemp ${textfileDir}/.containers.XXXXXX)
          for dir in /var/lib/nixos-containers/*; do
            btrfs subvolume show "$dir" >/dev/null 2>&1 || continue
            btrfs qgroup show -r --raw -f "$dir" | awk -v name="$(basename "$dir")" '
              $1 ~ /^0\// {
                printf "nixos_container_disk_used_bytes{container=\"%s\"} %s\n", name, $2
                if ($4 != "none") printf "nixos_container_disk_limit_bytes{container=\"%s\"} %s\n", name, $4
              }'
          done > "$tmp"
          chmod 0644 "$tmp"
          mv "$tmp" ${textfileDir}/containers.prom
        '';
      };
      systemd.timers.container-disk-metrics = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "1m";
          OnUnitActiveSec = "1m";
        };
      };

      services.grafana = {
        enable = true;
        settings = {
          server = {
            http_addr = "127.0.0.1";
            http_port = ports.grafana;
            inherit domain;
            root_url = "http://${domain}/";
          };
          security = {
            admin_user = "admin";
            admin_password = "$__file{${grafanaDir}/admin-password}";
            secret_key = "$__file{${grafanaDir}/secret-key}";
          };
          users.allow_sign_up = false;
          analytics = {
            reporting_enabled = false;
            check_for_updates = false;
            check_for_plugin_updates = false;
            feedback_links_enabled = false;
          };
        };

        provision = {
          enable = true;
          datasources.settings = {
            apiVersion = 1;
            datasources = [
              {
                name = "VictoriaMetrics";
                inherit (ds) type uid;
                url = "http://${local ports.victoriametrics}";
                isDefault = true;
                jsonData.timeInterval = "30s";
              }
            ];
          };
          dashboards.settings = {
            apiVersion = 1;
            providers = [
              {
                name = "caritas";
                options.path = dashboards;
              }
            ];
          };
          alerting = {
            rules.settings = {
              apiVersion = 1;
              deleteRules = [
                { uid = "friend-disk"; }
                { uid = "friends-memory"; }
              ];
              groups = [
                {
                  orgId = 1;
                  name = "caritas";
                  folder = "caritas";
                  interval = "1m";
                  rules = [
                    (rule "container-disk" "Container disk almost full"
                      "nixos_container_disk_used_bytes / nixos_container_disk_limit_bytes"
                      0.9
                      "10m"
                      "{{ $labels.container }} uses more than 90% of its disk limit"
                    )
                    (rule "containers-memory" "Containers memory almost full"
                      ''container_memory_working_set_bytes{id="${containersSlice}"} / container_spec_memory_limit_bytes{id="${containersSlice}"}''
                      0.9
                      "10m"
                      "Containers use more than 90% of their shared memory limit"
                    )
                    (rule "host-disk" "Disk almost full"
                      ''1 - node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}''
                      0.85
                      "30m"
                      "The root filesystem is more than 85% full"
                    )
                    (rule "host-memory" "Memory almost full"
                      "1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes"
                      0.9
                      "10m"
                      "More than 90% of memory is in use"
                    )
                  ];
                }
              ];
            };
            contactPoints.settings = {
              apiVersion = 1;
              contactPoints = [
                {
                  orgId = 1;
                  name = "ntfy";
                  receivers = [
                    {
                      uid = "ntfy";
                      type = "webhook";
                      settings = {
                        url = "http://${local ports.ntfyBridge}";
                        httpMethod = "POST";
                      };
                    }
                  ];
                }
              ];
            };
            policies.settings = {
              apiVersion = 1;
              policies = [
                {
                  orgId = 1;
                  receiver = "ntfy";
                  group_by = [
                    "grafana_folder"
                    "alertname"
                  ];
                }
              ];
            };
          };
        };
      };

      systemd.services.grafana.preStart = lib.mkAfter ''
        for f in admin-password secret-key; do
          [ -s "${grafanaDir}/$f" ] || (umask 077; head -c 24 /dev/urandom | base64 | tr -d '\n' > "${grafanaDir}/$f")
        done
      '';

      services.grafana-to-ntfy = {
        enable = true;
        settings = {
          ntfyUrl = "http://${config.services.ntfy-sh.settings.listen-http}/${config.networking.hostName}";
          ntfyBAuthUser = "";
          ntfyBAuthPass = alertTokenFile;
          port = ports.ntfyBridge;
        };
      };
      systemd.services.grafana-to-ntfy.unitConfig.ConditionPathExists = alertTokenFile;

      services.nginx = {
        enable = true;
        virtualHosts.${domain} = {
          serverAliases = [ "grafana" ];
          listen = [
            {
              addr = tailnet.caritas;
              port = 80;
            }
          ];
          locations."/" = {
            proxyPass = "http://${local ports.grafana}";
            proxyWebsockets = true;
            recommendedProxySettings = true;
          };
        };
      };
    };
}
