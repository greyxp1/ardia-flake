{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs = inputs: let
    architectures = {x86_64-linux = "x64"; aarch64-linux = "arm64";};
  in
    inputs.flake-parts.lib.mkFlake {inherit inputs;} {
      systems = builtins.attrNames architectures;
      flake.homeModules.ardia = import ./modules/home-manager.nix {inherit (inputs) self;};
      flake.nixosModules.ardia = import ./modules/nixos.nix {inherit (inputs) self;};
      perSystem = {system, pkgs, lib, ...}: let
        arch = architectures.${system};
        ardia = {version, hashes}:
          pkgs.callPackage ./modules/package.nix {
            inherit version arch;
            src = pkgs.fetchurl {
              url = "https://github.com/ardia-browser/ardia/releases/download/v${version}/Ardia-${version}-linux-${arch}.tar.xz";
              hash = hashes.${arch};
            };
          };
        channels = lib.genAttrs ["stable" "nightly"] (channel: import ./sources/${channel}.nix);
        packages = lib.mapAttrs (_: ardia) (lib.filterAttrs (_: source: source.hashes ? ${arch}) channels);
        # Stable has no arm64 Linux build yet.
        default = packages.stable or packages.nightly;
        app = {type = "app"; program = "${default}/bin/ardia";};
      in {
        packages = packages // {inherit default;};
        apps = {ardia = app; default = app;};
        devShells.default = pkgs.mkShell {packages = [default];};
      };
    };
}
