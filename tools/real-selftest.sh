#!/usr/bin/env bash
# gurt real: what gurt installs is a package your package manager knows. this installs and removes real packages with
# the real package manager, so it only runs where that's fine: CI's containers, or `docker run` (needs root)
#   GURT_REAL_TEST=1 tools/real-selftest.sh [path to gurt]
set -eu   # (no pipefail: grep -q hangs up on whoever is still writing)
shopt -s nullglob
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
[[ ${GURT_REAL_TEST:-} == 1 && $EUID == 0 ]] || { echo "real-selftest: it installs packages for real, so it wants root and GURT_REAL_TEST=1 (in a container), skipping"; exit 0; }
t=$(mktemp -d); chmod 755 "$t"; db=/var/lib/gurt/local
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME
mkdir -p "$t/repo/packages" "$t/home"
export HOME="$t/home" GURT_CACHE="$t/cache" GURT_NO_WIZARD=1 GURT_PLAIN=1 GURT_ALLOW_ROOT=1 GURT_REPO_DIR="$t/repo" GURT_ACHIEVEMENTS=0 GURT_SOUNDS=0
cp "$(dirname "$gurt")/deps.map" "$t/repo/" 2>/dev/null || true
if command -v dpkg-query >/dev/null; then pm=apt; elif command -v apk >/dev/null; then pm=apk; elif command -v pacman >/dev/null; then pm=pacman
elif command -v xbps-query >/dev/null; then pm=xbps; elif command -v rpm >/dev/null; then pm=rpm; else echo "real-selftest: no package manager gurt makes packages for, skipping"; exit 0; fi
fail() { echo "::error::real-selftest ($pm): $*" >&2; [[ -s $t/log ]] && tail -n 30 "$t/log" >&2; exit 1; }
g() { echo "\$ gurt $*" > "$t/log"; "$gurt" -y "$@" >> "$t/log" 2>&1; }
has() { # does the package manager itself have it?
  case $pm in apt) [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null) == installed ]] ;; rpm) rpm -q "$1" >/dev/null 2>&1 ;; pacman) pacman -Q "$1" >/dev/null 2>&1 ;;
    apk) apk info -e "$1" >/dev/null 2>&1 ;; xbps) xbps-query "$1" >/dev/null 2>&1 ;; esac
}
owner() { # file → the package manager says a package owns it
  case $pm in apt) dpkg -S "$1" ;; rpm) rpm -qf "$1" ;; pacman) pacman -Qo "$1" ;; apk) apk info -W "$1" ;; xbps) xbps-query -o "$1" ;; esac 2>/dev/null
}
needs() { # package → what it depends on
  case $pm in apt) dpkg-query -W -f='${Depends}' "$1" ;; rpm) rpm -q --requires "$1" ;; pacman) pacman -Qi "$1" ;; apk) apk info -R "$1" ;; xbps) xbps-query -x "$1" ;; esac 2>/dev/null
}
drop() { # the package manager removes it, gurt isn't asked
  case $pm in apt) dpkg -r "$1" ;; rpm) rpm -e "$1" ;; pacman) pacman -R --noconfirm "$1" ;; apk) apk del "$1" ;; xbps) xbps-remove -y "$1" ;; esac >> "$t/log" 2>&1
}
pack() { # source name version "deps" path=content | path@link-target … → $t/<name>-<version>.gurt (bin/ files are programs)
  local src=$1 n=$2 v=$3 deps=$4 d f; shift 4; d=$(mktemp -d "$t/pack.XXXXXX"); chmod 755 "$d"
  for f; do
    if [[ $f == *@* && $f != *=* ]]; then mkdir -p "$d/$(dirname "${f%%@*}")"; ln -s "${f#*@}" "$d/${f%%@*}"; continue; fi
    mkdir -p "$d/$(dirname "${f%%=*}")"; printf '%s\n' "${f#*=}" > "$d/${f%%=*}"; if [[ $f == *bin/* ]]; then chmod 755 "$d/${f%%=*}"; fi
  done
  ( cd "$d" && find . -mindepth 1 ! -type d | sed 's|^\./||' | LC_ALL=C sort > "$t/f" && find . -mindepth 1 -type d | sed 's|^\./||' | LC_ALL=C sort > "$t/d" )
  mv "$t/f" "$d/.FILES"; mv "$t/d" "$d/.DIRS"
  { printf 'pkgname = %s\npkgver = %s\npkgdesc = the %s of the test\narch = %s\ngurtsource = %s\n' "$n" "$v" "$n" "$(uname -m)" "$src"
    for f in $deps; do echo "depends = $f"; done; } > "$d/.PKGINFO"
  out="$t/${n##*/}-$v.gurt"; ( cd "$d" && [[ ! -e usr/bin/realsuid ]] || chmod 4755 usr/bin/realsuid; cd "$d" && tar --owner=0 --group=0 -czf "$out" .PKGINFO .FILES .DIRS -- [!.]* )
}
say() { printf '#!/bin/sh\necho %s' "$1"; }

# off: like always
pack aur realoff 1.0 "" "usr/bin/realoff=$(say off)"; g add "$out" || fail "a plain install"
has realoff && fail "a package appeared with real packages off"
[[ $(realoff) == off ]] || fail "realoff doesn't run"

g real on || fail "gurt real on"
"$gurt" real | grep -q 'real packages: on' || fail "it isn't on after 'on'"

# an app and a library: both real, the app needs the library, and whatever the distro has of its dependencies
pack aur reallib 2.0 "" "usr/lib/reallib.txt=lib"; g add "$out" || fail "the library didn't install"
pack aur realapp 1:1.0-3 "reallib>=1 tar nothing-has-this" "usr/bin/realapp=$(say one)" usr/share/realapp/old=x "usr/share/real app/with space=y" usr/bin/realsuid=x usr/bin/realabs@/opt/realapp/bin/run usr/bin/realrel@realapp "opt/realapp/bin/run=$(say linked)" "lib/reallibdir/settled=z" opt/realapp/deep/er=o "usr/local/bin/realapp-local=$(say loc)"
opt_was=$([[ -d /opt ]] && echo yes || echo no)
g add "$out" || fail "the app didn't install"
grep -q "didn't take it" "$t/log" && fail "the package manager didn't take it"
has realapp && has reallib || fail "the package manager doesn't know them"
[[ $(realapp) == one ]] || fail "realapp doesn't run"
[[ -L /usr/bin/realabs && $(realabs) == linked && $(realrel) == one ]] || fail "links came out wrong: $(ls -l /usr/bin/realabs /usr/bin/realrel)"
owner /usr/bin/realapp | grep -q realapp || fail "/usr/bin/realapp isn't the package's"
[[ $(stat -c %a /usr/bin/realsuid) == 4755 && $(stat -c %u:%g /usr/bin/realsuid) == 0:0 ]] || fail "modes and owners got lost: $(stat -c '%a %u:%g' /usr/bin/realsuid)"
[[ -f "/usr/share/real app/with space" && -f /lib/reallibdir/settled ]] || fail "files are missing"
[[ ! -L /usr/lib && -d /usr/bin ]] || fail "the system's own folders changed"
needs realapp | grep -q reallib || fail "it doesn't depend on reallib: $(needs realapp)"
needs realapp | grep -q nothing-has-this && fail "it depends on something nobody has"
if [[ $pm != apk ]]; then needs realapp | grep -qw tar || fail "it doesn't depend on the distro's tar: $(needs realapp)"; fi
grep -qx 'real = realapp' "$db/aur:realapp/info" || fail "gurt's db doesn't say it's real"

# a newer one: files it dropped go, and it's still one package
pack aur realapp 1:1.1-1 "reallib" "usr/bin/realapp=$(say two)" "usr/local/bin/realapp-local=$(say loc)"; g add "$out" || fail "the update"
[[ $(realapp) == two && ! -e /usr/share/realapp/old && ! -e /usr/bin/realsuid ]] || fail "the update didn't replace the old one"
has realapp || fail "the update lost the package"; [[ -d $db/aur:realapp ]] || fail "the update made gurt forget it"
# and back down
g rollback realapp || fail "rollback"; [[ $(realapp) == one ]] || fail "rollback didn't bring the old one back"

# the library can't go while the app needs it, whoever you ask
g remove reallib && fail "gurt removed a library realapp needs"
if [[ $pm != apk ]]; then drop reallib && fail "$pm removed a library realapp needs"; fi   # (apk takes both out)
has reallib || g add "$t/reallib-2.0.gurt"

# removed with the package manager: gurt forgets it, folders and all. shared folders stay
drop realapp || fail "$pm couldn't remove it"
[[ ! -e /usr/bin/realapp && ! -e /usr/share/realapp && ! -e /opt/realapp && ! -e "/usr/share/real app" ]] || fail "$pm left things behind: $(ls -d /usr/share/realapp /opt/realapp 2>/dev/null)"
[[ ! -d $db/aur:realapp ]] || fail "gurt still thinks realapp is installed"
[[ -d /usr/local/bin ]] || fail "/usr/local/bin went with it"
if [[ $opt_was == yes ]]; then [[ -d /opt ]] || fail "/opt went with it"; fi
"$gurt" list | grep -q realapp && fail "gurt list still has it"
# removed with gurt
g remove reallib || fail "gurt remove"
has reallib && fail "gurt removed it, $pm still has it"
[[ ! -e /usr/lib/reallib.txt && ! -d $db/aur:reallib ]] || fail "gurt remove left things behind"
# and it comes back under the same name
g add "$t/reallib-2.0.gurt" || fail "installing it again"; has reallib || fail "it came back under another name: $("$gurt" real)"
g remove reallib || fail "removing it again"

# a name your distro already uses stays your distro's, and odd names get cleaned up
taken=bash; has bash || taken=xbps   # (a Void with no bash package)
pack aur "$taken" 9.9 "" usr/share/notyours/x=1; g add "$out" || fail "an app called $taken"
has "gurt-$taken" || fail "it isn't gurt-$taken"; [[ $(bash -c 'echo ok') == ok ]] || fail "bash!?"
g remove "aur/$taken" || fail "removing the app called $taken"; has "$taken" && bash -c : || fail "it took the real $taken"
# an app gurt unpacked itself: gurt remove takes its files too (xbps-query -o says yes to everything)
g real off; pack aur realplain 1.0 "" usr/share/realplain/x=1; g add "$out" && g remove realplain || fail "a plain app, in and out"
[[ ! -e /usr/share/realplain ]] || fail "gurt left the plain app's files"; g real on
pack npm Real_Tool 1.0+x "" "usr/bin/real-tool=$(say npm)"; g add "$out" || fail "an odd name"; has real-tool || fail "an odd name didn't become real-tool"

# the ones from before: gurt real all. what was only pulled in by something else gets a gurt- name
echo dep > "$db/aur:realoff/reason"; g real all || fail "gurt real all"
has gurt-realoff || fail "gurt real all didn't make realoff real"; [[ $(realoff) == off && $(cat "$db/aur:realoff/reason") == dep ]] || fail "gurt real all broke realoff"

# off again: new ones are plain, the real ones stay real through an update
g real off || fail "gurt real off"
pack npm Real_Tool 1.1 "" "usr/bin/real-tool=$(say npm2)"; g add "$out" || fail "an update with it off"
has real-tool && [[ $(real-tool) == npm2 ]] || fail "it stopped being a package"

# your distro starts shipping its own real-tool: it's the distro's from then on
real=$(grep -m1 '^real_ver' "$db/npm:Real_Tool/info")
case $pm in
  apt) sed -i '/^Package: real-tool$/,/^$/s/^Version: .*/Version: 7.0-1/' /var/lib/dpkg/status ;;
  pacman) d=$(echo /var/lib/pacman/local/real-tool-*); sed -i '/^%VERSION%$/{n;s/.*/7.0-1/}' "$d/desc"; mv "$d" /var/lib/pacman/local/real-tool-7.0-1 ;;
  *) sed -i 's/^real_ver = .*/real_ver = 0.0-0/' "$db/npm:Real_Tool/info" ;;
