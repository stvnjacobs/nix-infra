{ config, ... }:
let
  email = "stjacobs@fastmail.fm";
in
{
  # knot-rs owns port 22; sshd moves to 2222.
  services.openssh.ports = [ 2222 ];

  # The knot serves HTTPS itself with no reverse proxy, so it sees each
  # client's own address and needs no trusted_proxy_header.
  services.tangled.knot-rs = {
    enable = true;
    user = "git";
    environmentFile = "/etc/knot/master.env";
    settings = {
      server = {
        hostname = config.networking.fqdn;
        admins = [ "did:plc:eyfrtl2gxdohgbjf573dsj6m" ];
        listen_addr = "[::]:443";
        ssh_listen_addr = "[::]:22";
        ssh_host_key_file = "/var/lib/knot/ssh_host_key";
      };
      # The ACME challenge is answered on 443, so nothing else may listen there.
      tls = {
        acme_enabled = true;
        acme_contact = email;
      };
      repo.scan_path = "/var/lib/knot/repos";
      git.object_format = "sha1";
      secrets.sealed_key_file = "/var/lib/knot/sealed-keys";
      atproto.plc_directory = "https://plc.directory";
      contact.email = email;
      lfs.store_path = "/var/lib/knot/lfs";
    };
  };
}
