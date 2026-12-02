{ ... }:
{
  flake.nixosModules.firefox =
    {
      options,
      lib,
      pkgs,
      ...
    }:
    {
      config = lib.mkMerge [
        {
          environment.systemPackages = [ pkgs.firefox ];
          environment.variables.BROWSER = "firefox";
        }

        (lib.optionalAttrs (options.programs.niri ? wrapper) {
          programs.niri.wrapper.binds."Mod+B" = _: {
            props.hotkey-overlay-title = "Firefox";
            content.spawn = [ (lib.getExe pkgs.firefox) ];
          };
        })
      ];
    };
}
