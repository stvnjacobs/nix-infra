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

  # A new spindle migrates its database on start, and the migrations are
  # one-way. Snapshot it first, but only when the package changed, so plain
  # restarts and reboots don't pile up copies.
  systemd.services.spindle-db-snapshot = {
    description = "snapshot the spindle database before a new spindle migrates it";
    # If the snapshot fails, the new spindle must not start and migrate.
    requiredBy = [ "spindle.service" ];
    before = [ "spindle.service" ];
    serviceConfig.Type = "oneshot";
    path = [
      pkgs.sqlite
      pkgs.coreutils
      pkgs.findutils
    ];
    script = ''
      umask 077
      db=${cfg.server.dbPath}
      dir=/var/lib/spindle-snapshots
      stamp="$dir/package"
      mkdir -p "$dir"
      test -e "$db" || exit 0
      test "$(cat "$stamp" 2>/dev/null)" = ${cfg.package} && exit 0
      sqlite3 "$db" ".backup '$dir/spindle-$(date +%Y%m%dT%H%M%S).db'"
      echo ${cfg.package} > "$stamp"
      ls -1t "$dir"/spindle-*.db | tail -n +6 | xargs -r rm --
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
