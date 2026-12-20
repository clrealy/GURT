#!/usr/bin/env bash
# gurt install <app> --version <ver>, with fakes, on any Linux: a pretend Arch Archive, a pretend snapshot.debian.org
# (file://, real .pkg.tar.zst / .deb files), a pretend AUR (a local git repo with two versions of a PKGBUILD).
# the version you asked for goes in and gets held; sources that can't pick one say why
#   tools/pin-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
for c in zstd git python3; do command -v $c >/dev/null || { echo "pin-selftest: needs $c, skipping"; exit 0; }; done
t=$(mktemp -d); root=$t/root
fail() { echo "::error::pin-selftest: $*" >&2; exit 1; }
arch=$(uname -m)
mkdir -p "$root" "$t/home" "$t/cache/index" "$t/out"
export HOME="$t/home" GURT_CACHE="$t/cache" GURT_NO_WIZARD=1 GURT_PLAIN=1 GURT_HOOK_NET=0 GURT_ROOT="$root" GURT_ALLOW_ROOT=1
db=$root/var/lib/gurt/local

# ── pacman/: the repo has 2.12, the Arch Archive has every build ──
a=$t/archive/h/hello; mkdir -p "$a"
for v in 2.10-1 2.10-2 2.12-1; do
  d=$t/build/$v; mkdir -p "$d/usr/bin"; echo "hello $v" > "$d/usr/bin/hello"
  printf 'pkgname = hello\npkgver = %s\npkgdesc = says hello\narch = %s\nsize = 1\n' "$v" "$arch" > "$d/.PKGINFO"
  tar --zstd -cf "$a/hello-$v-$arch.pkg.tar.zst" -C "$d" .PKGINFO usr
