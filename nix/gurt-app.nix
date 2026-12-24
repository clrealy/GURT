# GURT's app (gurt gui, the Setup Wizard, GURTd): app/, built with nixpkgs' Rust. Its window libraries are
# loaded at run time (winit, glow), so they go in its rpath, like nixpkgs does for other egui apps.
{ lib, rustPlatform, version, pkg-config, zstd, libGL, libxkbcommon, wayland, xorg, pkgs }:

let
  x11 = name: old: pkgs.${name} or xorg.${old};   # nixpkgs renamed xorg.libX11 → libx11 & co
  runtime = [ libGL libxkbcommon wayland (x11 "libx11" "libX11") (x11 "libxcursor" "libXcursor")
              (x11 "libxrandr" "libXrandr") (x11 "libxi" "libXi") ];
in
rustPlatform.buildRustPackage {
  pname = "gurt-app";
  inherit version;

  # app/ plus the images it builds in (include_bytes! ../../site/assets/…)
  src = lib.fileset.toSource {
    root = ./..;
    fileset = lib.fileset.unions [
      (lib.fileset.difference ../app (lib.fileset.maybeMissing ../app/target))
      ../site/assets/apple-touch-icon.png ../site/assets/gurt-logo.svg ../site/assets/dirt-logo.png
    ];
  };
  sourceRoot = "source/app";
  cargoLock.lockFile = ../app/Cargo.lock;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ zstd ];   # .stone (AerynOS's packages): the vendored stone crate links zstd

  doCheck = false;

  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath runtime} $out/bin/gurt-app
  '';

  meta = {
    description = "GURT's app: browse, install and update everything gurt can, in six skins";
    homepage = "https://gurtproject.org";
    license = lib.licenses.mit;
    mainProgram = "gurt-app";
    platforms = lib.platforms.linux;
  };
}
