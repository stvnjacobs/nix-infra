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
              # FFmpeg asks for film grain on every AV1 stream, and Mesa refuses
              # film grain on Intel GPUs older than Xe2.
              ffmpeg = prev.ffmpeg.overrideAttrs (old: {
                patches = (old.patches or [ ]) ++ [ ../patches/ffmpeg-vulkan-av1-film-grain.patch ];
              });
            })).overrideAttrs
              (old: {
                patches = (old.patches or [ ]) ++ [
                  # TODO: drop this once the unstable ladybird includes LibSandbox's
                  # "Allow the Nix store to GPU drivers" commit.
                  # Ladybird's sandbox hides the GPU drivers in /nix/store, so it
                  # draws on the CPU.
                  ../patches/ladybird-sandbox.patch
                  # TODO: drop this once the unstable ladybird includes LibWebView's
                  # "Pass ANV_ and RADV_ variables to GPU helpers" commit.
                  # Ladybird's GPU helpers never see ANV_DEBUG without it.
                  ../patches/ladybird-gpu-helper-env.patch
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
