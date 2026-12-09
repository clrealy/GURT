#!/usr/bin/env bash
# GURT's app for macOS: GURT.app (one universal binary, Apple Silicon + Intel) and Grape.app (the same program: inside
# Grape.app it opens Grape, Linux apps on your Mac), zipped together as GURT-macos.zip, and GURT-macos.pkg: the
# installer you double-click (both apps + the gurt command).
# runs on a Mac (CI's macOS runner): lipo + codesign + ditto are Apple's.
#   tools/make-mac-app.sh <out-dir> <gurt-app for arm64> <gurt-app for x86_64>
# not notarized (that needs an Apple Developer ID): install.sh and gurt gui download it with curl, which leaves no
# quarantine flag, so it opens without Gatekeeper's warning. downloaded by hand in a browser: right-click → Open once
set -euo pipefail
out=${1:?out dir}; arm=${2:?arm64 binary}; x86=${3:?x86_64 binary}
root=$(cd "$(dirname "$0")/.." && pwd)
ver=$(sed -n 's/^GURT_VERSION="\(.*\)"$/\1/p' "$root/gurt")
mkdir -p "$out"; out=$(cd "$out" && pwd)
app="$out/GURT.app"
rm -rf "$app" "$out/Grape.app" "$out/GURT-macos.zip" "$out/GURT-macos.pkg"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
lipo -create -output "$app/Contents/MacOS/gurt-app" "$arm" "$x86"
cp "$root/app/macos/GURT.icns" "$app/Contents/Resources/GURT.icns"
cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>GURT</string>
  <key>CFBundleDisplayName</key><string>GURT</string>
  <key>CFBundleIdentifier</key><string>org.gurtproject.gurt</string>
  <key>CFBundleExecutable</key><string>gurt-app</string>
  <key>CFBundleIconFile</key><string>GURT</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$ver</string>
  <key>CFBundleVersion</key><string>$ver</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleDocumentTypes</key>
  <array>
    <dict>
      <key>CFBundleTypeName</key><string>GURT package</string>
      <key>CFBundleTypeRole</key><string>Viewer</string>
      <key>CFBundleTypeExtensions</key><array><string>gurt</string><string>gurtsrc</string></array>
    </dict>
  </array>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLName</key><string>GURT link</string>
      <key>CFBundleURLSchemes</key><array><string>gpm</string></array>
    </dict>
  </array>
</dict>
</plist>
EOF
# 🍇 Grape.app: the same binary (it sees it's inside Grape.app), Grape's icon, no GURT file types
grape="$out/Grape.app"
mkdir -p "$grape/Contents/MacOS" "$grape/Contents/Resources"
cp "$app/Contents/MacOS/gurt-app" "$grape/Contents/MacOS/gurt-app"
cp "$root/app/macos/Grape.icns" "$grape/Contents/Resources/Grape.icns"
cat > "$grape/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Grape</string>
  <key>CFBundleDisplayName</key><string>Grape</string>
  <key>CFBundleIdentifier</key><string>org.gurtproject.grape</string>
  <key>CFBundleExecutable</key><string>gurt-app</string>
  <key>CFBundleIconFile</key><string>Grape</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$ver</string>
  <key>CFBundleVersion</key><string>$ver</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF
# Apple Silicon only runs signed code: an ad-hoc signature (no Developer ID needed) does it
codesign --force --deep --sign - "$app"
codesign --force --deep --sign - "$grape"
( cd "$out" && ditto -c -k --keepParent GURT.app GURT-macos.zip && zip -qry GURT-macos.zip Grape.app )
# 📦 GURT-macos.pkg: the double-click installer. GURT.app + Grape.app into /Applications, gurt into /usr/local/bin
# (gurt itself still needs Homebrew for its bash + GNU tools: it says so the first time you run it)
pk=$(mktemp -d)
mkdir -p "$pk/root/Applications" "$pk/root/usr/local/bin" "$pk/root/usr/local/share/gurt"
cp -R "$app" "$grape" "$pk/root/Applications/"
install -m755 "$root/gurt" "$pk/root/usr/local/bin/gurt"
for m in deps.map vibes.map gh-only.map keys.map packs.map; do install -m644 "$root/$m" "$pk/root/usr/local/share/gurt/$m"; done
pkgbuild --quiet --root "$pk/root" --identifier org.gurtproject.gurt --version "$ver" --install-location / --ownership recommended "$pk/gurt.pkg"
productbuild --quiet --identifier org.gurtproject.gurt --version "$ver" --package "$pk/gurt.pkg" "$out/GURT-macos.pkg"
rm -rf "$pk"
echo "made $out/GURT-macos.zip (GURT.app + Grape.app, $ver, $(lipo -archs "$app/Contents/MacOS/gurt-app"))"
