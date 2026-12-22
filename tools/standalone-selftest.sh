#!/usr/bin/env bash
# gurt standalone, on any Linux with dpkg-deb: a pretend Debian (file://, real .debs), and apt / dpkg / dnf / pacman … on
# PATH as traps: gurt touching one of them fails the test. an app, its libraries, gurt's own bubblewrap and a recipe's
# deps all have to come from the pretend Debian, unpacked by gurt itself
#   tools/standalone-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
command -v dpkg-deb >/dev/null || { echo "standalone-selftest: needs dpkg-deb, skipping"; exit 0; }
t=$(mktemp -d); m=$t/mirror; root=$t/root; bin=$t/bin
fail() { echo "::error::standalone-selftest: $*" >&2; exit 1; }
da=$(dpkg --print-architecture 2>/dev/null || echo amd64)
mkdir -p "$m/pool" "$m/dists/stable/main/binary-$da" "$root/etc" "$bin" "$t/home" "$t/repo/packages/needslib" "$t/out"
deb() { # name depends files… (path=content; bin files get +x)
  local n=$1 dep=$2 d="$t/build/$1" f; shift 2; mkdir -p "$d/DEBIAN"
  printf 'Package: %s\nVersion: 1.0-1\nArchitecture: %s\nMaintainer: t <t@t>\nDescription: test %s\n' "$n" "$da" "$n" > "$d/DEBIAN/control"
  [[ -n $dep ]] && printf 'Depends: %s\n' "$dep" >> "$d/DEBIAN/control"
  for f; do mkdir -p "$d/$(dirname "${f%%=*}")"; printf '%s\n' "${f#*=}" > "$d/${f%%=*}"; [[ $f == *bin/* ]] && chmod 755 "$d/${f%%=*}"; done
  dpkg-deb -Zxz --root-owner-group -b "$d" "$m/pool/${n}_1.0-1_$da.deb" >/dev/null
}
for p in dash coreutils sed grep libc-bin fonts-dejavu-core ca-certificates; do deb "$p" "" "usr/share/$p/x=x"; done
deb bubblewrap "libcap-test" 'usr/bin/bwrap=#!/bin/sh
echo "own bwrap $*" >> "$T_LOG"'
deb libcap-test "" usr/lib/libcap-test.so.1=lib
deb coolapp "libcool1, libdeep2 | libother" 'usr/bin/coolapp=#!/bin/sh' usr/share/applications/coolapp.desktop=$'[Desktop Entry]\nName=Cool\nExec=/usr/bin/coolapp %U'
deb libcool1 "libdeep2" usr/lib/libcool.so.1=cool
deb libdeep2 "emptymeta, lockedfile" usr/lib/libdeep.so.2=deep
# a package that brings the languages, where gurt keeps an empty stand-in
deb langs "" usr/lib/locale/locale-archive=every-language
deb systemd-libs "" usr/lib/libsystemd.so.0=lib   # only a library: fine in a Pond (Fedora's coreutils needs it)
deb emptymeta "libcap-test, langs, systemd-libs"   # no files at all, only dependencies (like Fedora's fedora-release)
# a file its owner can't read (Fedora's setup: etc/shadow, mode 000). dpkg-deb can't make one as a normal user, so by hand
deb lockedfile "" etc/locked=secret
( cd "$t/build/lockedfile" && tar --owner=0 --group=0 -cf "$t/data.tar" --no-recursion ./etc && tar --owner=0 --group=0 --mode=000 -rf "$t/data.tar" ./etc/locked &&
  tar --owner=0 --group=0 -czf "$t/control.tar.gz" -C DEBIAN ./control ) && gzip -f "$t/data.tar" && echo 2.0 > "$t/debian-binary" && echo sig > "$t/_gpgorigin"   # (signed, like GURT's own .deb)
{ printf '!<arch>\n'
  for f in debian-binary control.tar.gz data.tar.gz _gpgorigin; do s=$(stat -c %s "$t/$f")
    printf '%-16s%-12s%-6s%-6s%-8s%-10s`\n' "$f" 0 0 0 100644 "$s"; cat "$t/$f"; (( s % 2 )) && printf '\n'; done; true
} > "$m/pool/lockedfile_1.0-1_$da.deb"
deb xz-utils "" 'usr/bin/xz=#!/bin/sh'
( cd "$m" && for f in pool/*.deb; do dpkg-deb -f "$f"; printf 'Filename: %s\nSize: %s\nSHA256: %s\n\n' "$f" "$(stat -c %s "$f")" "$(sha256sum "$f" | cut -d' ' -f1)"; done ) > "$m/dists/stable/main/binary-$da/Packages"
gzip -kf "$m/dists/stable/main/binary-$da/Packages"
# a PATH with the basics only (no bwrap, no ar), and every package manager as a trap
for c in bash sh env cat cp mv rm ln ls mkdir rmdir mktemp chmod chown touch head tail cut tr sort uniq comm wc tee dd stat date id uname basename dirname readlink \
         sha256sum sha1sum cksum b2sum sed grep awk gawk mawk find xargs tar gzip xz curl od printf expr seq true false sleep install du df nproc tty stty ldd; do
  p=$(type -aP "$c" | tail -n1) && [[ -n $p ]] && ln -sf "$p" "$bin/$c"
done
front=$(dirname "$(type -P rm)"); case $front in /bin|/usr/bin|/usr/local/bin) front="" ;; esac   # a wrapper guarding rm stays in front
for c in apt apt-get apt-cache dpkg dpkg-query dnf yum rpm pacman zypper apk xbps-install eopkg emerge; do
  printf '#!/bin/sh\necho "%s $*" >> "$T_TRAP"\nexit 1\n' "$c" > "$bin/$c"; chmod +x "$bin/$c"
done
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME   # (GitHub's runners set one: these users are pretend)
export HOME="$t/home" GURT_CACHE="$t/cache" GURT_NO_WIZARD=1 GURT_PLAIN=1 GURT_HOOK_NET=0 GURT_ROOT="$root" GURT_REPO_DIR="$t/repo" T_LOG=$t/log T_TRAP=$t/trap \
  APT_MIRROR="file://$m" APT_SUITE=stable APT_COMPONENTS=main GURT_PM=apt PATH="${front:+$front:}$bin"
: > "$T_LOG"; : > "$T_TRAP"
"$gurt" standalone on > "$t/out/on" 2>&1 || { cat "$t/out/on"; fail "gurt standalone on failed"; }
"$gurt" standalone > "$t/out/st" 2>&1; grep -q 'standalone: on' "$t/out/st" || { cat "$t/out/st"; fail "it isn't on after 'on'"; }
"$gurt" -y install apt/coolapp > "$t/out/i" 2>&1 || { cat "$t/out/i"; fail "apt/coolapp didn't install"; }
pond=$root/var/lib/pond/apt; db=$pond/var/lib/gurt/local
for p in coolapp libcool1 libdeep2 bubblewrap libcap-test emptymeta lockedfile langs systemd-libs; do [[ -d $db/apt:$p ]] || { cat "$t/out/i"; fail "$p isn't in the Pond"; }; done
[[ $(cat "$pond/usr/lib/libcool.so.1") == cool && ! -e $root/usr/lib/libcool.so.1 ]] || fail "the libraries aren't in the Pond (or landed on the system)"
[[ $(cat "$pond/etc/locked") == secret && $(stat -c %a "$pond/etc/locked") == 400 ]] || { ls -l "$pond/etc"; fail "the file nobody can read didn't make it (for its owner only)"; }
[[ -s $T_TRAP ]] && { cat "$T_TRAP"; fail "gurt asked your package manager for something ^"; }
[[ -x $root/usr/local/bin/coolapp && -f $root/usr/local/share/applications/coolapp.desktop ]] || { cat "$t/out/i"; fail "no command / menu entry for coolapp"; }
[[ -x $root/var/lib/pond/.own/bin/bwrap ]] || fail "gurt's own bubblewrap has no launcher"
: > "$T_LOG"; "$root/usr/local/bin/coolapp" hi > "$t/out/run" 2>&1 || { cat "$t/out/run"; fail "coolapp didn't start"; }
grep -q 'own bwrap .*/usr/bin/coolapp hi' "$T_LOG" || { cat "$T_LOG"; fail "coolapp didn't run through gurt's own bubblewrap"; }
"$gurt" -y remove apt/coolapp > "$t/out/r" 2>&1 || { cat "$t/out/r"; fail "remove failed"; }
[[ ! -e $root/usr/local/bin/coolapp && ! -d $db/apt:libcool1 && ! -d $db/apt:libdeep2 && -d $db/apt:bubblewrap ]] || { ls "$db"; fail "remove left the app's libraries (or took gurt's own tools)"; }
if "$gurt" -y install obs/home:x/y > "$t/out/o" 2>&1; then fail "obs/ went through the package manager"; fi
"$gurt" -y --no-system upgrade > "$t/out/u" 2>&1 || true
[[ -s $T_TRAP ]] && { cat "$T_TRAP"; fail "gurt used your package manager for remove / obs / upgrade ^"; }
# no package list = no Pond that counts as ready
if APT_MIRROR="file://$t/nowhere" GURT_CACHE="$t/cache2" GURT_POND_DIR="$t/pond2" "$gurt" -y install apt/coolapp > "$t/out/off" 2>&1; then fail "installed with no package list"; fi
[[ ! -e $t/pond2/apt/.seeded ]] || fail "an empty Pond counts as ready"
# off, and by itself with no package manager
"$gurt" standalone off > /dev/null 2>&1; "$gurt" standalone > "$t/out/st" 2>&1; grep -q 'standalone: off' "$t/out/st" || fail "it isn't off after 'off'"
HOME="$t/home2" GURT_PM=none "$gurt" standalone > "$t/out/st" 2>&1; grep -q 'on (no package manager here' "$t/out/st" || { cat "$t/out/st"; fail "it isn't on by itself with no package manager"; }
# gurt never replaces a folder of yours it can't update (no git here): your work in it stays
mkdir -p "$t/mine/packages"; echo precious > "$t/mine/work.txt"
GURT_REPO_DIR="$t/mine" "$gurt" sync > "$t/out/mine" 2>&1 || true
[[ $(cat "$t/mine/work.txt" 2>/dev/null) == precious ]] || fail "gurt sync replaced a folder it didn't make"
grep -q "is your own folder" "$t/out/mine" || { cat "$t/out/mine"; fail "it didn't say it left your folder alone"; }
echo "standalone: the app, its libraries and gurt's own tools without asking a package manager once, by itself when there's none ✅ ($t)"
