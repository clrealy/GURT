#!/usr/bin/env bash
# AUR packages on a Debian that isn't one: a pretend apt (whose apt-cache, like the real one, says "fine" to names only
# other packages mention), a file:// AUR with a Python app in it, a fake root. Arch's names have to become Debian's, and the
# build gets a `python`, whose installs land in /usr, not Debian's /usr/local
#   tools/aur-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
t=$(mktemp -d); bin=$t/bin; log=$t/log
fail() { echo "::error::aur-selftest: $*" >&2; [[ -s $t/out ]] && tail -n 30 "$t/out" >&2; exit 1; }
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME
mkdir -p "$bin" "$t/root" "$t/home" "$t/inst" "$t/repo/packages/x" "$t/aur"; : > "$log"
cp "$(dirname "$gurt")/deps.map" "$t/repo/"; printf 'pkgname = x\npkgver = 1\npkgrel = 1\n' > "$t/repo/packages/x/.gurtinfo"
export HOME="$t/home" GURT_CACHE="$t/cache" GURT_NO_WIZARD=1 GURT_PLAIN=1 GURT_ALLOW_ROOT=1 GURT_ROOT="$t/root" GURT_PM=apt GURT_REPO_DIR="$t/repo" GURT_HOOK_NET=0 \
  AUR_URL="file://$t/aur" T_LOG="$log" T_INST="$t/inst"
cat > "$bin/apt-cache" <<'S'
#!/bin/sh
for n; do :; done
case $1 in
  show) case $n in python3|python3-pip|python3-wheel|python3-wxgtk4.0|ntfs-3g|build-essential|make|git|python3-termcolor) printf 'Package: %s\nVersion: 1\n' "$n" ;; esac ;;   # (others: nothing, and it still works out)
  showpkg) printf 'Package: %s\nReverse Depends: \n  python3-pip,%s\nProvides: \nReverse Provides: \n' "$n" "$n" ;;
esac
S
cat > "$bin/apt-get" <<'S'
#!/bin/sh
echo "apt-get $*" >> "$T_LOG"; op=""
for a; do case $a in install) op=1 ;; -*|*=*) ;; *) [ -z "$op" ] || touch "$T_INST/$a" ;; esac; done
S
cat > "$bin/dpkg-query" <<'S'
#!/bin/sh
for n; do :; done; [ -e "$T_INST/$n" ] && { printf 'install ok installed'; exit 0; }; exit 1
S
printf '#!/bin/sh\nexec "$@"\n' > "$bin/sudo"; printf '#!/bin/sh\nexit 1\n' > "$bin/dpkg"; chmod +x "$bin"/*
# a PATH with everything but `python`, like Debian's
mkdir "$t/path"; for d in /usr/local/bin /usr/bin /bin /usr/sbin /sbin; do for f in "$d"/*; do n=${f##*/}; [[ $n == python || -e $t/path/$n || -L $t/path/$n ]] || ln -s "$f" "$t/path/$n"; done; done
export PATH="$bin:$t/path"
mkdir "$t/w"; cat > "$t/w/PKGBUILD" <<'P'
pkgname=snakeapp
pkgver=1.0
pkgrel=1
pkgdesc="a Python app"
arch=(any)
depends=('ntfsprogs' 'python' 'python-pip>=1' 'python-wxpython' 'python-termcolor')
makedepends=('python-wheel')
build() { python -c 'import sys; open("built", "w").write("ok")'; }
package() {
  install -d "$pkgdir/usr/bin"
  python -c 'import os, sys; print("#!" + sys.executable); print("layout", os.environ.get("DEB_PYTHON_INSTALL_LAYOUT"))' > "$pkgdir/usr/bin/snakeapp"
  cp built "$pkgdir/usr/bin/snakeapp-built"
}
P
printf 'pkgbase = snakeapp\n\tpkgver = 1.0\n\tpkgrel = 1\n\tarch = any\n\tdepends = ntfsprogs\n\tdepends = python\n\tdepends = python-pip>=1\n\tdepends = python-wxpython\n\tdepends = python-termcolor\n\tmakedepends = python-wheel\n\npkgname = snakeapp\n' > "$t/w/.SRCINFO"
( cd "$t/w"; git init -q; git add -A; git -c user.name=t -c user.email=t@t commit -qm x; git clone -q --bare . "$t/aur/snakeapp.git" )
"$gurt" -y install aur/snakeapp > "$t/out" 2>&1 || fail "aur/snakeapp didn't install"
for p in python3-pip python3-wheel python3-wxgtk4.0 python3-termcolor ntfs-3g; do [[ -e $t/inst/$p ]] || { cat "$log" >&2; fail "it didn't ask apt for $p"; }; done
if grep -qE ' (python-[a-z]+|ntfsprogs)( |$)' "$log"; then cat "$log" >&2; fail "it asked apt for an Arch name"; fi
app=$t/root/usr/bin/snakeapp; [[ -s $app-built ]] || fail "the app isn't in"
[[ $(head -1 "$app") =~ ^'#!'.*python3 && $(head -1 "$app") != *gurt-build* ]] || { cat "$app" >&2; fail "it starts with a python that's gone after the build"; }
grep -qx 'layout deb' "$app" || fail "Debian's python would have put it in /usr/local"
rm -rf "${t:?}"
echo "aur/ on Debian: Arch's names become apt's, builds get a python, everything lands in /usr ✅"
