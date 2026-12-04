{ modulesPath, ... }:
{
  imports = [
    "${modulesPath}/virtualisation/linode-config.nix"
    ../../modules/server.nix
    ../../modules/spindle.nix
  ];

  pvm.host.enable = true;

  nixpkgs.hostPlatform = "x86_64-linux";

  networking.hostName = "spindle";
  networking.domain = "jacobs.land";

  system.stateVersion = "26.05";
}
