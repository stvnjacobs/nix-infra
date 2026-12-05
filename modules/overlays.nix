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

        unstable = importNixpkgs inputs.nixpkgs-unstable;

        # Packages held at an older rev because their current channel build is
        # broken. Each entry has a TODO and upstream issue in flake.nix.
        pinned = {
          inherit (importNixpkgs inputs.nixpkgs-unstable-prev-xan) xan;
        };

        patched = {
          ladybird =
            (final.unstable.ladybird.override (prev: {
              # TODO: drop this once FFmpeg asks for AV1 film grain only when
              # the stream has grain.
              ffmpeg = prev.ffmpeg.overrideAttrs (old: {
                patches = (old.patches or [ ]) ++ [ ../patches/ffmpeg-vulkan-av1-film-grain.patch ];
              });
            })).overrideAttrs
              (old: {
                patches = (old.patches or [ ]) ++ [
                  # TODO: drop this once the unstable ladybird's sandbox lets GPU
                  # drivers read the Nix store.
                  ../patches/ladybird-sandbox.patch
                  # TODO: drop this once the unstable ladybird passes ANV_ and RADV_
                  # variables to its GPU helpers.
                  ../patches/ladybird-gpu-helper-env.patch
                  # TODO: drop this once the unstable ladybird's sandbox allows
                  # fadvise64.
                  ../patches/ladybird-sandbox-fadvise.patch
                ];
                # TODO: drop this once Mesa offers ANV video decoding by default.
                # Mesa offers video decoding on Intel GPUs only to programs that set
                # ANV_DEBUG to include video-decode.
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
