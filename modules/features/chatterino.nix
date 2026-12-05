{ ... }:
{
  flake.nixosModules.chatterino =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.chatterino2 ];
    };
}
