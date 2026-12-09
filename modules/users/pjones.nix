{ self, moduleWithSystem, ... }:
{
  flake.nixosModules.pjones = moduleWithSystem (
    { pkgs, ... }:
    { config, lib, ... }:
    let
      cfg = config.tilde;

      sshPubKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEXyxuLeosIPaFgV8M3JJlhk1vF/KTfNMnVrCtqH/aq0 sid"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKwxYPy97lzfVcrkLQ5gm1L7AhrvfUbXYbqiiP4tqNn4 falken"
        "ecdsa-sha2-nistp521 AAAAE2VjZHNhLXNoYTItbmlzdHA1MjEAAAAIbmlzdHA1MjEAAACFBAEJrDqrMPZ35FBeYmjWKMXRZofetQMWc8DvqrI52UGlkI1G9c/LHpOwza+9gdLAfwH3ZxG+M4vQimcO36H/Le0WVADLTlxinWhR6ToibAT7swLDkqYaZFsm+W/IpSPin1/Hco6QWWvmhJXW79IwM2N4oIyQJSdzTB+wLJl0JxCpR03ZRQ== falken"
        "ecdsa-sha2-nistp521 AAAAE2VjZHNhLXNoYTItbmlzdHA1MjEAAAAIbmlzdHA1MjEAAACFBACdkRvBjIGsxtNNDvzLJoara8qliM7dheCgAKLaE7qk9c/IXxoS8mHyP8ofTxKGIR7THUdoLbtOo3j+nKmaGgaFiAAeu/62IRYPA6BX/liYkPaIlHhc7Tq8YuhwqAQB1uy1Jx/7ltwUX8s09KDCP8qyk6sXuCZmir9YN+6O9mTf//DJkA== sid"
      ];
    in
    {
      options.tilde = {
        putInWheel = lib.mkEnableOption "Allow access to the wheel group";

        username = lib.mkOption {
          type = lib.types.str;
          default = "pjones";
          description = "The username to use.";
        };

        email = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "The email address of the primary user.";
        };

        extraGroups = lib.mkOption {
          type = with lib.types; listOf str;
          default = [ ];
          description = "Extra groups for the user account";
        };
      };

      config = {
        tilde.extraGroups = [
          "cdrom"
          "dialout"
          "disk"
          "docker"
          "input"
          "libvirtd"
          "media"
          "networkmanager"
          "scanner"
          "users"
          "video"
          "webhooks"
          "webmaster"
        ];

        # This is needed to use ZSH as a login shell:
        programs.zsh.enable = true;

        # A group just for me:
        users.groups.${cfg.username} = { };

        # And my user account:
        users.users.${cfg.username} = {
          isNormalUser = true;
          description = "Peter J. Jones";
          group = cfg.username;
          createHome = true;
          home = "/home/${cfg.username}";
          shell = pkgs.zsh;
          openssh.authorizedKeys.keys = sshPubKeys;
          extraGroups = cfg.extraGroups ++ lib.optional cfg.putInWheel "wheel";
        };

        home-manager.users.pjones = {
          home = {
            stateVersion = lib.mkDefault self.lib.state.version;
            username = cfg.username;
            homeDirectory = config.users.users.${cfg.username}.home;
          };
        };
      };
    }
  );
}
