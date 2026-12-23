#!/usr/bin/env bash
# a fresh Bell, for real: a bare root with only GURT's released base (sys/) and basic tools (bell/) on disk, in no
# package gurt knows about, plus curl, git and gpgv that "came with it" (this machine's, with their libraries). then
# gurt runs in there against the real Bell repo, Arch and the AUR, the way `bell rebuild` does. needs root + the internet
#   tools/bell-fresh.sh <new dir> [command…]     (each command runs in there with bash; none: only makes it)
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); r=$1; shift; a=$(uname -m)
(( EUID == 0 )) || { echo "bell-fresh: needs root (chroot)"; exit 1; }
[[ ! -e $r ]] || { echo "bell-fresh: $r is there already"; exit 1; }
rel=https://github.com/clrealy/GURT/releases/download; dl=$(mktemp -d); trap 'rm -rf "${dl:?}"' EXIT
mkdir -p "$r"/{usr/bin,usr/lib,usr/lib64,usr/local/bin,tmp,dev,etc/ssl/certs,root,proc,var/lib,opt/came/lib}; r=$(cd "$r" && pwd)
chmod 1777 "$r/tmp"
get() { curl -fsSL --retry 3 -o "$dl/${1##*/}" "$1"; }
for s in glibc bash coreutils util-linux; do
  v=$(GURT_SRC=sys "$here/gurt" srcinfo "$here/sys/$s" | sed -n 's/^pkgver = //p;s/^pkgrel = //p' | paste -sd-); f=$s-$v-$a.gurt
  get "$rel/sys-$s-$v/$f"; get "$rel/sys-$s-$v/$f.sig"
  gpgv --keyring "$here/sys/release-key.gpg" "$dl/$f.sig" "$dl/$f" 2>/dev/null || { echo "::error::$f isn't signed by GURT"; exit 1; }
  tar -xzf "$dl/$f" -C "$r" usr
done
get "$rel/bell-repo/bell-$a.tsv"
for p in sed grep gawk tar gzip findutils pcre2 readline ncurses gmp mpfr xz zstd bzip2 zlib lz4 diffutils; do
  u=$(awk -F'\t' -v p="$p" '$1 == p { print $3 }' "$dl/bell-$a.tsv"); get "$u"; tar -xzf "$dl/${u##*/}" -C "$r" usr
done
for l in bin lib lib64; do ln -s "usr/$l" "$r/$l"; done; ln -s usr/bin "$r/sbin"; [[ -e $r/usr/bin/sh ]] || ln -s bash "$r/usr/bin/sh"
printf 'NAME="Bell"\nID=bell\nPRETTY_NAME="Bell Linux"\n' > "$r/etc/os-release"
echo 'root:x:0:0:root:/root:/bin/bash' > "$r/etc/passwd"; echo 'root:x:0:' > "$r/etc/group"
cat /etc/ssl/certs/ca-certificates.crt "${BELL_FRESH_CA:-/dev/null}" > "$r/etc/ssl/certs/ca-certificates.crt"; cp -L /etc/resolv.conf /etc/hosts "$r/etc/"
c=$r/opt/came; cp /usr/bin/{curl,git,gpgv} "$c/"; cp -rL /usr/lib/git-core "$c/git-core"
ldd "$c/curl" "$c/git" "$c/gpgv" "$c/git-core/git-remote-https" | awk '$3 ~ /^\// { print $3 }' | grep -vE '/(libc|libm|libpthread|libdl|librt|libresolv)\.so' | sort -u | xargs -I{} cp -L {} "$c/lib/"
for b in curl git gpgv; do
  printf '#!/bin/bash\nLD_LIBRARY_PATH=/opt/came/lib GIT_EXEC_PATH=/opt/came/git-core exec /opt/came/%s "$@"\n' "$b" > "$r/usr/bin/$b"; chmod 755 "$r/usr/bin/$b"; done
mkdir "$r/repo"; (cd "$here" && git ls-files -z | grep -zv '^site/\|^app/' | tar --null -T - -cf -) | tar -xf - -C "$r/repo"
install -m755 "$here/gurt" "$r/usr/local/bin/gurt"
for cmd; do
  echo "🔔 $cmd"
  # shellcheck disable=SC2016
  R=$r CMD=$cmd unshare -m bash -c 'mount --make-rprivate /; mount -t proc proc "$R/proc"; mount --rbind /dev "$R/dev"
    exec chroot "$R" /usr/bin/env -i HOME=/root PATH=/usr/local/bin:/usr/bin TERM=dumb LANG=C ${HTTPS_PROXY:+HTTPS_PROXY="$HTTPS_PROXY"} \
      SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt CURL_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt GIT_SSL_CAINFO=/etc/ssl/certs/ca-certificates.crt \
      GURT_REPO_DIR=/repo GURT_PLAIN=1 bash -c "$CMD"' </dev/null || { echo "::error::a fresh Bell: $cmd"; exit 1; }
done
