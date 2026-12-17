# ardia-flake

A Nix flake for [Ardia](https://github.com/ardia-browser/ardia) stable and nightly builds.

## Quick start

```sh
nix run github:greyxp1/ardia-flake # or github:greyxp1/ardia-flake#nightly
```

## Installation

Add Ardia to your flake inputs:

```nix
inputs.ardia.url = "github:greyxp1/ardia-flake";
```

Import and enable the module in your NixOS or Home Manager configuration:

```nix
{inputs, ...}: {
  # Use homeModules.ardia for Home Manager.
  imports = [inputs.ardia.nixosModules.ardia];
  programs.ardia.enable = true;
}
```

The package includes the `ardia` command, which runs CLI commands like `ardia tabs` and starts the browser otherwise, and `ardia-cli` for the CLI alone. Its agent skill is in `share/ardia/skills/ardia`.

## Options

- `enable`: install Ardia.
- `package`: Ardia package to configure, `inputs.ardia.packages.${pkgs.stdenv.hostPlatform.system}.stable` (the default) or `.nightly`. Stable has no arm64 build yet, so arm64 defaults to nightly.
- `defaultBrowser`: register Ardia as the default browser.
- `flags`: extra Chromium command-line flags passed to Ardia.
- `config`: the contents of [`config.json`](https://ardia.dev/docs/config), with settings and the theme.
- `themes`: [themes](https://ardia.dev/docs/config) by name, which `config.theme` selects.
- `extensions`: store and unpacked extensions.
- `extraPolicies`: Chromium policy values written to managed policy files. Ardia reads them from `/etc/chromium/policies/managed`, which other Chromium browsers share.

### Extensions

Use `id` for store extensions or `path` for unpacked extensions. Set `pin` to pin an extension to the address field, which needs its `id`.

```nix
programs.ardia.extensions = {
  darkReader = {
    id = "eimadpbcbfnmbkopoojfekhnkhdbieeh";
    pin = true;
  };
  equicord.path = config.programs.nixcord.browser.finalPackage;
};
```

## Example configuration

```nix
programs.ardia = {
  enable = true;
  flags = ["--enable-features=HeliumMiddleClickAutoscroll"];

  config.settings = {
    sidebarSide = "right";
    memorySaverMode = "maximum";
  };

  extensions = {
    sponsorBlock.id = "mnjggcdmjocbbbhaepdhchncahnbgone";
    bitwarden.id = "nngceckbapebfimnlniiiahkandclblb";
  };
};
```
