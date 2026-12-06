{ pkgs, self }:

let
  inherit (pkgs) lib;

  indexHTML = pkgs.writeText "index.html" ''
    <html>
    <h1>Hello
  '';
in
pkgs.testers.nixosTest {
  name = "tilde-server";

  nodes.acme = { modulesPath, ... }: {
    imports = [
      (modulesPath + "/../tests/common/acme/server")
    ];
  };

  nodes.server = { lib, modulesPath, ... }: {
    imports = [
      (modulesPath + "/../tests/common/acme/client")
      self.nixosModules.test
    ];

    # So we can see if it's working:
    services.reaction.loglevel = "DEBUG";
    services.httpd.logLevel = "info";

    tilde.www = {
      defaultHost = "server.test";
      sites = lib.singleton { name = "server.test"; };
    };
  };

  nodes.client = { modulesPath, ... }: {
    imports = [
      (modulesPath + "/../tests/common/acme/client")
      self.nixosModules.test
    ];

    environment.systemPackages = [
      pkgs.libressl.nc
    ];
  };

  testScript =
    let
      indexFile = "/var/lib/websites/server.test/current/index.html";
    in
    ''
      import datetime as dt

      start_all()
      acme.wait_for_open_port(443)
      server.wait_for_open_port(443)

      server.wait_for_unit("multi-user.target")
      server.wait_for_unit("reaction.service")
      server.copy_from_host("${indexHTML}", "${indexFile}")
      server.wait_for_file("${indexFile}")
      server.succeed("chown wwwrun:wwwrun ${indexFile}")

      client.wait_for_unit("multi-user.target")
      client.wait_until_tty_matches("1", "login: ")

      def curl(url):
        return f"""
          curl \
            --ipv4 \
            --insecure \
            --silent \
            --show-error \
            --fail \
            --connect-timeout 1.5 \
            --max-time 1.5 \
            --output /dev/null \
            {url}
        """

      # We should be able to request the index.html file many times:
      for n in range(10):
        client.succeed(curl("https://server.test/index.html"))

      # Verify the log file exists:
      server.wait_for_file("/var/log/httpd/access.log")

      # Asking for a PHP file should get the client banned:
      client.fail(curl("https://server.test/src/.env"))

      # We should be banned now:
      print(server.succeed("reaction show | grep bots"))
      client.fail("nc -4 -w3 -z server.test 443")

      # Reset the ban:
      print(server.succeed("reaction flush"))
      client.wait_until_succeeds("nc -4 -w3 -z server.test 443")
    '';
}
