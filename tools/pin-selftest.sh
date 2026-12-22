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
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME   # (GitHub's runners set one: these users are pretend)
export HOME="$t/home" GURT_CACHE="$t/cache" GURT_NO_WIZARD=1 GURT_PLAIN=1 GURT_HOOK_NET=0 GURT_ROOT="$root" GURT_ALLOW_ROOT=1
db=$root/var/lib/gurt/local

# ── pacman/: the repo has 2.12, the Arch Archive has every build ──
a=$t/archive/h/hello; mkdir -p "$a"
for v in 2.10-1 2.10-2 2.12-1; do
  d=$t/build/$v; mkdir -p "$d/usr/bin"; echo "hello $v" > "$d/usr/bin/hello"
  printf 'pkgname = hello\npkgver = %s\npkgdesc = says hello\narch = %s\nsize = 1\n' "$v" "$arch" > "$d/.PKGINFO"
  tar --zstd -cf "$a/hello-$v-$arch.pkg.tar.zst" -C "$d" .PKGINFO usr
done
{ printf '<a href="../">../</a>\n'   # (like archive.archlinux.org: a parent link, and a .sig next to every build)
  for f in "$a"/*.zst; do printf '<a href="%s">%s</a>\n<a href="%s.sig">%s.sig</a>\n' "${f##*/}" "${f##*/}" "${f##*/}" "${f##*/}"; done
} > "$a/index.html"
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
  # snapshot lists a binNMU (2.10-3+b1) ahead of 2.10-3, and Debian built it for one other architecture only
  echo '{"result":[{"binary_version":"2.12-1"},{"binary_version":"2.10-3+b1"},{"binary_version":"2.10-3"},{"binary_version":"2.10-2"}]}' > "$s/mr/binary/hello/index.html"
  printf '{"result":[{"architecture":"%s","hash":"%s"}],"fileinfo":{"%s":[{"name":"hello_2.10-3_%s.deb"}]}}' "$da" "$h" "$h" "$da" > "$s/mr/binary/hello/2.10-3/binfiles.json"
  mkdir -p "$s/mr/binary/hello/2.10-3+b1"
  printf '{"result":[{"architecture":"hurd-i386","hash":"deadbeef"}],"fileinfo":{"deadbeef":[{"name":"hello_2.10-3+b1_hurd-i386.deb"}]}}' > "$s/mr/binary/hello/2.10-3+b1/binfiles.json"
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
AUR_URL="file://$t/aur" "$gurt" -y --no-box --nodeps install aur/pinme --version 1.0 > "$t/out/u1" 2>&1 || { cat "$t/out/u1"; fail "aur/pinme --version 1.0 failed"; }
[[ $(cat "$root/usr/share/pinme/version") == 1.0 && -f $db/aur:pinme/held ]] || { cat "$t/out/u1"; fail "aur/pinme isn't 1.0, held"; }
if AUR_URL="file://$t/aur" "$gurt" -y --no-box --nodeps install aur/pinme --version 3.0 > "$t/out/u2" 2>&1; then fail "aur/pinme 3.0 (never existed) installed"; fi
grep -q 'was never 3.0' "$t/out/u2" || { cat "$t/out/u2"; fail "no 'aur/pinme was never 3.0'"; }

# ── the ones whose own list only has the newest: gurt goes where the version lives ──
bin=$t/bin; mkdir -p "$bin"; export PATH="$bin:$PATH" T_LOG=$t/log; : > "$T_LOG"
# zypper/: openSUSE's mirror only has 2.12 → another source that keeps old versions (yours first)
printf 'hello\t2.12-1\tx/hello-2.12-1.rpm\tsha256:00\t\tsays hello\t\n' > "$t/cache/index/zypper.v2.tsv"
if command -v dpkg-deb >/dev/null; then rm -rf "$t/cache/foreign/apt"; cp "$t/hello.deb" "$s/file/$h"; fi   # (the junk one above is gone)
GURT_DEB_SNAPSHOT="file://${s:-$t/nosnap}" APT_MIRROR=https://deb.debian.org/debian "$gurt" -y --no-box install zypper/hello --version 2.10 > "$t/out/z" 2>&1 ||
  { cat "$t/out/z"; fail "zypper/hello --version 2.10 didn't fall back"; }
