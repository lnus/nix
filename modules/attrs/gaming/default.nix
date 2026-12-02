{ self, ... }:
{
  flake.nixosModules.gaming = {
    imports = with self.nixosModules; [
      gaming-base
      steam
      lutris
      game-jail
      mangohud
      gpu-log
      bolt
    ];
  };
}
