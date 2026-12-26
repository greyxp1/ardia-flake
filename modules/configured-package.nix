{
  cfg,
  lib,
  symlinkJoin,
  makeShellWrapper,
  writeTextDir,
  writeShellApplication,
  coreutils,
  util-linuxMinimal,
}: let
  unpackedExtensions = lib.filterAttrs (_: extension: extension.path != null) cfg.extensions;
  extensionDirectory = name: builtins.hashString "sha256" name;
  # Ardia watches the folder a linked file is in and everything below it, which would be the whole store for a bare file.
  linkedFile = name: value: "${writeTextDir name (builtins.toJSON value)}/${name}";
  themeFile = name: lib.escapeShellArg "${name}.json";
  managesConfig = cfg.config != {} || cfg.themes != {};
  prepareProfile = writeShellApplication {
    name = "ardia-prepare-profile";
    runtimeInputs = [coreutils];
    text = ''
      ${lib.optionalString managesConfig ''
        config_dir="''${XDG_CONFIG_HOME:-$HOME/.config}/ardia/config"
        mkdir -p "$config_dir"
        ${lib.optionalString (cfg.config != {}) ''
          ln -sfn ${linkedFile "config.json" cfg.config} "$config_dir/config.json"
        ''}
        ${lib.optionalString (cfg.themes != {}) ''
          mkdir -p "$config_dir/themes"
          ${lib.concatMapAttrsStringSep "\n" (name: theme: ''
              ln -sfn ${linkedFile "theme.json" theme} "$config_dir/themes/"${themeFile name}
            '')
            cfg.themes}
        ''}
        # Only links into the store are removed, so themes made in Ardia or by hand stay.
        for theme in "$config_dir"/themes/*.json; do
          case "''${theme##*/}" in
            ${lib.optionalString (cfg.themes != {}) "${lib.concatMapStringsSep "|" themeFile (lib.attrNames cfg.themes)}) ;;"}
            *) if [[ "$(readlink "$theme")" == ${builtins.storeDir}/* ]]; then rm "$theme"; fi ;;
          esac
        done
      ''}
      ${lib.optionalString (unpackedExtensions != {}) ''
        extension_root="''${XDG_DATA_HOME:-$HOME/.local/share}/ardia/extensions"
        mkdir -p "$extension_root"
        exec 8<"$extension_root"
        ${lib.getExe' util-linuxMinimal "flock"} 8
        ${lib.concatMapAttrsStringSep "\n" (name: extension: let
            path = "${extension.path}";
          in ''
            extension_dir="$extension_root/${extensionDirectory name}"
            if [ "$(cat "$extension_dir/.nix-source" 2>/dev/null)" != ${lib.escapeShellArg path} ]; then
              temporary=$(mktemp -d "$extension_root/.extension.XXXXXX")
              trap 'rm -rf "$temporary"' EXIT
              cp -r ${lib.escapeShellArg "${path}/."} "$temporary/"
              chmod -R u+w "$temporary"
              printf '%s' ${lib.escapeShellArg path} > "$temporary/.nix-source"
              rm -rf "$extension_dir"
              mv -T "$temporary" "$extension_dir"
            fi
          '')
          unpackedExtensions}
      ''}
    '';
  };
  extensionDirectories = map (name: "$extension_root/${extensionDirectory name}") (lib.attrNames unpackedExtensions);
  # Wrapping the browser binary rather than bin/ardia keeps commands like `ardia tabs` going to the CLI without the flags.
  wrapperArgs =
    [
      "--add-flags"
      (lib.escapeShellArgs cfg.flags)
    ]
    ++ lib.optionals (managesConfig || unpackedExtensions != {}) [
      "--run"
      (lib.getExe prepareProfile)
    ]
    ++ lib.optionals (unpackedExtensions != {}) [
      "--run"
      ''extension_root="''${XDG_DATA_HOME:-$HOME/.local/share}/ardia/extensions"''
      "--add-flags"
      ''"--load-extension=${lib.concatStringsSep "," extensionDirectories}"''
    ];
in
  if cfg.flags == [] && !managesConfig && unpackedExtensions == {}
  then cfg.package
  else
    symlinkJoin {
      name = "${cfg.package.name}-configured";
      paths = [cfg.package];
      nativeBuildInputs = [makeShellWrapper];
      # The launcher finds the browser beside its own resolved path, so it and bin/ardia become copies pointing here.
      postBuild = ''
        base=${cfg.package}
        rm $out/bin/ardia $out/lib/ardia/ardia-launch $out/lib/ardia/ardia
        cp $base/lib/ardia/ardia-launch $out/lib/ardia/ardia-launch
        substitute $base/bin/ardia $out/bin/ardia --replace-fail $base/lib/ardia/ardia-launch $out/lib/ardia/ardia-launch
        chmod +x $out/bin/ardia
        makeShellWrapper $base/lib/ardia/ardia $out/lib/ardia/ardia ${lib.escapeShellArgs wrapperArgs}
      '';
      meta = cfg.package.meta;
    }
