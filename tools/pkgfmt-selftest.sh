#!/usr/bin/env bash
# gurt's .stone (AerynOS) and .pkg (macOS) writers + readers, both ways, on Linux (CI's app job):
#   a test package with /usr, /etc and /opt in it → .stone → unpacked (everything under /usr, the link followed)
#   → back to a .deb · → .pkg (macOS only allows /usr/local) → read back to a .tar.gz
#   tools/pkgfmt-selftest.sh [path to gurt]     (GURT_APP = a gurt-app that knows .stone)
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
app=${GURT_APP:?set GURT_APP to a gurt-app build}
t=$(mktemp -d)
export GURT_CACHE="$t/cache"
mkdir -p "$t/tree/usr/bin" "$t/tree/etc/hello" "$t/tree/opt/hello"
printf '#!/bin/sh\necho hello\n' > "$t/tree/opt/hello/hello"; chmod 755 "$t/tree/opt/hello/hello"
ln -s /opt/hello/hello "$t/tree/usr/bin/hello"
echo x=1 > "$t/tree/etc/hello/hello.conf"
printf 'pkgname = hello\npkgver = 2.0\npkgrel = 3\npkgdesc = test\narch = x86_64\ndepends = curl\n' > "$t/tree/.PKGINFO"
( cd "$t/tree" && tar -czf ../hello-2.0-3-x86_64.gurt .PKGINFO usr etc opt )

"$gurt" -y convert "$t/hello-2.0-3-x86_64.gurt" stone -o "$t/out" --no-sign
s="$t/out/hello-2.0-3-1-$(uname -m).stone"
"$app" --stone-info "$s" | tee "$t/i.txt"
grep -qx 'name = hello' "$t/i.txt"; grep -qx 'depends = curl' "$t/i.txt"
"$app" --stone-unpack "$s" "$t/un" >/dev/null
[[ $(readlink "$t/un/usr/bin/hello") == /usr/lib/opt/hello/hello ]] || { echo "::error::the link didn't follow /opt"; exit 1; }
[[ -x $t/un/usr/lib/opt/hello/hello && -f $t/un/usr/share/defaults/etc/hello/hello.conf ]] || { echo "::error::the .stone's files aren't where moss wants them"; exit 1; }
if command -v dpkg-deb >/dev/null; then
  "$gurt" -y convert "$s" deb -o "$t/deb" --no-sign
  dpkg-deb -c "$t"/deb/*.deb | grep -q usr/lib/opt/hello/hello
fi
printf 'X' | dd of="$s" bs=1 seek=300 conv=notrunc 2>/dev/null
if "$app" --stone-unpack "$s" "$t/bad" >/dev/null 2>&1; then echo "::error::a broken .stone unpacked anyway"; exit 1; fi

"$gurt" -y convert "$t/hello-2.0-3-x86_64.gurt" pkg -o "$t/out" --no-sign
"$gurt" -y convert "$t/out/hello-2.0.pkg" tar.gz -o "$t/back" --no-sign
tar -tzf "$t"/back/*.tar.gz | tee "$t/l.txt" | grep -q usr/opt/hello/hello
echo ".stone + .pkg: written, read back, converted ✅ ($t)"
