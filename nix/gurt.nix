# gurt (one bash script) + what it reads next to it (the maps, its icon, the Wilhelm scream) + GURT's app on Linux.
# The tools gurt calls go in GURT_EXTRA_PATH: after yours on PATH, so your system's own (sudo, your package
# manager…) still win, but nothing gurt needs is missing on a bare NixOS.
{ lib, stdenvNoCC, version, gurt-app ? null
, bash, coreutils, findutils, gnused, gawk, gnugrep, gnutar, gzip, xz, zstd, bzip2, unzip, cpio
, curl, git, file, python3, binutils, libarchive, which, diffutils, jq, fontconfig
, util-linux, bubblewrap, patchelf, pipewire, alsa-utils }:

let
  isLinux = stdenvNoCC.hostPlatform.isLinux;
  tools = [ bash coreutils findutils gnused gawk gnugrep gnutar gzip xz zstd bzip2 unzip cpio curl git file python3
            binutils libarchive which diffutils jq fontconfig.bin ]
    ++ lib.optionals isLinux [ util-linux bubblewrap patchelf   # Ponds (bubblewrap), NixOS (patchelf)
                               pipewire alsa-utils ];          # GURT's app plays its sounds + music through pw-cat / aplay
in
stdenvNoCC.mkDerivation {
  pname = "gurt";
  inherit version;

  src = lib.fileset.toSource {
    root = ./..;
    fileset = lib.fileset.unions [
      ../gurt ../gurt.conf ../deps.map ../vibes.map ../gh-only.map ../keys.map ../packs.map
      ../assets/wilhelm.mp3 ../site/assets/apple-touch-icon.png
    ];
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 gurt $out/bin/gurt
    for f in deps.map vibes.map gh-only.map keys.map packs.map gurt.conf; do install -Dm644 $f $out/share/gurt/$f; done
    install -Dm644 assets/wilhelm.mp3 $out/share/gurt/wilhelm.mp3
    install -Dm644 site/assets/apple-touch-icon.png $out/share/gurt/gurt.png
    install -Dm644 site/assets/apple-touch-icon.png $out/share/icons/hicolor/256x256/apps/gurt.png
    substituteInPlace $out/bin/gurt --replace-fail 'GURT_EXTRA_PATH=""' 'GURT_EXTRA_PATH="${lib.makeBinPath tools}"'
  '' + lib.optionalString isLinux ''
    mkdir -p $out/share/applications
    mimes=$(sed -n 's/^GURT_MIMES="\(.*\)"$/\1/p' gurt)
    printf '%s\n' "[Desktop Entry]" "Type=Application" "Name=GURT" "GenericName=Package Manager" \
      "Comment=every distro's packages, on every distro" "Exec=gurt gui %u" "Icon=gurt" "Terminal=false" "StartupWMClass=gurt" \
      "Categories=System;PackageManager;" "Keywords=packages;install;aur;apt;flatpak;" "MimeType=$mimes" > $out/share/applications/gurt.desktop
    printf '%s\n' "[Desktop Entry]" "Type=Application" "Name=GURT Setup Wizard" "GenericName=Setup Wizard" \
      "Comment=set GURT up: sources, your look, starter apps" "Exec=gurt gui --wizard" "Icon=gurt" "Terminal=false" \
      "StartupWMClass=gurt-setup" "Categories=System;Settings;" "Keywords=gurt;setup;wizard;install;" > $out/share/applications/gurt-setup.desktop
  '' + lib.optionalString (gurt-app != null) ''
    mkdir -p $out/lib/gurt
    ln -s ${gurt-app}/bin/gurt-app $out/lib/gurt/gurt-app
  '' + ''
    runHook postInstall
  '';

  passthru = { inherit gurt-app; };

  meta = {
    description = "Every distro's packages on any distro: the AUR, apt, dnf, Flathub, nixpkgs, Ponds and more";
    homepage = "https://gurtproject.org";
    license = lib.licenses.mit;
    mainProgram = "gurt";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
