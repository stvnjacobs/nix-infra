{ pkgs, ... }:
{
  home-manager.users.steven = {
    accounts.calendar = {
      basePath = ".local/share/calendars";

      accounts.fastmail = {
        primary = true;
        primaryCollection = "Personal";
        local.fileExt = "ics";
        remote = {
          type = "caldav";
          url = "https://caldav.fastmail.com/";
          userName = "stjacobs@fastmail.fm";
          # The keyring entry is not created by this config. Store a Fastmail
          # app password with CalDAV access by running
          # secret-tool store --label='Fastmail CalDAV' service fastmail-caldav
          passwordCommand = [
            "${pkgs.libsecret}/bin/secret-tool"
            "lookup"
            "service"
            "fastmail-caldav"
          ];
        };

        pimsync = {
          enable = true;
          extraPairDirectives = [
            {
              name = "collections";
              params = [ "all" ];
            }
          ];
        };

        khal = {
          enable = true;
          type = "discover";
        };
      };
    };

    accounts.contact = {
      basePath = ".local/share/contacts";

      accounts.fastmail = {
        local.fileExt = "vcf";
        remote = {
          type = "carddav";
          url = "https://carddav.fastmail.com/";
          userName = "stjacobs@fastmail.fm";
          # The keyring entry is not created by this config. Store a Fastmail
          # app password with CardDAV access by running
          # secret-tool store --label='Fastmail CardDAV' service fastmail-carddav
          passwordCommand = [
            "${pkgs.libsecret}/bin/secret-tool"
            "lookup"
            "service"
            "fastmail-carddav"
          ];
        };

        pimsync = {
          enable = true;
          extraPairDirectives = [
            {
              name = "collections";
              params = [ "all" ];
            }
          ];
        };

        khal = {
          enable = true;
          collections = [ "Default" ];
        };

        khard = {
          enable = true;
          type = "discover";
        };
      };
    };

    programs.pimsync.enable = true;
    services.pimsync.enable = true;

    programs.khal = {
      enable = true;
      package = pkgs.patched.khal;
    };
    programs.khard.enable = true;

    home.packages = [ pkgs.libsecret ];

    programs.todoman = {
      enable = true;
      glob = "*/*";
      extraConfig = ''
        default_list = "Personal (To Dos)"
      '';
    };
  };
}
