{ pkgs, ... }:
{
  services.postgresql = {
    # Without this, system.stateVersion picks the version, and a major upgrade
    # needs a dump and restore. Change it on purpose, never by accident.
    package = pkgs.postgresql_18;

    # The builtin provider sorts text the same way on every glibc. With libc
    # collation, each glibc update leaves text indexes out of order until
    # they are rebuilt. PG_UNICODE_FAST sorts like C.UTF-8 but uses full
    # Unicode case mapping.
    # These only take effect when a new data directory is created.
    initdbArgs = [
      "--locale-provider=builtin"
      "--builtin-locale=PG_UNICODE_FAST"
      "--locale=C.UTF-8"
      "--encoding=UTF8"
    ];
  };
}