done
for f in "$a"/*.zst; do printf '<a href="%s">%s</a>\n' "${f##*/}" "${f##*/}"; done > "$a/index.html"
printf 'hello\t2.12-1\thello-2.12-1-%s.pkg.tar.zst\tsha256:%s\t\tsays hello\t\n' "$arch" "$(sha256sum "$a/hello-2.12-1-$arch.pkg.tar.zst" | cut -d' ' -f1)" > "$t/cache/index/pacman.v2.tsv"
export GURT_ARCH_ARCHIVE="file://$t/archive" PACMAN_MIRROR="file://$a"
"$gurt" -y --no-box install pacman/hello --version 2.10 > "$t/out/p1" 2>&1 || { cat "$t/out/p1"; fail "pacman/hello --version 2.10 failed"; }
[[ $(cat "$root/usr/bin/hello") == "hello 2.10-2" ]] || { cat "$t/out/p1"; fail "pacman/hello isn't the newest 2.10 build (2.10-2)"; }
[[ -f $db/pacman:hello/held ]] || fail "the pinned pacman/hello isn't held"
grep -q 'stays at 2.10-2' "$t/out/p1" || { cat "$t/out/p1"; fail "it didn't say it's held at 2.10-2"; }
"$gurt" -y --no-box install pacman/hello -v 2.10-2 > "$t/out/p2" 2>&1 || { cat "$t/out/p2"; fail "-v 2.10-2 again failed"; }
grep -q 'already installed' "$t/out/p2" || { cat "$t/out/p2"; fail "the same pinned version installed twice"; }
if "$gurt" -y --no-box install pacman/hello --version 9.9 > "$t/out/p3" 2>&1; then fail "a version the Arch Archive never had installed"; fi
grep -q 'has no hello 9.9' "$t/out/p3" || { cat "$t/out/p3"; fail "no 'the Arch Archive has no hello 9.9'"; }
"$gurt" -y remove pacman/hello >/dev/null 2>&1 || true

# ── apt/: snapshot.debian.org ──
if command -v dpkg-deb >/dev/null; then
  da=$(dpkg --print-architecture); d=$t/deb/hello; mkdir -p "$d/DEBIAN" "$d/usr/bin"
  printf 'Package: hello\nVersion: 2.10-3\nArchitecture: %s\nMaintainer: t <t@t>\nDescription: says hello\n' "$da" > "$d/DEBIAN/control"
  echo "hello deb 2.10-3" > "$d/usr/bin/hello"; dpkg-deb -Zgzip --root-owner-group -b "$d" "$t/hello.deb" >/dev/null
  h=$(sha1sum "$t/hello.deb" | cut -d' ' -f1); s=$t/snap; mkdir -p "$s/mr/binary/hello/2.10-3" "$s/file"
  cp "$t/hello.deb" "$s/file/$h"
  echo '{"result":[{"binary_version":"2.12-1"},{"binary_version":"2.10-3"},{"binary_version":"2.10-2"}]}' > "$s/mr/binary/hello/index.html"
  printf '{"result":[{"architecture":"%s","hash":"%s"}],"fileinfo":{"%s":[{"name":"hello_2.10-3_%s.deb"}]}}' "$da" "$h" "$h" "$da" > "$s/mr/binary/hello/2.10-3/binfiles.json"
  printf 'hello\t2.12-1\tpool/h/hello_2.12-1.deb\tsha256:00\t\tsays hello\t\n' > "$t/cache/index/apt.v2.tsv"
  GURT_DEB_SNAPSHOT="file://$s" APT_MIRROR=https://deb.debian.org/debian "$gurt" -y --no-box install apt/hello -v 2.10 > "$t/out/a1" 2>&1 ||
    { cat "$t/out/a1"; fail "apt/hello -v 2.10 failed"; }
  [[ $(cat "$root/usr/bin/hello") == "hello deb 2.10-3" && -f $db/apt:hello/held ]] || { cat "$t/out/a1"; fail "apt/hello isn't Debian's 2.10-3, held"; }
  "$gurt" -y remove apt/hello >/dev/null 2>&1 || true
  echo junk >> "$s/file/$h"; rm -rf "$t/cache/foreign/apt"
  if GURT_DEB_SNAPSHOT="file://$s" APT_MIRROR=https://deb.debian.org/debian "$gurt" -y --no-box install apt/hello -v 2.10 > "$t/out/a2" 2>&1; then
    fail "a .deb that doesn't match snapshot's checksum went in"; fi
  grep -q "doesn't match snapshot.debian.org's checksum" "$t/out/a2" || { cat "$t/out/a2"; fail "no checksum refusal"; }
else echo "pin-selftest: no dpkg-deb, skipping apt/"; fi

# ── aur/: the PKGBUILD from when it was that version ──
g=$t/aurwork; git init -q "$g"; git -C "$g" config user.email t@t; git -C "$g" config user.name t
for v in 1.0 2.0; do
  cat > "$g/PKGBUILD" <<P
pkgname=pinme
pkgver=$v
pkgrel=1
pkgdesc="pin test"
arch=(any)
license=(MIT)
source=()
package() { install -Dm644 /dev/stdin "\$pkgdir/usr/share/pinme/version" <<<"$v"; }
P
  printf 'pkgbase = pinme\n\tpkgdesc = pin test\n\tpkgver = %s\n\tpkgrel = 1\n\tarch = any\n\tlicense = MIT\n\npkgname = pinme\n' "$v" > "$g/.SRCINFO"
  git -C "$g" add -A; git -C "$g" commit -qm "$v"
done
mkdir -p "$t/aur"; git clone -q --bare "$g" "$t/aur/pinme.git"
AUR_URL="file://$t/aur" "$gurt" -y --no-box install aur/pinme --version 1.0 > "$t/out/u1" 2>&1 || { cat "$t/out/u1"; fail "aur/pinme --version 1.0 failed"; }
[[ $(cat "$root/usr/share/pinme/version") == 1.0 && -f $db/aur:pinme/held ]] || { cat "$t/out/u1"; fail "aur/pinme isn't 1.0, held"; }
if AUR_URL="file://$t/aur" "$gurt" -y --no-box install aur/pinme --version 3.0 > "$t/out/u2" 2>&1; then fail "aur/pinme 3.0 (never existed) installed"; fi
grep -q 'was never 3.0' "$t/out/u2" || { cat "$t/out/u2"; fail "no 'aur/pinme was never 3.0'"; }

# ── the ones that can't, and how they say it ──
if "$gurt" -y install flatpak/org.gimp.GIMP --version 2.10 > "$t/out/f" 2>&1; then fail "flatpak/ took a version"; fi
grep -q "flatpak/ can't install a chosen version: Flathub keeps one build" "$t/out/f" || { cat "$t/out/f"; fail "flatpak/ didn't say why"; }
if "$gurt" -y install a b --version 1 > "$t/out/m" 2>&1; then fail "--version took two apps"; fi
grep -q 'one app at a time' "$t/out/m" || { cat "$t/out/m"; fail "no 'one app at a time'"; }
if "$gurt" -y install pacman/hello --version > "$t/out/e" 2>&1; then fail "--version with no version went on"; fi
grep -q 'needs a version' "$t/out/e" || { cat "$t/out/e"; fail "no 'needs a version'"; }
"$gurt" --version 2>&1 | grep -qi 'gurt' || fail "gurt --version stopped printing gurt's version"
rm -rf "${t:?}"
echo "--version: the Arch Archive, snapshot.debian.org, the AUR's history, held after; the rest say why ✅"
