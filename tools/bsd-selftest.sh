#!/usr/bin/env bash
# gurt's BSD side, on Linux (CI's lint job): a pretend FreeBSD / OpenBSD (GURT_OS, a fake pkg / pkg_add on PATH,
# a fake root) where a Linux .deb goes into /compat/linux for FreeBSD's Linux layer, and OpenBSD refuses it.
# the real thing runs in FreeBSD / OpenBSD / NetBSD VMs (tools/bsd-ci.sh)
#   tools/bsd-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
t=$(mktemp -d)
mkdir -p "$t/bin" "$t/root" "$t/deb/usr/bin" "$t/deb/usr/share/applications" "$t/deb/DEBIAN"
for p in pkg pkg_add pkg_info; do
  printf '#!/bin/sh\necho "%s $*" >> "%s/pm.log"\ncase "$1" in info|-e) exit 1 ;; esac\nexit 0\n' "$p" "$t" > "$t/bin/$p"
  chmod 755 "$t/bin/$p"
done
cp "$(type -P true)" "$t/deb/usr/bin/hellolx"   # a real Linux program
printf '[Desktop Entry]\nType=Application\nName=Hello\nExec=/usr/bin/hellolx\n' > "$t/deb/usr/share/applications/hellolx.desktop"
printf 'Package: hellolx\nVersion: 1.0\nArchitecture: %s\nMaintainer: gurt\nDescription: test\n' "$(dpkg --print-architecture)" > "$t/deb/DEBIAN/control"
dpkg-deb -Zxz -b "$t/deb" "$t/hellolx_1.0.deb" >/dev/null
export PATH="$t/bin:$PATH" GURT_BSD_NOGNU=1 GURT_ROOT="$t/root" GURT_CACHE="$t/cache" XDG_CACHE_HOME="$t/xc" GURT_PLAIN=1
fail() { echo "::error::$*"; exit 1; }

# FreeBSD: detected, pkg is the package manager, uname -m says what Linux says
GURT_OS=FreeBSD "$gurt" __paths | tee "$t/paths.txt"
grep -qx 'pm=pkg' "$t/paths.txt" && grep -qx 'bsd=freebsd' "$t/paths.txt" || fail "FreeBSD + pkg weren't detected"
[[ $("$t/xc/gurt/gnubin/uname" -m) == "$(uname -m)" ]] || fail "the uname wrapper broke uname -m"
GURT_OS=OpenBSD "$gurt" __paths > "$t/paths-obsd.txt"; grep -qx "pm=pkg_add" "$t/paths-obsd.txt" || fail "OpenBSD's pkg_add wasn't detected"

# FreeBSD: a Linux package goes into /compat/linux, its command gets a link, its menu entry goes to /usr/local
GURT_OS=FreeBSD GURT_LX_ROOT=/compat/linux "$gurt" -y install "$t/hellolx_1.0.deb"
r=$t/root
[[ -f $r/compat/linux/usr/bin/hellolx ]] || fail "the Linux program isn't in /compat/linux"
[[ -L $r/usr/local/bin/hellolx || -f $r/usr/local/bin/hellolx ]] || fail "no /usr/local/bin link for the Linux program"
grep -qx 'Exec=/usr/local/bin/hellolx' "$r/usr/local/share/applications/hellolx.desktop" || fail "the app menu entry doesn't point at /usr/local/bin"
[[ $(od -An -tu1 -j7 -N1 "$r/compat/linux/usr/bin/hellolx" | tr -d ' ') =~ ^(0|3)$ ]] || fail "the ELF brand isn't Linux's"
[[ ! -e $r/usr/bin/hellolx ]] || fail "the Linux program landed in the BSD's /usr"
GURT_OS=FreeBSD "$gurt" -y remove file/hellolx
[[ ! -e $r/compat/linux/usr/bin/hellolx && ! -e $r/usr/local/bin/hellolx && ! -L $r/usr/local/bin/hellolx ]] || fail "remove left the Linux program behind"

# FreeBSD: a program that wants a newer glibc than the Linux layer has is refused, an older one goes in
mkdir -p "$r/compat/linux/usr/lib64"; echo 'GNU C Library (GNU libc) stable release version 2.34.' > "$r/compat/linux/usr/lib64/libc.so.6"
for v in 2.99 2.17; do
  { head -c 4 "$(type -P true)"; echo "GLIBC_2.2.5 GLIBC_$v"; } > "$t/deb/usr/bin/hellolx"; dpkg-deb -Zxz -b "$t/deb" "$t/hellolx_$v.deb" >/dev/null
done
if GURT_OS=FreeBSD GURT_LX_ROOT=/compat/linux "$gurt" -y install "$t/hellolx_2.99.deb" 2>"$t/err.txt"; then fail "a program for a newer glibc went into /compat/linux"; fi
grep -q 'needs glibc 2.99, and FreeBSD.s Linux layer has 2.34' "$t/err.txt" || { cat "$t/err.txt"; fail "no word about the glibc version"; }
GURT_OS=FreeBSD GURT_LX_ROOT=/compat/linux "$gurt" -y install "$t/hellolx_2.17.deb" >"$t/ok.txt" 2>&1 || { cat "$t/ok.txt"; fail "a program that fits the Linux layer was refused"; }
GURT_OS=FreeBSD "$gurt" -y remove file/hellolx >/dev/null 2>&1

# OpenBSD: no Linux layer, so Linux packages are refused (and nothing is installed)
if GURT_OS=OpenBSD "$gurt" -y install "$t/hellolx_1.0.deb" 2>"$t/err.txt"; then fail "OpenBSD installed a Linux package"; fi
grep -q "can't run those" "$t/err.txt" || { cat "$t/err.txt"; fail "OpenBSD's refusal didn't say why"; }
[[ -z $(find "$r" -name hellolx) ]] || fail "OpenBSD's refusal still left files"

echo "BSD: FreeBSD's Linux layer + OpenBSD's refusal ✅ ($t)"
