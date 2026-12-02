{ ... }:
{
  flake.nixosModules.obs-studio =
    { pkgs, ... }:
    {
      programs.obs-studio = {
        enable = true;
        enableVirtualCamera = true;

        package = pkgs.obs-studio.override {
          cudaSupport = true;
        };
      };
    };
}
