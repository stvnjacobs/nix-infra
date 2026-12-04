# Immich with the NAS photo share as a read-only external library.
#
# The external library's import path is stored in Immich's database, so keep
# the mount point the same on whichever host imports this module.
{ ... }:
let
  photos = "/srv/nas/photo";
in
{
  services.immich = {
    enable = true;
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
