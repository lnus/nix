{
  self,
  inputs,
  ...
}:
{
  flake.nixosConfigurations.cirno = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      self.nixosModules.cirnoConfiguration
    ];
  };
}
