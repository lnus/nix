{ ... }: {
  flake.nixosModules.driversAmd = { ... }: {
    hardware.graphics.enable = true;

    # early KMS, so plymouth gets the display from the start
    boot.initrd.kernelModules = [ "amdgpu" ];
  };
}
