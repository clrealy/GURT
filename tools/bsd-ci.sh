#!/bin/sh
# gurt on a real BSD (CI's FreeBSD / OpenBSD / NetBSD VMs, as root, from the repo's folder):
# GNU's tools + bash from the BSD's packages, then gurt finds its package manager, installs and removes an app,
# FreeBSD runs a Debian program through its Linux layer, OpenBSD / NetBSD refuse Linux packages
#   sh tools/bsd-ci.sh
set -eu
os=$(uname -s)
case $os in
  FreeBSD) pkg install -y bash coreutils gsed gtar gnugrep findutils gawk gmake git curl python3 >/dev/null
           pkg install -y "py$(/usr/local/bin/python3 -c 'import sys; print("%d%d" % sys.version_info[:2])')-pip" >/dev/null ;;   # (py312-pip: whichever python3 is)
  OpenBSD) pkg_add -I bash coreutils gsed gtar-- ggrep findutils gawk gmake git curl python%3 py3-pip >/dev/null ;;
  NetBSD)  export PATH="$PATH:/usr/pkg/bin:/usr/pkg/sbin"
           command -v pkgin >/dev/null || {
             # (the newest quarterly, like install.sh)
             u="https://cdn.NetBSD.org/pub/pkgsrc/packages/NetBSD/$(uname -p)"; r=$(uname -r); v=""
             l=$(ftp -o - "$u/" 2>/dev/null || true)
             for b in "$r" "${r%%.*}.0"; do [ -n "$v" ] || v=$(printf '%s\n' "$l" | grep -oE "${b}_[0-9]{4}Q[0-9]" | sort | tail -n 1); done
             PKG_PATH="$u/${v:-${r%%.*}.0}/All"; export PKG_PATH; echo "pkgsrc: $PKG_PATH"
             pkg_add pkgin; echo "$PKG_PATH" > /usr/pkg/etc/pkgin/repositories.conf; pkgin -y update; }
           pkgin -y install bash coreutils gsed gtar grep findutils gawk gmake git curl python311 py311-pip >/dev/null ;;
esac
export PATH="$PATH:/usr/local/bin:/usr/pkg/bin" GURT_ALLOW_ROOT=1 GURT_PLAIN=1
exec bash -euo pipefail -c '
fail() { echo "::error::$*"; exit 1; }
./gurt version
./gurt __paths | tee /tmp/paths.txt
case $(uname -s) in
  FreeBSD) want=pkg ;; OpenBSD) want=pkg_add ;; NetBSD) want=pkgin ;;
esac
grep -qx "pm=$want" /tmp/paths.txt || fail "gurt didn'"'"'t find $want"
./gurt doctor > /tmp/doctor.txt 2>&1 || true; head -n 30 /tmp/doctor.txt
./gurt info jq
./gurt search jq | sed -n 1,8p   # (not head: it hangs up early, and pipefail makes that a failure)
./gurt update || true

# an app from the BSD'"'"'s own repo, through gurt (it hands it to the package manager)
./gurt -y install jq; jq --version
# a Python app, in its own venv (works everywhere)
./gurt -y install pip/cowsay; cowsay -t "gurt on $(uname -s)"
./gurt -y remove pip/cowsay; hash -r; ! command -v cowsay >/dev/null || fail "pip/cowsay is still there"

if [ "$(uname -s)" = FreeBSD ]; then
  # a Debian program through FreeBSD'"'"'s Linux layer
  ./gurt -y install apt/hello
  [ -e /compat/linux/usr/bin/hello ] || fail "apt/hello isn'"'"'t in /compat/linux"
  /usr/local/bin/hello | tee /tmp/hello.txt; grep -q "Hello, world" /tmp/hello.txt
  ./gurt -y remove apt/hello; [ ! -e /usr/local/bin/hello ] || fail "remove left /usr/local/bin/hello"
else
  if ./gurt -y install apt/hello 2>/tmp/err.txt; then fail "$(uname -s) installed a Linux package"; fi
  grep -q "can'"'"'t run those" /tmp/err.txt
fi
echo "gurt on $(uname -s) ✅"
'
