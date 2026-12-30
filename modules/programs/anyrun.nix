{
  self,
  inputs,
  moduleWithSystem,
  ...
}:
{
  flake.homeModules.anyrun = moduleWithSystem (
    { system, ... }:
    { ... }:
    {
      imports = [
        ({ modulesPath, ... }: {
          disabledModules = [ "${modulesPath}/programs/anyrun.nix" ];
        })

        inputs.anyrun.homeManagerModules.default
      ];

      config = {
        programs.anyrun = {
          enable = true;
          daemon.enable = true;
          package = self.packages.${system}.anyrun;

          config = {
            provider = self.packages.${system}.anyrun.passthru.anyrun-provider;

            x.fraction = 0.5;
            y.fraction = 0.3;
            width.fraction = 0.3;
            hidePluginInfo = true;

            keybinds = [
              {
                action = "up";
                ctrl = true;
                key = "p";
              }
              {
                action = "down";
                ctrl = true;
                key = "n";
              }
              {
                action = "close";
                ctrl = true;
                key = "g";
              }
              {
                action = "select";
                key = "Return";
              }
              {
                action = "select_alt";
                key = "Return";
                ctrl = true;
              }
            ];

            # Order here controls search results order:
            plugins = [
              "niri-workspace"
              "niri-focus"
              "applications"
              "actions"
              "shell"
            ];
          };
        };

        xdg.configFile."anyrun/style.css".text = builtins.readFile ../../support/anyrun/style.css;
      };
    }
  );
}
