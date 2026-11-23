# Nix binary cache: plan

The plan for caching builds across the tailnet. Public caches for open-source
projects are deferred, and the research for them is at the end.

## Goal

Build each thing once and let every machine fetch it. The laptop, the nuc and
the cloud hosts (`knot`, `linode`) should get our own builds from one private
cache over Tailscale. They should get nixpkgs from cache.nixos.org as they do
now.

## Where things stand (2026-11-22)

- Every host uses only `https://cache.nixos.org/`. Nothing in the flake sets
  `nix.settings.substituters`.
- Only the laptop configures `services.tailscale`. `modules/security.nix` trusts
  `tailscale0`, so any service listening there is reachable from the tailnet
  without opening a port.
- The cloud hosts are built on the laptop and pushed with `--target-host`.
- Our nixpkgs has NixOS modules for both `services.harmonia` and
  `services.ncps`.

## Design

Substituters are not load-balanced. For each store path Nix asks them in
priority order and takes the first hit, so the question is only what to cache
where.

| What | Where it is slow | What helps |
|---|---|---|
| Our own builds | Everywhere, because nobody else has them | One private cache on the tailnet |
| nixpkgs on the home network | Only at home, on the slower uplink | A pull-through proxy at home (optional) |
| nixpkgs on cloud hosts | Nowhere, because datacenters are close to the CDN | Nothing |

So there is one private cache, not one per network.

- **The nuc is the build host and the cache.** It runs Harmonia, reachable
  only over `tailscale0`. Builds for other hosts run there with `--build-host`,
  so their outputs end up in its store and Harmonia serves them.
- **The cache stays private.** Harmonia serves the whole `/nix/store` of its
  host, so it must never be reachable from the internet.
- **Clients fall back quickly.** The laptop away from home, or a cloud host
  with Tailscale down, must not hang on the cache.

## Steps

1. Generate a signing key on the nuc with
   `nix key generate-secret --key-name nuc-1` and store it the way the other
   host secrets are stored.
2. Enable `services.harmonia.cache` on the nuc with `signKeyPaths`. Set
   `settings.priority = 50` so clients ask cache.nixos.org (priority 40) first,
   and the nuc only for what upstream lacks. Check that the port is not open
   on any interface except `tailscale0`.
3. Add a shared client module for every host:
   - `nix.settings.substituters` adds the nuc by its MagicDNS name.
   - `nix.settings.trusted-public-keys` adds the `nuc-1` public key.
   - `connect-timeout = 5` and `fallback = true`.
4. Put the cloud hosts on the tailnet. They need `services.tailscale` before
   they can reach the cache. This is a separate change and may need its own
   plan for auth keys.
5. Move deploys to build on the nuc, for example
   `nixos-rebuild switch --flake .#knot --build-host nuc --target-host …`.
6. Optional: run `services.ncps` on the nuc as a pull-through proxy for
   cache.nixos.org, and point only the home machines at it.

## Open questions

- How should the nuc's store be garbage-collected so recent builds of every
  host stay cached? Keeping a GC root per host's latest system may be enough.
- Should the laptop push its own builds to the nuc with a `post-build-hook`,
  or should all builds happen on the nuc?
- Do the cloud hosts benefit enough to justify joining the tailnet, given they
  are already deployed from a machine that has the builds?

## Deferred: public caches for open-source projects

The idea is a branded cache per project domain, such as `nix.jacobs.land`.
Research from 2026-11-22:

- **The brand is the signing key.** The key name (for example
  `nix.jacobs.land-1`) is what users trust. The hostname is only where they
  fetch from. One key per brand lets one be revoked without the others.
- **Don't serve a public cache with Harmonia from a home machine.** It would
  expose that machine's whole store and use the home uplink.
- **The best fit is niks3 with Cloudflare R2.** niks3 (github.com/Mic92/niks3,
  v1.19.0) is an S3-backed cache with reference-tracking GC and pins. Its
  server and Postgres handle only uploads and GC. Clients read straight from
  the bucket, so the server can live anywhere CI can reach. numtide, clan and
  TUM run it in public.
- **Two defaults need changing.** niks3 advertises priority 30, which beats
  cache.nixos.org, so every nixpkgs lookup would hit the bucket first. Set
  `--cache-priority 50`. Cloudflare does not cache `.narinfo` or `.nar.zst` on
  a custom domain by default, so add a Cache Everything rule.
- **R2 pricing (2026-10-30).** Storage is $0.015 per GB-month, Class A writes
  $4.50 per million and Class B reads $0.36 per million. Egress is free. The
  free tier is 10 GB, 1M writes and 10M reads a month. A 404 is probably
  billed as a read. Use custom domains, because `r2.dev` is rate-limited.
- **Cachix** gives open-source projects 5 GB free. Paid plans are now "contact
  for pricing".
- **Not yet verified:** plain `nix copy --to s3://` against R2 without niks3,
  whether one niks3 instance can serve several buckets, and the niks3 wiki's
  claim that Hetzner Object Storage is too slow.
- **Flakes should advertise the cache in both places.** Ship
  `nixConfig.extra-substituters` and also document the `nix.settings` snippet,
  because Nix ignores `nixConfig` unless the user is trusted and accepts it.
