# The guest image boots only under PVM, so a host using this module must also
# enable nixos-pvm's host module.
{
  config,
  pkgs,
  spindleImage,
  ...
}:
let
  cfg = config.services.tangled.spindle;
  # Workflows name this image in `image:`, so renaming it breaks them.
  imageName = "nixos";
in
{
  networking.firewall.allowedTCPPorts = [
    80
    443
  ];

  security.acme = {
    acceptTerms = true;
    defaults.email = "stjacobs@fastmail.fm";
  };

  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    virtualHosts.${cfg.server.hostname} = {
      enableACME = true;
      forceSSL = true;
      locations."/" = {
        proxyPass = "http://${cfg.server.listenAddr}";
        # Workflow logs and events stream over WebSockets.
        proxyWebsockets = true;
      };
    };
  };

  services.tangled.spindle = {
    enable = true;
    # This host has no S3 credentials. spindle writes to every configured
    # store, so the default S3 bucket must be cleared as well.
    mill.artifactStore = "disk";
    artifactStores.disk.dir = "/var/lib/spindle/artifacts";
    artifactStores.s3.bucket = "";
    server = {
      hostname = config.networking.fqdn;
      owner = "did:plc:eyfrtl2gxdohgbjf573dsj6m";
      listenAddr = "127.0.0.1:6555";
    };

    keyPath = "/var/lib/secrets/spindle-key.pem";
    contact.email = config.security.acme.defaults.email;

    pipelines = {
      # PVM guests are slower than hardware KVM, and the timeout also covers
      # waiting for a slot and booting the VM.
      workflowTimeout = "30m";

      microvm = {
        defaultImage = imageName;
        # The Linode has 8 GiB, leaving 2 GiB for the host. Nixery workflows
        # aren't counted here and compete with microVMs for those 2 GiB.
        limits.total = {
          memoryMiB = 6144;
          vcpus = 4;
        };
        # An OOM then kills the workflow, not spindle.
        cgroup.enable = true;
      };

      # Without an upstream cache, guests build every dependency from source.
      nixCache = {
        readUrls = [ "https://cache.nixos.org" ];
        trustedPublicKeys = [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" ];
      };
    };
  };

  # spindle needs a did:web key but never makes one, so create it on first boot.
  systemd.services.spindle-key = {
    description = "generate the spindle's did:web signing key once";
    wantedBy = [ "spindle.service" ];
    before = [ "spindle.service" ];
    serviceConfig.Type = "oneshot";
    script = ''
      umask 077
      key=${cfg.keyPath}
      mkdir -p "$(dirname "$key")"
      test -e "$key" || ${pkgs.openssl}/bin/openssl ecparam -name prime256v1 -genkey -noout -out "$key"
    '';
  };

  systemd.services.spindle = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };

  # spindle resolves `image: <name>` to <imageDir>/<name>/spec.json.
  systemd.tmpfiles.rules = [
    "d ${cfg.pipelines.microvm.imageDir} 0755 root root -"
    "L+ ${cfg.pipelines.microvm.imageDir}/${imageName} - - - - ${spindleImage}"
  ];
}
