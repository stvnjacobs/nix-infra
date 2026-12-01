# Immich with the NAS photo share as a read-only external library.
#
# The external library's import path is stored in Immich's database, so keep
# the mount point the same on whichever host imports this module.
{ inputs, pkgs, ... }:
let
  photos = "/srv/nas/photo";
in
{
  # Immich 2 in nixos-26.05 is end of life and has open CVEs. Its module also
  # differs from the one that ships with Immich 3, so both come from unstable.
  # TODO: drop these and the package override once nixpkgs is on 26.11.
  disabledModules = [ "services/web-apps/immich.nix" ];
  imports = [ "${inputs.nixpkgs-unstable}/nixos/modules/services/web-apps/immich.nix" ];

  services.immich = {
    enable = true;
    package = pkgs.unstable.immich;
    # Matches the day folders that Synology USB Copy creates on the NAS.
    settings.storageTemplate = {
      enabled = true;
      template = "{{y}}-{{MM}}-{{dd}}/{{filename}}";
    };
    # Decoding every RAW file for its thumbnails is slow, and the camera's
    # embedded preview looks the same at thumbnail size.
    settings.image.extractEmbedded = true;
  };

  fileSystems.${photos} = {
    device = "nas:/volume1/photo";
    fsType = "nfs";
    options = [
      "ro"
      "noatime"
      "x-systemd.automount"
      "x-systemd.idle-timeout=600"
      # The NAS is only reachable over Tailscale, which may be down at boot.
      "nofail"
      "_netdev"
    ];
  };
}
