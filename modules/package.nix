{
  stdenv,
  lib,
  autoPatchelfHook,
  makeShellWrapper,
  wrapGAppsHook3,
  addDriverRunpath,
  runtimeShell,
  bash,
  coreutils,
  gnugrep,
  xdg-utils,
  alsa-lib,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  fontconfig,
  gdk-pixbuf,
  glib,
  gsettings-desktop-schemas,
  gtk3,
  gtk4,
  libgbm,
  libGL,
  libkrb5,
  libpulseaudio,
  libsecret,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  speechd-minimal,
  systemdLibs,
  vulkan-loader,
  wayland,
  version,
  arch,
  src,
}: let
  # Linked by the binaries or loaded with dlopen at runtime.
  libraries = [
    alsa-lib
    at-spi2-core
    cairo
    cups
    dbus
    expat
    fontconfig
    gdk-pixbuf
    glib
    gtk3
    gtk4
    libgbm
    libGL
    libkrb5
    libpulseaudio
    libsecret
    libva
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
    pciutils
    pipewire
    speechd-minimal
    stdenv.cc.cc
    systemdLibs
    vulkan-loader
    wayland
  ];
in
  stdenv.mkDerivation {
    pname = "ardia";
    inherit version src;
    sourceRoot = "ardia";
    nativeBuildInputs = [autoPatchelfHook makeShellWrapper wrapGAppsHook3];
    # gsettings-desktop-schemas gives GTK the desktop's interface settings.
    buildInputs = [bash gsettings-desktop-schemas] ++ libraries;
    dontBuild = true;
    # Stripping drops the program appended to the CLI's Bun executable.
    dontStrip = true;
    dontWrapGApps = true;

    # dlopen searches the caller's runpath, so every ELF file gets the libraries and the system GPU drivers.
    # LD_LIBRARY_PATH would leak into child programs and hide the bundled libwayland-client the app shares with Chromium.
    appendRunpaths = [(lib.makeLibraryPath libraries) "${addDriverRunpath.driverLink}/lib"];

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin $out/share
      cp -r lib $out/lib
      cp -r share/applications share/icons share/polkit-1 $out/share
      runtime=$out/lib/ardia

      # nixpkgs' Vulkan loader also finds the drivers in /run/opengl-driver.
      ln -sf ${lib.getLib vulkan-loader}/lib/libvulkan.so.1 $runtime/libvulkan.so.1

      # The store can't hold the setuid sandbox helper, so Chromium uses user namespaces.
      rm $runtime/chrome-sandbox

      # Without Qt, Chromium falls back to GTK as it does when the Qt shims fail to load.
      rm $runtime/libqt5_shim.so $runtime/libqt6_shim.so

      # "managed" turns off Ardia's own updater.
      rm $runtime/ardia-update-verify $runtime/linux-update.pem
      cat > $runtime/ardia-update <<'EOF'
      #!${runtimeShell}
      [ $# = 1 ] && [ "$1" = kind ] && echo managed
      EOF
      sed -i '/<action id="dev.ardia.linux.update">/,/<\/action>/d' $out/share/polkit-1/actions/dev.ardia.linux.policy

      # ardia-launch hands commands like `ardia tabs` to the CLI, which Ardia would otherwise install in the home directory.
      # Setting ARDIA_CLI_HOME instead would also move the CLI's own state, such as where it installed agent skills, into the store.
      cli=$out/lib/ardia-cli
      mkdir -p $cli/${version}
      tar -xzf $runtime/cli/ardia-cli-${version}-linux-${arch}.tar.gz -C $cli/${version} --strip-components=1
      ln -s ${version} $cli/current
      rm -r $runtime/cli
      ln -s ../lib/ardia-cli/current/bin/ardia $out/bin/ardia-cli
      substituteInPlace $runtime/ardia-launch --replace-fail '$data_home/ardia/cli}' "$cli}"
      runHook postInstall
    '';

    # A shell wrapper lets the configured package point it at its own launcher.
    preFixup = ''
      makeShellWrapper $out/lib/ardia/ardia-launch $out/bin/ardia \
        "''${gappsWrapperArgs[@]}" \
        --suffix PATH : ${lib.makeBinPath [coreutils gnugrep xdg-utils]}
    '';

    # The CLI writes its agent skill, which it otherwise installs into each agent's home folder.
    # Only $out/lib/ardia needs the GUI appendRunpaths; stuffing them into the CLI's Bun executable
    # shifts its appended payload on aarch64-linux and causes a segfault.
    dontAutoPatchelf = true;
    postFixup = ''
      autoPatchelf $out/lib/ardia
      patchelf --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" \
        $out/lib/ardia-cli/${version}/bin/ardia \
        $out/lib/ardia-cli/${version}/bin/ardia-core
      HOME=$TMPDIR $out/bin/ardia-cli skills install --no-cua
      mkdir -p $out/share/ardia/skills
      cp -r $TMPDIR/.agents/skills/ardia $out/share/ardia/skills/
      rm $out/share/ardia/skills/ardia/.ardia-skill
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      export HOME=$TMPDIR
      $out/lib/ardia/ardia-update install $TMPDIR && exit 1
      [ "$(cat $out/lib/ardia/VERSION)" = ${version} ]
      $out/lib/ardia/ardia --version
      $out/bin/ardia browse --help > /dev/null
      [ "$($out/lib/ardia/ardia-update kind)" = managed ]
    '';

    meta = {
      description = "Chromium browser with a vertical sidebar, spaces and a command-line interface";
      homepage = "https://ardia.dev";
      license = lib.licenses.gpl3Only;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      platforms = ["x86_64-linux" "aarch64-linux"];
      mainProgram = "ardia";
    };
  }
