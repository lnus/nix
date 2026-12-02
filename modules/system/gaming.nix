{ ... }:
{
  flake.nixosModules.gaming-base =
    { pkgs, ... }:
    {
      hardware.graphics.enable32Bit = true;

      programs.gamescope.enable = true;
      programs.gamemode.enable = true;

      # Expose nixpkgs GE-Proton where Lutris and umu-launcher look for it
      # (programs.steam.extraCompatPackages only sets STEAM_EXTRA_COMPAT_TOOLS_PATHS for Steam)
      systemd.user.tmpfiles.rules = [
        "d %h/.local/share/Steam/compatibilitytools.d - - - -"
        "L+ %h/.local/share/Steam/compatibilitytools.d/GE-Proton - - - - ${pkgs.proton-ge-bin.steamcompattool}"
      ];
    };
}