grep -q 'instead 🔁' "$t/out/z" || { cat "$t/out/z"; fail "it didn't say where it got 2.10 instead"; }
k=$(sed -n 's/.*gets hello 2.10 from \([a-z]*\)\/ instead.*/\1/p' "$t/out/z" | head -n1)
[[ -n $k && -f $db/$k:hello/held ]] || { cat "$t/out/z"; ls "$db"; fail "the fallback ($k/hello) isn't installed + held"; }
"$gurt" -y remove "$k/hello" >/dev/null 2>&1 || true

# dnf/: Fedora's build archive (Koji)
if command -v dpkg-deb >/dev/null; then
  kj=$t/koji/gurttop; mkdir -p "$kj/3.2.2/2.fc41/$arch" "$kj/3.2.2/1.fc40/$arch"
  d=$t/deb/gurttop; mkdir -p "$d/DEBIAN" "$d/usr/bin"; echo "gurttop 3.2.2" > "$d/usr/bin/gurttop"
  printf 'Package: gurttop\nVersion: 3.2.2-2.fc41\nArchitecture: %s\nMaintainer: t <t@t>\nDescription: top\n' "$da" > "$d/DEBIAN/control"
  dpkg-deb -Zgzip --root-owner-group -b "$d" "$t/gurttop.deb" >/dev/null
  ( cd "$t" && "$gurt" convert gurttop.deb rpm ) > "$t/out/cv" 2>&1 || { cat "$t/out/cv"; fail "couldn't make the test .rpm"; }
  mv "$t"/gurttop*.rpm "$kj/3.2.2/2.fc41/$arch/gurttop-3.2.2-2.fc41.$arch.rpm"
  # like kojipkgs.fedoraproject.org: Apache's autoindex, with its sort links, a parent link and .el builds
  printf '<pre><a href="?C=N;O=D">Name</a> <a href="/packages/">Parent Directory</a>\n<a href="3.2.2/">3.2.2/</a>\n<a href="3.3.0/">3.3.0/</a>\n</pre>\n' > "$kj/index.html"
  printf '<pre><a href="?C=S;O=A">Size</a> <a href="/packages/gurttop/">Parent Directory</a>\n<a href="1.el9/">1.el9/</a>\n<a href="1.fc40/">1.fc40/</a>\n<a href="2.fc41/">2.fc41/</a>\n</pre>\n' > "$kj/3.2.2/index.html"
  printf 'gurttop\t3.3.0-1.fc42\tx/gurttop-3.3.0.rpm\tsha256:00\t\ttop\t\n' > "$t/cache/index/dnf.v2.tsv"
  GURT_KOJI="file://$t/koji" "$gurt" -y --no-box install dnf/gurttop -v 3.2.2 > "$t/out/k" 2>&1 || { cat "$t/out/k"; fail "dnf/gurttop -v 3.2.2 (Koji) failed"; }
  [[ $(cat "$root/usr/bin/gurttop") == "gurttop 3.2.2" && -f $db/dnf:gurttop/held ]] || { cat "$t/out/k"; fail "dnf/gurttop isn't Koji's 3.2.2, held"; }
fi

# flatpak/: the Flathub build that was that version
cat > "$bin/flatpak" <<'S'
#!/bin/sh
echo "flatpak $*" >> "$T_LOG"
case "$*" in
  *remotes*) echo flathub ;;
  *"remote-info"*--log*) printf '        ID: org.test.App\n    Commit: c3\n   History:\n\n    Commit: c2\n\n    Commit: c1\n' ;;
  *"remote-info"*--commit=c3*) echo '   Version: 3.0' ;;
  *"remote-info"*--commit=c2*) echo '   Version: 2.10.4' ;;
  *"remote-info"*--commit=c1*) echo '   Version: 2.10.2' ;;
esac
exit 0
S
# snap/: the channel that has it
cat > "$bin/snap" <<'S'
#!/bin/sh
echo "snap $*" >> "$T_LOG"
case $1 in
  info) printf 'name: tool\nchannels:\n  latest/stable:    3.1   2025-01-01 (30) 10MB -\n  2.x/stable:       2.9.1 2024-01-01 (20) 9MB -\n  2.x/edge:         ↑\ninstalled: -\n' ;;
  list) printf 'Name Version Rev\ntool 2.9.1 20\n' ;;
esac
exit 0
S
# nix/: the nixpkgs revision that had it
cat > "$bin/nix" <<'S'
#!/bin/sh
echo "nix $*" >> "$T_LOG"
case " $* " in
  *" eval "*currentSystem*) printf '%s-linux' "$(uname -m)" ;;
  *" profile add "*) mkdir -p "$HOME/.nix-profile"; echo '{}' > "$HOME/.nix-profile/manifest.json" ;;
  *) exit 1 ;;
