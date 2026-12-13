{
  description = "NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    # TODO: drop the nixpkgs-unstable-prev-xan input and its `pinned.xan` entry.
    # xan's zstd-sys dependency fails to build on nixpkgs-unstable, which hit a
    # pkg-config probe regression (NixOS/nixpkgs#585001, #585245, #585145).
    # Both can go once `nix build github:NixOS/nixpkgs/nixos-unstable#xan`
    # succeeds again. The `pinned.xan` entry is in modules/overlays.nix.
    nixpkgs-unstable-prev-xan.url = "github:NixOS/nixpkgs/7fd4004d0511991fff3a0524856a9be09e28c5f0";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    tangled-core.url = "git+https://tangled.org/tangled.org/core";
    tg.url = "git+https://tangled.org/aly.codes/tg";
    # Its nixpkgs must not follow ours: the kernels are built from its own pin.
    nixos-pvm.url = "git+https://tangled.org/jacobs.land/nixos-pvm";
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      home-manager,
      tangled-core,
      nixos-pvm,
      ...
    }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;

      # Patches applied to nixpkgs for every host. Drop each once it lands in the
      # pinned nixpkgs.
      nixpkgsPatches = [
        # nixos/linode-config: refer to root and swap disks by label
        # https://github.com/NixOS/nixpkgs/pull/416192
        (pkgs.fetchpatch {
          url = "https://github.com/NixOS/nixpkgs/commit/26c89061defdf737f567f30e6f5799f25c6fbca4.patch";
          hash = "sha256-poesO6LBzRvRTY/tHjrXrtdVXfjdzUvr8eFqm/kc5/4=";
        })
        # [Backport release-26.11] python3.pkgs.openexr: fix build
        # https://github.com/NixOS/nixpkgs/pull/601538
        (pkgs.fetchpatch {
          url = "https://github.com/NixOS/nixpkgs/compare/6f8e119093c45682fb3610f6ff29362df67c5f75...29fa53578b3e21715385b1face7a3bc7a9dc7bec.diff";
          hash = "sha256-bBFyq0WZDLxV5Sx53bkal12qvMxDI5s/bL1+EGH4oWw=";
        })
      ];

      # Like `input.lib.nixosSystem`, but evaluated from a patched copy of the
      # given nixpkgs input.
      patchedNixosSystem =
        input: args:
        let
          src = pkgs.applyPatches {
            name = "nixpkgs-patched";
            src = input;
            patches = nixpkgsPatches;
          };
        in
        import "${src}/nixos/lib/eval-config.nix" (
          args
          // {
            # The input's lib carries its version and revision information.
            inherit (input) lib;
            system = null;
            modules = args.modules ++ [ { nixpkgs.flake.source = src.outPath; } ];
          }
        );

      # Stock kernels can't boot under PVM, so the guest gets nixos-pvm's kernel.
      # Building with tangled-core's nixpkgs keeps the rest as in its stock image.
      spindleGuest = tangled-core.inputs.nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          tangled-core.nixosModules.spindle-nixos
          nixos-pvm.nixosModules.guest
          { pvm.guest.enable = true; }
        ];
      };
      spindleImage =
        tangled-core.inputs.nixpkgs.legacyPackages.x86_64-linux.callPackage
          "${tangled-core}/nix/pkgs/spindle-nixos-image.nix"
          { nixosSystem = spindleGuest; };
    in
    {
      # laptop
      nixosConfigurations.laptop = patchedNixosSystem nixpkgs {
        specialArgs = {
          inherit inputs;
        };
        modules = [
          ./modules/overlays.nix
          ./hosts/laptop/configuration.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.sharedModules = [ inputs.rex.homeManagerModules.default ];
          }
        ];
      };

      # linode
      nixosConfigurations.linode = patchedNixosSystem nixpkgs {
        modules = [ ./hosts/linode/configuration.nix ];
      };

      # knot bootstrap (initial deployment before the full knot config)
      nixosConfigurations.knot-bootstrap = patchedNixosSystem nixpkgs {
        modules = [ ./hosts/knot/bootstrap.nix ];
      };

      # knot (Tangled git hosting)
      nixosConfigurations.knot = patchedNixosSystem nixpkgs {
        modules = [
          ./hosts/knot/configuration.nix
          tangled-core.nixosModules.knot-rs
        ];
      };

      # spindle
      nixosConfigurations.spindle = patchedNixosSystem nixpkgs {
        specialArgs = {
          inherit spindleImage;
        };
        modules = [
          ./hosts/spindle/configuration.nix
          tangled-core.nixosModules.spindle
          nixos-pvm.nixosModules.host
        ];
      };

      # Linode base image, built from the generic linode host.
      packages.x86_64-linux.linode-image-gz =
        self.nixosConfigurations.linode.config.system.build.images.linode;

      packages.x86_64-linux.spindle-image = spindleImage;

      devShells.x86_64-linux.default = nixpkgs.legacyPackages.x86_64-linux.mkShell {
        packages = with nixpkgs.legacyPackages.x86_64-linux; [
          curl
          dnsutils
          github-cli
          jq
          linode-cli
          nixos-rebuild
          openssl
          openssh
        ];
      };
    };
}
