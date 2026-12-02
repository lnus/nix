{ self, inputs, ... }:
{
  perSystem =
    { system, self', ... }:
    let
      pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
    in
    {
      packages.lutris = pkgs.lutris.override {
        extraPkgs = _: [
          self'.packages.game-jail
        ];
      };
    };

  flake.nixosModules.lutris =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        self.packages.${pkgs.stdenv.hostPlatform.system}.lutris
      ];
      hardware.graphics.enable32Bit = true;

      # Expose nixpkgs GE-Proton where Lutris and umu-launcher look for it
      # (programs.steam.extraCompatPackages only sets STEAM_EXTRA_COMPAT_TOOLS_PATHS for Steam)
      systemd.user.tmpfiles.rules = [
        "d %h/.local/share/Steam/compatibilitytools.d - - - -"
        "L+ %h/.local/share/Steam/compatibilitytools.d/GE-Proton - - - - ${pkgs.proton-ge-bin.steamcompattool}"
      ];
    };
}