esac
S
printf '#!/bin/sh\nexit 1\n' > "$bin/nix-instantiate"; chmod +x "$bin"/*
mkdir -p "$t/nixhub/v2/pkg"
# nixhub answers with every platform it built (macOS ones too, outputs sometimes null), so the system is what picks the revision
printf '{"name":"hello","summary":"says hello","license":"GPL-3.0-or-later","releases":[{"version":"2.12.1","last_updated":"2023-01-01T00:00:00Z","platforms":[{"arch":"x86-64","os":"Linux","system":"%s-linux","attribute_path":"hello","commit_hash":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","date":"2023-01-01T00:00:00Z","outputs":null}],"platforms_summary":"Linux"},{"version":"2.10","last_updated":"2022-02-06T12:41:57Z","platforms":[{"arch":"arm64","os":"macOS","system":"aarch64-darwin","attribute_path":"hello","commit_hash":"ffffffffffffffffffffffffffffffffffffffff","date":"2022-01-26T13:01:16Z","outputs":null},{"arch":"x86-64","os":"macOS","system":"x86_64-darwin","attribute_path":"hello","commit_hash":"ffffffffffffffffffffffffffffffffffffffff","date":"2022-01-26T13:01:16Z","outputs":null},{"arch":"x86-64","os":"Linux","system":"%s-linux","attribute_path":"hello","commit_hash":"0123456789abcdef0123456789abcdef01234567","date":"2022-02-06T12:41:57Z","outputs":null}],"platforms_summary":"Linux and macOS"}]}' "$arch" "$arch" > "$t/nixhub/v2/pkg/hello.json"
"$gurt" -y install flatpak/org.test.App --version 2.10.4 > "$t/out/fp" 2>&1 || { cat "$t/out/fp"; fail "flatpak/ --version failed"; }
grep -q 'flatpak update.*--commit=c2 org.test.App' "$T_LOG" && grep -q 'flatpak mask.*org.test.App' "$T_LOG" || { cat "$T_LOG"; fail "flatpak didn't go to the 2.10.4 build (c2) + mask it"; }
[[ -f $db/flatpak:org.test.App/held ]] || fail "the pinned flatpak isn't held"
"$gurt" -y install snap/tool -v 2.9.1 > "$t/out/sn" 2>&1 || { cat "$t/out/sn"; fail "snap/ --version failed"; }
grep -q 'snap install --channel=2.x/stable tool' "$T_LOG" && grep -q 'snap refresh --hold=forever tool' "$T_LOG" || { cat "$T_LOG"; fail "snap didn't take the 2.x/stable channel + hold it"; }
GURT_NIXHUB="file://$t/nixhub" "$gurt" -y install nix/hello -v 2.10 > "$t/out/nx" 2>&1 || { cat "$t/out/nx"; fail "nix/ --version failed"; }
grep -q 'profile add github:NixOS/nixpkgs/0123456789abcdef0123456789abcdef01234567#hello' "$T_LOG" || { cat "$T_LOG"; fail "nix didn't install hello from the revision that had 2.10"; }
[[ -f $db/nix:hello/held ]] || fail "the pinned nix/hello isn't held"
if GURT_NIXHUB="file://$t/nixhub" "$gurt" -y install nix/hello -v 9.9 > "$t/out/n9" 2>&1; then fail "nix/hello 9.9 (never existed) installed"; fi

# ── what's left says why ──
if "$gurt" -y install sys/glibc --version 2.30 > "$t/out/f" 2>&1; then fail "sys/ took a version"; fi
grep -q "sys/ can't install a chosen version" "$t/out/f" || { cat "$t/out/f"; fail "sys/ didn't say why"; }
if "$gurt" -y install a b --version 1 > "$t/out/m" 2>&1; then fail "--version took two apps"; fi
grep -q 'one app at a time' "$t/out/m" || { cat "$t/out/m"; fail "no 'one app at a time'"; }
if "$gurt" -y install pacman/hello --version > "$t/out/e" 2>&1; then fail "--version with no version went on"; fi
grep -q 'needs a version' "$t/out/e" || { cat "$t/out/e"; fail "no 'needs a version'"; }
"$gurt" --version 2>&1 | grep -qi 'gurt' || fail "gurt --version stopped printing gurt's version"
rm -rf "${t:?}"
echo "--version: the Arch Archive, snapshot.debian.org, Koji, the AUR's history, Flathub builds, snap channels, nixpkgs revisions, the fallback chain, all held ✅"
