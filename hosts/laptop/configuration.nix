# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running 'nixos-help').

{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/users.nix
    ../../modules/security.nix
    ../../modules/immich.nix
    ../../modules/postgresql.nix
    ../../modules/sway.nix
    ../../modules/pim.nix
    (modulesPath + "/hardware/video/displaylink.nix")
  ];

  # Bootloader.
  boot = {
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;

    initrd.luks.devices."luks-5cd798f5-c333-4002-8c40-ca01c148bf9b".device =
      "/dev/disk/by-uuid/5cd798f5-c333-4002-8c40-ca01c148bf9b";

    plymouth.enable = true;
  };

  fileSystems."/".device = lib.mkForce "/dev/mapper/luks-f5970d6e-a581-43db-a095-c08ff3e998fb";

  boot.supportedFilesystems = [ "nfs" ];
  services.rpcbind.enable = true; # needed for NFS

  systemd.mounts = [
    {
      type = "nfs";
      mountConfig = {
        Options = "noatime";
      };
      what = "nas:/volume1/photo";
      where = "/mnt/nas/photo";
    }
  ];

  systemd.automounts = [
    {
      wantedBy = [ "multi-user.target" ];
      automountConfig = {
        TimeoutIdleSec = "600";
      };
      where = "/mnt/nas/photo";
    }
  ];

  networking.hostName = "laptop";

  environment.etc."nixos/README".text = ''
    This machine is managed by this flake:

        /home/steven/nixos#laptop

    Build, test, or activate it with:

        sudo nixos-rebuild build  --flake /home/steven/nixos#laptop
        sudo nixos-rebuild test   --flake /home/steven/nixos#laptop
        sudo nixos-rebuild switch --flake /home/steven/nixos#laptop
  '';

  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  # Disable NetworkManager's internal DNS resolution
  networking.networkmanager.dns = "systemd-resolved";

  # Configure DNS servers manually (this example uses Cloudflare and Google DNS)
  # IPv6 DNS servers can be used here as well.
  networking.nameservers = [
    "45.90.28.0#2e28e3.dns.nextdns.io"
    "2a07:a8c0::#2e28e3.dns.nextdns.io"
    "45.90.30.0#2e28e3.dns.nextdns.io"
    "2a07:a8c1::#2e28e3.dns.nextdns.io"
  ];

  services.resolved = {
    enable = true;
    settings.Resolve = {
      DNSSEC = "true";
      Domains = [ "~." ];
      FallbackDNS = [
        "45.90.28.0#2e28e3.dns.nextdns.io"
        "2a07:a8c0::#2e28e3.dns.nextdns.io"
        "45.90.30.0#2e28e3.dns.nextdns.io"
        "2a07:a8c1::#2e28e3.dns.nextdns.io"
      ];
      DNSOverTLS = "true";
    };
  };

  # Set your time zone.
  time.timeZone = "America/New_York";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  powerManagement.enable = true;

  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # Enable the X11 windowing system.
  services.xserver = {
    enable = true;
    xkb = {
      layout = "us";
      variant = "";
    };
  };

  services.desktopManager.gnome.enable = true;

  services.displayManager.gdm.enable = true;

  # Enable CUPS to print documents.
  services.printing = {
    enable = true;
    drivers = [
      pkgs.gutenprint
      pkgs.brlaser
      pkgs.brgenml1lpr
      pkgs.brgenml1cupswrapper
    ];
  };

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  hardware.keyboard.qmk.enable = true;

  hardware.graphics.extraPackages = [
    # Mesa has no VA-API driver for Intel GPUs.
    pkgs.intel-media-driver
    # oneVPL needs this to run QuickSync on Tiger Lake and newer.
    pkgs.vpl-gpu-rt
    pkgs.intel-compute-runtime
  ];

  # Immich runs its machine learning and video transcoding on the GPU.
  services.immich.accelerationDevices = [ "/dev/dri/renderD128" ];
  # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  # Enable the gnome-keyring secrets vault.
  # Will be exposed through DBus to programs willing to store secrets.
  services.gnome.gnome-keyring.enable = true;

  home-manager.users.steven = import ./home.nix;

  programs.firefox = {
    enable = true;
    # Firefox draws its own GTK dialog unless told to ask the portal.
    preferences."widget.use-xdg-desktop-portal.file-picker" = 1;
  };

  programs.obs-studio = {
    enable = true;
    enableVirtualCamera = true;
    plugins = with pkgs.obs-studio-plugins; [
      wlrobs
      obs-backgroundremoval
      obs-pipewire-audio-capture
      obs-gstreamer
      obs-vkcapture
    ];
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    #  vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    wget
    curl
    inetutils
    dnsutils
    knot-dns
    ldns
    ripgrep
    htop
    jq
    bc
    brightnessctl
    framework-tool
    fd
    file
    fzf
    (aspellWithDicts (
      dicts: with dicts; [
        en
      ]
    ))
    libreoffice-qt
    languagetool
    vim
    google-chrome
    gnomeExtensions.night-theme-switcher

    man-pages
    man-pages-posix

    # containers
    dive # look into docker image layers
    podman-tui # status of containers in the terminal
    #docker-compose # start group of containers for dev
    podman-compose # start group of containers for dev
    buildah
    skopeo

    # photo/video
    losslesscut-bin

    via
    dos2unix
    pkgs.unstable.qmk
    pkgs.unstable.qmk-udev-rules
  ];

  documentation.man = {
    #generateCaches = true;

    man-db.enable = false;
    mandoc.enable = true;
  };

  # libvirt
  programs.virt-manager.enable = true;
  # TODO: review which other groups steven should be a member of.
  users.groups.libvirtd.members = [ "steven" ];
  virtualisation.libvirtd.enable = true;
  virtualisation.spiceUSBRedirection.enable = true;

  virtualisation.containers.enable = true;
  virtualisation = {
    podman = {
      enable = true;

      # Create a `docker` alias for podman, to use it as a drop-in replacement
      dockerCompat = true;

      # Required for containers under podman-compose to be able to talk to each other.
      defaultNetwork.settings.dns_enabled = true;
    };
  };

  programs._1password.enable = true;
  programs._1password-gui = {
    enable = true;
    # Certain features, including CLI integration and system authentication support,
    # require enabling PolKit integration on some desktop environments (e.g. Plasma).
    polkitPolicyOwners = [ "steven" ];
  };

  programs.mtr.enable = true;

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  services.fwupd.enable = true;
  # TODO: drop HandleLidSwitchExternalPower once docked boots stop suspending at startup
  #
  # Docked boots have read the lid as closed when logind starts, and logind
  # suspends before the external display shows up to count as docked.
  # Closing the lid on a charger no longer suspends while this is set.
  services.logind.settings.Login.HandleLidSwitchExternalPower = "ignore";
  services.fprintd.enable = true;
  # The polkit dialog shows no fingerprint prompt, so a password typed into it
  # is checked only after the fingerprint reader gives up.
  security.pam.services.polkit-1.rules.auth.fprintd.args = [ "timeout=10" ];
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
  };
  # Upstream's unit waits forever, which would hang a switch or boot that
  # waits on tailscale-online.target while tailscale is offline or logged out.
  systemd.services.tailscale-wait-online.serviceConfig.TimeoutStartSec = "1min";

  systemd.services.tailscale-serve-immich = {
    description = "Serve Immich over HTTPS on the tailnet";
    # tailscaled rejects serve settings until it has connected.
    after = [
      "tailscale-online.target"
      "immich-server.service"
    ];
    # Not Requires, so that this unit still runs when the wait times out. Its
    # restarts then start the wait again, which retries until tailscale is up.
    wants = [ "tailscale-online.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = 5;
      ExecStart = "${lib.getExe config.services.tailscale.package} serve --bg --https=443 http://localhost:${toString config.services.immich.port}";
      ExecStop = "${lib.getExe config.services.tailscale.package} serve --https=443 off";
    };
  };

  # TODO: remove ec-console-log when docked boots with a dead keyboard are fixed
  #
  # Holding the power button does not reset the EC, and the kernel first reads
  # its console after the disk is unlocked. A boot that fails before then
  # leaves its EC log for the next boot to pick up.
  systemd.services.ec-console-log = {
    description = "Copy the embedded controller's console into the journal";
    after = [ "sys-kernel-debug.mount" ];
    wantedBy = [ "multi-user.target" ];
    # The console file appears only after the cros_ec driver has loaded.
    startLimitIntervalSec = 0;
    serviceConfig = {
      ExecStart = lib.getExe (
        pkgs.writeShellApplication {
          name = "ec-console-log";
          runtimeInputs = [ pkgs.gnugrep ];
          # The EC logs every host command it gets. The kernel reads the
          # console (0x97, 0x98) every 10 seconds and asks for the PD log
          # (0x115) every minute, which this EC rejects. Together they would
          # bury everything else.
          text = ''
            grep --line-buffered -vE '^\+*\[[0-9.]+ HC 0x(9[78]|115)( err 1)?\]$' \
              /sys/kernel/debug/cros_ec/console_log
          '';
        }
      );
      Restart = "always";
      RestartSec = 5;
      SyslogIdentifier = "ec-console";
    };
  };

  # TODO: remove lid-state-log when docked boots that suspend at startup are fixed
  #
  # It records what the lid and displays read just before logind decides
  # whether to suspend. It must not hold logind up for long, so it gives up
  # waiting for the lid after a few seconds.
  systemd.services.lid-state-log = {
    description = "Log the lid, AC and display state before logind starts";
    before = [ "systemd-logind.service" ];
    wantedBy = [ "systemd-logind.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe (
        pkgs.writeShellApplication {
          name = "lid-state-log";
          text = ''
            lid=/proc/acpi/button/lid/LID0/state
            for _ in $(seq 50); do
              [ -e "$lid" ] && break
              sleep 0.1
            done
            if [ -e "$lid" ]; then
              echo "lid: $(tr -s ' ' < "$lid")"
            else
              echo "lid: $lid not present"
            fi
            for f in /sys/class/power_supply/*/online; do
              echo "$f: $(cat "$f")"
            done
            for f in /sys/class/drm/card*-*/status; do
              echo "$f: $(cat "$f")"
            done
          '';
        }
      );
      SyslogIdentifier = "lid-state";
    };
  };

  services.udev = {
    extraRules = ''
      # HW.1, Nano
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="2581", ATTRS{idProduct}=="1b7c|2b7c|3b7c|4b7c", TAG+="uaccess", TAG+="udev-acl"

      # Blue, NanoS, Aramis, HW.2, Nano X, NanoSP, Stax, Ledger Test,
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="2c97", TAG+="uaccess", TAG+="udev-acl"

      # Same, but with hidraw-based library (instead of libusb)
      KERNEL=="hidraw*", ATTRS{idVendor}=="2c97", MODE="0666"

      # Lets steven's fingerprint notifier light the power button, which is
      # also the fingerprint reader.
      ACTION=="add", SUBSYSTEM=="leds", KERNEL=="chromeos:multicolor:power", RUN+="${pkgs.coreutils}/bin/chown steven /sys%p/trigger /sys%p/brightness /sys%p/multi_intensity"
    '';
    packages = with pkgs; [ via ];
  };

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "24.11"; # Did you read the comment?
}
