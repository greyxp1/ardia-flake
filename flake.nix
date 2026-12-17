{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs = inputs: let
    architectures = {x86_64-linux = "x64"; aarch64-linux = "arm64";};
    inherit (builtins.fromJSON (builtins.readFile ./release.json)) version hashes;
  in
    inputs.flake-parts.lib.mkFlake {inherit inputs;} {
      systems = builtins.attrNames architectures;
      flake.homeModules.ardia = import ./modules/home-manager.nix {inherit (inputs) self;};
      flake.nixosModules.ardia = import ./modules/nixos.nix {inherit (inputs) self;};
      perSystem = {system, ...}: let
        pkgs = inputs.nixpkgs.legacyPackages.${system};
        arch = architectures.${system};
        ardia = pkgs.callPackage ./modules/package.nix {
          inherit version arch;
          src = pkgs.fetchurl {
            url = "https://github.com/ardia-browser/ardia/releases/download/v${version}/Ardia-${version}-linux-${arch}.tar.xz";
            hash = hashes.${arch};
          };
        };
        app = {type = "app"; program = "${ardia}/bin/ardia";};
      in {
        packages = {inherit ardia; default = ardia;};
        apps = {ardia = app; default = app;};
        devShells.default = pkgs.mkShell {packages = [ardia];};
      };
    };
}
