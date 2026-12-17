{self}: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.ardia;
  jsonFormat = pkgs.formats.json {};
  option = type: default: description: lib.mkOption {inherit type default description;};
  extensions = lib.attrValues cfg.extensions;
  installedExtensions = lib.filter (extension: extension.path == null) extensions;
  pinnedExtensions = lib.filter (extension: extension.pin) extensions;
  extensionPolicies =
    lib.optionalAttrs (installedExtensions != []) {
      ExtensionInstallForcelist = map (extension: extension.id) installedExtensions;
    }
    // lib.optionalAttrs (pinnedExtensions != []) {
      ExtensionSettings = lib.listToAttrs (map (extension: lib.nameValuePair (lib.head (lib.splitString ";" extension.id)) {toolbar_pin = "force_pinned";}) pinnedExtensions);
    };
in {
  options.programs.ardia = {
    enable = lib.mkEnableOption "Ardia browser";
    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "inputs.ardia.packages.\${pkgs.stdenv.hostPlatform.system}.default";
      example = lib.literalExpression "inputs.ardia.packages.\${pkgs.stdenv.hostPlatform.system}.nightly";
      description = "Ardia package to use, either the stable or the nightly channel.";
    };
    flags = option (lib.types.listOf lib.types.str) []
      "Extra command-line flags passed to Ardia.";
    config = option jsonFormat.type {}
      "Contents of config.json in Ardia's config folder, linked there before each launch.";
    themes = option (lib.types.attrsOf jsonFormat.type) {}
      "Themes by name, linked into the themes folder in Ardia's config folder before each launch. Select one with config.theme.";
    extensions = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          id = option (lib.types.nullOr lib.types.str) null
            "Extension ID, optionally followed by a semicolon and update URL.";
          path = option (lib.types.nullOr lib.types.path) null
            "Unpacked extension directory copied to writable user data and loaded at startup.";
          pin = option lib.types.bool false
            "Pin the extension to the address field.";
        };
      });
      apply = lib.mapAttrs (name: extension:
        if extension.id == null && (extension.pin || extension.path == null)
        then throw "Ardia extension ${name} needs an id for store installation or pinning, or a path for unpacked installation"
        else extension);
      default = {};
      description = "Store and unpacked extensions.";
    };
    extraPolicies = option (lib.types.attrsOf jsonFormat.type) {}
      "Chromium policies installed by the NixOS module. Ardia reads them from the directory every Chromium-based browser shares.";
    defaultBrowser = option lib.types.bool false
      "Register Ardia as the default browser.";
    finalPolicyJson = lib.mkOption {
      type = lib.types.str;
      internal = true;
      readOnly = true;
      default = builtins.toJSON (lib.recursiveUpdate extensionPolicies cfg.extraPolicies);
    };
    finalPackage = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Ardia with the configured flags, config and unpacked extensions.";
      default = pkgs.callPackage ./configured-package.nix {inherit cfg;};
    };
  };
}
