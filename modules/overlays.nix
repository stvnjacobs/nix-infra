{ inputs, ... }:
{
  nixpkgs.overlays = [
    (
      final: _:
      let
        importNixpkgs =
          input:
          import input {
            inherit (final.stdenv.hostPlatform) system;
            inherit (final) config;
          };
      in
      {
        flakes = {
          inherit (inputs.tg.packages.${final.stdenv.hostPlatform.system}) tg tgmcp;
        };

        # Drop each patch once it lands in the pinned nixpkgs-unstable.
        #
        # Fetch a PR as a comparison between fixed commits, so that pushes to it
        # don't change the hash. This works for any number of commits.
        #
        #   https://github.com/NixOS/nixpkgs/compare/<merge-base>...<pr-head>.diff
        #
        # This prints the merge-base.
        #
        #   gh api repos/NixOS/nixpkgs/compare/master...<pr-head> --jq .merge_base_commit.sha
        unstable = importNixpkgs (
          final.applyPatches {
            name = "nixpkgs-unstable-patched";
            src = inputs.nixpkgs-unstable;
            patches = [
              # ladybird: 0-unstable-2026-11-01 -> 2026.49.1
              # https://github.com/NixOS/nixpkgs/pull/584562
              (final.fetchpatch {
                url = "https://github.com/NixOS/nixpkgs/compare/a8df7a3f9143b76b4fa981937a2beedea0ef7ff9...39ddfa277088aecbb4c04c80e0fcfd469e998fcb.diff";
                hash = "sha256-Aez++n6Hkb7nO+HZi9GKCuIJUqcuxo5F3vRNv2FGxSg=";
              })
            ];
          }
        );

        # Packages held at an older rev because their current channel build is
        # broken. Each entry has a TODO and upstream issue in flake.nix.
        pinned = {
          inherit (importNixpkgs inputs.nixpkgs-unstable-prev-xan) xan;
        };

        patched = {
          khal = final.khal.override (prev: {
            python3Packages = prev.python3Packages.overrideScope (
              _: pyPrev: {
                # TODO: drop icalendar-vcard3-short-fields.patch from khal.
                # It can go once icalendar parses vCard 3.0 N and ADR values with
                # omitted trailing fields.
                icalendar = pyPrev.icalendar.overridePythonAttrs (old: {
                  patches = (old.patches or [ ]) ++ [ ../patches/icalendar-vcard3-short-fields.patch ];
                });
              }
            );
          });

          ladybird =
            (final.unstable.ladybird.override (prev: {
              # TODO: drop ffmpeg-vulkan-av1-film-grain.patch from ladybird.
              # It can go once FFmpeg asks for AV1 film grain only when the
              # stream has grain.
              ffmpeg = prev.ffmpeg.overrideAttrs (old: {
                patches = (old.patches or [ ]) ++ [ ../patches/ffmpeg-vulkan-av1-film-grain.patch ];
              });
            })).overrideAttrs
              (old: {
                # TODO: drop ladybird-sandbox-vaapi.patch from ladybird.
                # It can go once nixpkgs' ladybird sandbox allows VA-API drivers
                # from the Nix store.
                patches = (old.patches or [ ]) ++ [ ../patches/ladybird-sandbox-vaapi.patch ];
                # TODO: drop ladybird's ANV_DEBUG=video-decode wrapper default.
                # Mesa offers video decoding on Intel GPUs only to programs that set
                # ANV_DEBUG to include video-decode. This can go once Mesa offers
                # ANV video decoding by default.
                qtWrapperArgs = (old.qtWrapperArgs or [ ]) ++ [
                  "--set-default"
                  "ANV_DEBUG"
                  "video-decode"
                ];
              });
        };
      }
    )
  ];
}