esac
g remove npm/Real_Tool && fail "gurt removed the distro's own real-tool"
grep -q "own package now" "$t/log" || fail "gurt didn't say it's the distro's now (it had: $real)"
[[ -x /usr/bin/real-tool && ! -d $db/npm:Real_Tool ]] || fail "gurt touched the distro's real-tool"
drop real-tool || fail "cleaning up"
g autoremove || fail "gurt autoremove"; has gurt-realoff && fail "gurt autoremove left the leftover dependency"
[[ ! -e /usr/bin/realoff ]] || fail "autoremove left its files"

# zypper: an .rpm signed by a key it doesn't know, while PackageKit sits on its lock
if command -v zypper >/dev/null && command -v gpg >/dev/null; then
  pack aur lockedout 1.0 "" "usr/bin/lockedout=$(say in)"
  ( cd "$t" && g convert "$out" rpm ) || fail "gurt convert to .rpm"
  mkdir "$t/bin"; cp "$(type -P sleep)" "$t/bin/packagekitd"; "$t/bin/packagekitd" 300 & pk=$!
  printf '#!/bin/sh\n[ "$1 $2" = "stop packagekit.service" ] && kill %s\n' "$pk" > "$t/bin/systemctl"; chmod 755 "$t/bin/systemctl"
  echo "$pk" > /run/zypp.pid
  f=("$t"/lockedout*.rpm); PATH="$t/bin:$PATH" g install "${f[0]}" || fail "gurt couldn't install an .rpm with zypper locked"
  grep -q 'asking it to let go' "$t/log" || fail "gurt didn't ask PackageKit to leave"
  has lockedout && [[ $(lockedout) == in ]] || fail "the .rpm isn't in"
  drop lockedout; rm -f /run/zypp.pid
fi

echo "real-selftest ok: gurt's apps are real $pm packages"
