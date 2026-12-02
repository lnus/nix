{ self, inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages.bolt = inputs.wrapper-modules.lib.wrapPackage {
        inherit pkgs;
        package = pkgs.bolt-launcher;
        env = {
          TZ = ":${self.timezone}";
          _JAVA_AWT_WM_NONREPARENTING = "1";
          _JAVA_OPTIONS = "-Xmx2g";
        };
        runShell = [
          ''export XRE_PROFILE_PATH="$HOME/.config/mozilla/firefox/$USER"''
        ];
      };
    };

  flake.nixosModules.bolt =
    {
      options,
      lib,
      pkgs,
      ...
    }:
    {
      config = lib.mkMerge [
        {
          environment.systemPackages = [
            self.packages.${pkgs.stdenv.hostPlatform.system}.bolt
          ];
        }

        (lib.optionalAttrs (options.programs.niri ? wrapper) {
          programs.niri.wrapper.settings.window-rules = [
            {
              matches = [ { app-id = "BoltLauncher"; } ];
              open-floating = true;
            }
            {
              # RuneLite pop-up windows
              matches = [ { app-id = "net-runelite-client-RuneLite"; } ];
              excludes = [ { title = "RuneLite"; } ];
              open-floating = true;
            }
            {
              # RuneLite opacity toggle
              matches = [ { app-id = "net-runelite-client-RuneLite"; } ];
              excludes = [ { title = "RuneLite .+"; } ];
              opacity = 0.4;
              draw-border-with-background = false;
            }
          ];
        })
      ];
    };
}
