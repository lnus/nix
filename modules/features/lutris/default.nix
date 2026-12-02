{ self, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    {
      packages.lutris = pkgs.lutris.override {
        extraPkgs = p: [
          self'.packages.game-jail
          p.gamescope
          p.gamemode
          p.mangohud
        ];
        extraLibraries = p: [
          p.gamemode
          p.mangohud
        ];
      };
    };

  flake.nixosModules.lutris =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        self.packages.${pkgs.stdenv.hostPlatform.system}.lutris
      ];
    };
}
