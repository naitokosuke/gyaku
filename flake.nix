{
  description = "Reverse mouse wheel scrolling on macOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      # nixpkgs dropped x86_64-darwin in 26.11.
      darwinSystems = [ "aarch64-darwin" ];
      allSystems = darwinSystems ++ [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forSystems = systems: f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forSystems darwinSystems (pkgs: rec {
        gyaku = pkgs.callPackage ./nix/package.nix { };
        default = gyaku;
      });

      homeManagerModules.default = import ./nix/home-manager.nix self;

      checks = forSystems allSystems (
        pkgs:
        {
          core-tests = pkgs.callPackage ./nix/core-tests.nix { };
          # On Linux the package is the command line alone, enough to check
          # the config the module writes.
          home-manager-module = pkgs.callPackage ./nix/tests/home-manager-module.nix {
            module = self.homeManagerModules.default;
            package = pkgs.callPackage ./nix/package.nix { };
          };
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          package = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        }
      );

      devShells = forSystems allSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.swift
            pkgs.swiftpm
          ];
        };
      });

      formatter = forSystems allSystems (pkgs: pkgs.nixfmt);
    };
}
