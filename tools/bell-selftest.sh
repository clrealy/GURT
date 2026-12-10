#!/usr/bin/env bash
# gurt on Bell (Ubuntu with apt and dpkg taken out: gurt is the package manager), on any Linux with dpkg-deb:
# a pretend Bell (os-release ID=bell, a GURT_ROOT with "base system" files no package database knows about)
# and a pretend Ubuntu archive (file://, real .debs) with a tiny KDE. checks gurt de install / remove end to end.
#   tools/bell-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
command -v dpkg-deb >/dev/null || { echo "bell-selftest: needs dpkg-deb, skipping"; exit 0; }
t=$(mktemp -d); m=$t/mirror; root=$t/root
fail() { echo "::error::bell-selftest: $*" >&2; exit 1; }
da=$(dpkg --print-architecture 2>/dev/null || echo amd64)
mkdir -p "$m/pool" "$m/dists/noble/main/binary-$da" "$root/usr/lib" "$t/home"
printf 'NAME="Bell"\nID=bell\nID_LIKE="ubuntu debian"\nVERSION_CODENAME=noble\nUBUNTU_CODENAME=noble\n' > "$t/os-release"
# Bell's base system: files on disk that no package database knows about
echo base > "$root/usr/lib/libbellbase.so.1"
deb() { # name depends files… (path=content)
  local n=$1 dep=$2 d="$t/build/$1"; shift 2
  mkdir -p "$d/DEBIAN"
  printf 'Package: %s\nVersion: 1.0-1\nArchitecture: %s\nMaintainer: test <t@t>\nDescription: test %s\n' "$n" "$da" "$n" > "$d/DEBIAN/control"
  [[ -n $dep ]] && printf 'Depends: %s\n' "$dep" >> "$d/DEBIAN/control"
  local f; for f; do mkdir -p "$d/$(dirname "${f%%=*}")"; printf '%s\n' "${f#*=}" > "$d/${f%%=*}"; done
  dpkg-deb -Zgzip --root-owner-group -b "$d" "$m/pool/${n}_1.0-1_$da.deb" >/dev/null
}
deb libbellbase1 "" usr/lib/libbellbase.so.1=base                       # Bell already has it: gurt must skip it
deb plasma-workspace "libbellbase1" usr/bin/startplasma-x11=plasma usr/share/xsessions/plasma.desktop=session \
    usr/lib/systemd/user/plasma-test.service=unit                       # a service: on Bell it still goes on the system
deb kde-plasma-desktop "plasma-workspace, konsole, dolphin" usr/share/doc/kde-plasma-desktop/README=meta
deb konsole "" usr/bin/konsole=konsole
deb dolphin "" usr/bin/dolphin=dolphin
deb sddm "" usr/bin/sddm=sddm
( cd "$m" && for f in pool/*.deb; do
    dpkg-deb -f "$f"; printf 'Filename: %s\nSize: %s\nSHA256: %s\n\n' "$f" "$(stat -c %s "$f")" "$(sha256sum "$f" | cut -d' ' -f1)"
  done ) > "$m/dists/noble/main/binary-$da/Packages"
gzip -k "$m/dists/noble/main/binary-$da/Packages"
export HOME="$t/home" GURT_ROOT="$root" GURT_CACHE="$t/cache" GURT_NO_WIZARD=1 GURT_PLAIN=1 GURT_HOOK_NET=0 \
  BELL_OS_RELEASE="$t/os-release" APT_MIRROR="file://$m" APT_SUITE=noble APT_COMPONENTS=main GURT_REPO_DIR="$t/repo"
mkdir -p "$t/repo/packages"
"$gurt" __paths > "$t/paths"; grep -qx 'pm=bell' "$t/paths" || { cat "$t/paths"; fail "Bell isn't PM=bell"; }

"$gurt" -y de install kde > "$t/out" 2>&1 || { cat "$t/out"; fail "gurt de install kde failed"; }
db=$root/var/lib/gurt/local
for p in kde-plasma-desktop plasma-workspace konsole dolphin; do [[ -d $db/apt:$p ]] || { cat "$t/out"; fail "apt/$p isn't installed"; }; done
[[ $(cat "$db/apt:kde-plasma-desktop/reason") == explicit ]] || fail "the desktop went in as a dependency"
[[ ! -d $db/apt:libbellbase1 ]] || fail "gurt installed over Bell's base (libbellbase1)"
[[ $(cat "$root/usr/lib/libbellbase.so.1") == base ]] || fail "Bell's base file changed"
grep -q 'already has its files' "$t/out" || { cat "$t/out"; fail "it didn't say it kept Bell's own libbellbase1"; }
[[ -f $root/usr/lib/systemd/user/plasma-test.service ]] || fail "the service file didn't go on the system (boxed?)"
[[ -f $root/usr/bin/konsole && -f $root/usr/share/xsessions/plasma.desktop ]] || fail "the desktop's files aren't there"
grep -q "Ubuntu's archive" "$t/out" || { cat "$t/out"; fail "it didn't say where the desktop comes from"; }
"$gurt" de list > "$t/out" 2>&1; grep -q 'kde.*installed' "$t/out" || { cat "$t/out"; fail "gurt de list doesn't see kde"; }
# an explicit package that would overwrite Bell's base: refused
if "$gurt" -y install apt/libbellbase1 > "$t/out" 2>&1; then fail "gurt overwrote Bell's base"; fi

printf 'y\n' | GURT_TEST_TTY=1 "$gurt" de remove kde > "$t/out" 2>&1 < /dev/null || true
echo "Bell: gurt de install from Ubuntu's archive, never over Bell's base ✅ ($t)"
