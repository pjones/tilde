{ inputs, moduleWithSystem, ... }:
{
  flake.nixosModules.reaction = moduleWithSystem (
    { pkgs, ... }:
    { config, lib, ... }:
    let
      # Base banning function:
      banWith =
        {
          time,
          pattern ? "ip",
        }:
        {
          ban = {
            type = "ipset";
            options.action = "add";
            options.set = "reaction";
            options.pattern = pattern;
          };

          unban = {
            type = "ipset";
            after = time;
            options.action = "del";
            options.set = "reaction";
            options.pattern = pattern;
          };
        };

      # Banning with addition CIDR ban action.
      banFor =
        time:
        banWith { time = time; }
        // {
          recidive = {
            type = "virtual";
            options.send = "<ip>";
            options.to = "block24";
          };
        };
    in
    {
      config = lib.mkMerge [
        {
          services.reaction = {
            enable = true;
            stopForFirewall = false;
            runAsRoot = false;

            settings = {
              plugins = {
                ipset.enable = true;
                virtual.enable = true;
              };

              patterns.ip = {
                type = "ip";
                ignorecidr = [
                  "10.11.12.0/24" # FIXME: How would I export this?
                  "127.0.0.0/8"
                  "::1/128"
                ];
              };

              # /24 CIDR block:
              patterns.ip24 = {
                type = "ipv4";
                ipv4mask = 24;
              };

              # Ban entire /24 blocks of repeat offenders:
              streams.block24 = {
                type = "virtual";

                filters.group = {
                  regex = [ "^<ip24>$" ];
                  retry = 20;
                  retryperiod = "1h";
                  actions = banWith {
                    time = "1d";
                    pattern = "ip24";
                  };
                };
              };
            };
          };

          # Allow reaction to read certain log files:
          users.users.reaction.extraGroups = [
            config.services.httpd.group
            "systemd-journal"
          ];

          # Needed to use `ipset`:
          systemd.services.reaction.serviceConfig =
            let
              caps = [
                "CAP_DAC_READ_SEARCH"
                "CAP_NET_ADMIN"
                "CAP_NET_RAW"
              ];
            in
            {
              CapabilityBoundingSet = caps;
              AmbientCapabilities = caps;
            };
        }

        (lib.mkIf config.services.openssh.enable {
          services.reaction.settings.streams.sshd = {
            cmd = [
              "${pkgs.systemd}/bin/journalctl"
              "-fn0"
              "-u"
              "sshd.service"
            ];

            filters.failed-login = {
              regex = [
                "authentication failure;.*rhost=<ip>"
                "Failed password for .* from <ip>"
                "Connection from <ip> port [0-9]*: invalid format"
                "Invalid user .* from <ip>"
                "Connection (reset|closed) by (authenticating|invalid) user .* <ip> port"
                "Connection (reset|closed) by <ip> port"
                "Disconnected from .* <ip> .*preauth"
                "Disconnecting .* <ip> .*preauth"
                "Timeout before authentication for <ip>"
                "Received disconnect from <ip> .*preauth"
                "Unable to negotiate with <ip> .*preauth"
              ];

              retry = 3;
              retryperiod = "6h";
              actions = banFor "48h";
            };
          };
        })

        (lib.mkIf config.services.httpd.enable {
          services.reaction.settings.streams.httpd =
            let
              bots = lib.concatStringsSep "|" (builtins.attrNames (lib.importJSON inputs.aibotlist));
            in
            {
              cmd = [
                "${pkgs.coreutils}/bin/tail"
                "-F"
                "-n0"
                "${config.services.httpd.logDir}/access.log"
              ];

              filters.bots = {
                regex = [
                  # Check the user-agent:
                  ''^<ip> .*"[^"]*(${bots})[^"]*"$''

                  # I don't use these technologies:
                  ''^<ip> .*"GET /(?:[^/" ]*/)*[\w_-]+\.php''

                  # I've seen this crap:
                  ''^<ip> .*"GET /(?:[^/" ]*/)*\.env(?:\.\w+)? ''
                ];

                actions = banFor "6h";
              };

              filters.authfail = {
                regex = [ ''^<ip> .*"(POST|GET) /[^"]+" (401|403) '' ];
                retry = 5;
                retryperiod = "30m";
                actions = banWith { time = "4h"; };
              };

              filters.scan = {
                regex = [ ''^<ip> .*"[^"]+" 404 '' ];
                retry = 10;
                retryperiod = "30m";
                actions = banFor "4h";
              };
            };
        })
      ];
    }
  );
}
