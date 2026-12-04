{ pkgs, self }:

let
  testPackage = pkgs.writeShellApplication {
    name = "fetchmail-test-script";
    text = builtins.readFile ./common.sh + builtins.readFile ./fetch.sh;
    runtimeInputs = with pkgs; [
      coreutils
      fetchmail
    ];
  };

  commandFilePublic = pkgs.writeTextFile {
    name = "fetchmailrc";
    text = ''
      poll localhost username example@example.test password password
    '';
  };

  commandFile = "/var/lib/lmtp/fetchmailrc";

  lda = pkgs.writeShellScript "fake-lda" ''
    cat > /var/lib/lmtp/last-msg.txt
  '';
in
pkgs.testers.nixosTest {
  name = "fetchmail-test";

  nodes = {
    acme = { modulesPath, ... }: {
      imports = [
        (modulesPath + "/../tests/common/acme/server")
      ];
    };

    machine =
      { ... }:
      {
        imports = [
          self.nixosModules.test
          self.nixosModules.fetchmail
          self.nixosModules.imapd
          (import ./common.nix)
        ];

        environment.systemPackages = [ testPackage ];

        tilde.programs.imapd.enable = true;

        tilde.programs.fetchmail = {
          enable = true;
          accounts.example = {
            inherit commandFile lda;
            localUserName = "not-used";
            moveTo = "Trash";
            extraFetchmailFlags = [ "--nosslcertck" ];
          };
        };

        systemd.services.fetchmail-example.preStart = ''
          install \
            --owner=lmtp --group=lmtp \
            --mode=0400 ${commandFilePublic} ${commandFile}
        '';
      };
  };

  testScript = ''
    with subtest("Start machines"):
        start_all()
        acme.wait_for_open_port(443)
        machine.wait_for_unit("multi-user.target")
        machine.wait_for_unit("dovecot.service")
        machine.wait_for_unit("fetchmail-example.service")

    with subtest("Run test script"):
        machine.wait_for_open_port(993)
        machine.wait_until_succeeds("pgrep -x fetchmail")
        machine.wait_until_succeeds("fetchmail-test-script")
  '';
}
