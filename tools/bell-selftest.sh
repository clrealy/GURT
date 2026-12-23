#!/usr/bin/env bash
# gurt on Bell (its own distro: gurt is the package manager, Bell's repo is GURT-hosted + signed), on any Linux:
# a pretend Bell (os-release ID=bell, a GURT_ROOT with base-system files no package knows about) and a pretend
# Bell repo (file://, .gurt packages built from bell/-style recipes, package lists signed with a throwaway key).
# gurt install bell/…, gurt de install kde / remove, signature + checksum refusals, end to end.
#   tools/bell-selftest.sh [path to gurt]
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
gurt=${1:-$here/gurt}
command -v gpg >/dev/null && command -v gpgv >/dev/null || { echo "bell-selftest: needs gpg + gpgv, skipping"; exit 0; }
t=$(mktemp -d); root=$t/root; repo=$t/repo; pool=$t/pool
fail() { echo "::error::bell-selftest: $*" >&2; exit 1; }
arch=$(uname -m)
mkdir -p "$root/usr/lib" "$t/home" "$repo" "$pool" "$t/recipes" "$t/gurtrepo/packages" "$t/out"
printf 'NAME="Bell"\nID=bell\nPRETTY_NAME="Bell"\n' > "$t/os-release"
echo base > "$root/usr/lib/libbellbase.so.1"   # Bell's base system: on disk, in no package

# a throwaway signing key stands in for GURT's release key
export GNUPGHOME=$t/gnupg; mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --passphrase '' --quick-gen-key 'bell-selftest' ed25519 sign never 2>/dev/null
gpg --batch --quiet --export > "$t/key.gpg"

recipe() { # name ver arch "deps" "provides" files… (path=content)
  local n=$1 v=$2 a=$3 dep=$4 prov=$5 d="$t/recipes/$1-$2" f i=0 src=() sums=() inst=""; shift 5
  rm -rf "$d"; mkdir -p "$d"
  for f; do
    i=$((i + 1)); printf '%s\n' "${f#*=}" > "$d/f$i"
    src+=("f$i"); sums+=("$(sha256sum "$d/f$i" | cut -d' ' -f1)")
    inst+="  install -Dm644 \"\$srcdir/f$i\" \"\$pkgdir/${f%%=*}\""$'\n'
  done
  cat > "$d/GURTBUILD" <<R
pkgname=$n
pkgver=$v
pkgrel=1
pkgdesc="test $n"
arch=($a)
url=https://gurtproject.org
license=(MIT)
depends=($dep)
provides=($prov)
source=(${src[*]})
sha256sums=(${sums[*]})
package() {
$inst}
R
  GURT_ALLOW_ROOT=1 GURT_SRC=bell "$gurt" build "$d" "$pool" > "$t/build.log" 2>&1 || { cat "$t/build.log"; fail "couldn't build $n"; }
}
recipe libbellbase1 1 "x86_64 aarch64" "" "" usr/lib/libbellbase.so.1=base        # Bell already has it: kept
recipe plasma-workspace 6.0 "x86_64 aarch64" "libbellbase1 sys/glibc" "" usr/bin/startplasma-x11=plasma \
  usr/share/xsessions/plasma.desktop=session usr/lib/systemd/user/plasma-test.service=unit
recipe plasma-desktop 6.0 any "plasma-workspace" "" usr/share/doc/plasma-desktop/README=meta
recipe konsole 24.0 "x86_64 aarch64" "" "terminal-emulator" usr/bin/konsole=konsole
recipe sed 4 "x86_64 aarch64" "" "" usr/bin/sed=bell-sed usr/bin/sedextra=extra   # a basic tool every system has its own of
recipe dolphin 24.0 "x86_64 aarch64" "" "" usr/bin/dolphin=dolphin
recipe sddm 0.21 "x86_64 aarch64" "" "" usr/bin/sddm=sddm
recipe bell-wallpapers 1 any "" "" usr/share/wallpapers/bell/bell.png=png
recipe libfoo 1.2 "x86_64 aarch64" "" "" usr/lib/libfoo.so.1=foo-from-bell       # Debian's libfoo1 is this one on Bell
grep -qx 'gurtsource = bell' <(tar -xzOf "$pool/konsole-24.0-1-$arch.gurt" .PKGINFO) || fail "a bell/ build isn't gurtsource = bell"
lists() {
  rm -f "$repo"/*
  for a in "$arch" any; do
    for f in "$pool"/*-"$a".gurt; do "$here/tools/bell-row.sh" "$f" "file://$pool"; done > "$repo/bell-$a.tsv"
    gpg --batch --quiet --yes --detach-sign -o "$repo/bell-$a.tsv.sig" "$repo/bell-$a.tsv"
  done
}
lists
grep -qP '^konsole\t24.0-1\tfile://.*\tsha256:[0-9a-f]{64}\t\ttest konsole\tterminal-emulator$' "$repo/bell-$arch.tsv" ||
  { cat "$repo/bell-$arch.tsv"; fail "bell-row.sh wrote a bad row"; }

unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME   # (GitHub's runners set one: these users are pretend)
export HOME="$t/home" GURT_CACHE="$t/cache" GURT_NO_WIZARD=1 GURT_PLAIN=1 GURT_HOOK_NET=0 BELL_OS_RELEASE="$t/os-release" \
  GURT_REPO_DIR="$t/gurtrepo" GURT_ROOT="$root" BELL_REPO="file://$repo" BELL_KEYRING="$t/key.gpg"
"$gurt" __paths > "$t/paths"; grep -qx 'pm=bell' "$t/paths" || { cat "$t/paths"; fail "Bell isn't PM=bell"; }
"$gurt" sync bell > "$t/out/sync" 2>&1 || { cat "$t/out/sync"; fail "gurt sync bell failed"; }
grep -qi 'debian\|ubuntu' "$t/out/sync" && { cat "$t/out/sync"; fail "Bell's sync mentions another distro"; }
db=$root/var/lib/gurt/local

# a name something provides
"$gurt" -y install bell/terminal-emulator > "$t/out/prov" 2>&1 || { cat "$t/out/prov"; fail "bell/terminal-emulator (konsole provides it) failed"; }
[[ -d $db/bell:konsole && $(cat "$root/usr/bin/konsole") == konsole ]] || fail "konsole didn't come in for terminal-emulator"

"$gurt" -y de install kde > "$t/out/de" 2>&1 || { cat "$t/out/de"; fail "gurt de install kde failed"; }
for p in plasma-desktop plasma-workspace konsole dolphin; do [[ -d $db/bell:$p ]] || { cat "$t/out/de"; fail "bell/$p isn't installed"; }; done
[[ $(cat "$db/bell:plasma-desktop/reason") == explicit ]] || fail "the desktop went in as a dependency"
[[ ! -d $db/bell:libbellbase1 ]] || fail "gurt installed over Bell's base (libbellbase1)"
[[ $(cat "$root/usr/lib/libbellbase.so.1") == base ]] || fail "Bell's base file changed"
grep -q 'already has its files' "$t/out/de" || { cat "$t/out/de"; fail "it didn't say it kept Bell's own libbellbase1"; }
[[ -f $root/usr/lib/systemd/user/plasma-test.service ]] || fail "the service file didn't go on the system (boxed?)"
[[ -f $root/usr/share/xsessions/plasma.desktop ]] || fail "the desktop's session file isn't there"
grep -q "Bell's repo" "$t/out/de" || { cat "$t/out/de"; fail "it didn't say where the desktop comes from"; }
grep -qi 'debian\|ubuntu\|apt/' "$t/out/de" && { cat "$t/out/de"; fail "gurt said another distro on Bell"; }
"$gurt" de list > "$t/out/list" 2>&1; grep -q 'kde.*installed' "$t/out/list" || { cat "$t/out/list"; fail "gurt de list doesn't see kde"; }
if "$gurt" -y install bell/libbellbase1 > "$t/out/base" 2>&1; then fail "gurt overwrote Bell's base"; fi

# an update in the repo: gurt upgrade takes it
recipe konsole 24.1 "x86_64 aarch64" "" "terminal-emulator" usr/bin/konsole=konsole-new; rm -f "$pool/konsole-24.0-1-"*; lists
"$gurt" sync bell >/dev/null 2>&1
"$gurt" -y install bell/konsole > "$t/out/up" 2>&1 || { cat "$t/out/up"; fail "konsole 24.1 didn't install"; }
[[ $(cat "$root/usr/bin/konsole") == konsole-new ]] || { cat "$t/out/up"; fail "konsole didn't update to 24.1"; }

# a package that doesn't match the signed list: refused
cp "$pool/bell-wallpapers-1-1-any.gurt" "$t/wp.bak"; echo junk >> "$pool/bell-wallpapers-1-1-any.gurt"
if "$gurt" -y install bell/bell-wallpapers > "$t/out/bad" 2>&1; then fail "a package that doesn't match the signed list went in"; fi
grep -q "doesn't match Bell's signed package list" "$t/out/bad" || { cat "$t/out/bad"; fail "no checksum refusal"; }
[[ ! -d $db/bell:bell-wallpapers ]] || fail "the wallpapers got installed anyway"
cp "$t/wp.bak" "$pool/bell-wallpapers-1-1-any.gurt"
# a package list that isn't signed by the key: refused
echo "evil	1-1	file:///x	sha256:00	" >> "$repo/bell-$arch.tsv"
if "$gurt" sync bell > "$t/out/sig" 2>&1; then cat "$t/out/sig"; fail "a tampered package list passed"; fi
grep -q 'failed its signature check' "$t/out/sig" || { cat "$t/out/sig"; fail "no signature refusal"; }
rm "$repo/bell-$arch.tsv.sig"
if "$gurt" sync bell > "$t/out/sig" 2>&1; then fail "an unsigned package list passed"; fi
lists; "$gurt" sync bell >/dev/null 2>&1 || fail "sync after re-signing failed"
# an arch with nothing built yet has no list at all (GitHub won't take an empty file): the any list still works
rm -f "$repo/bell-$arch.tsv" "$repo/bell-$arch.tsv.sig"
"$gurt" sync bell > "$t/out/noarch" 2>&1 || { cat "$t/out/noarch"; fail "sync failed with only Bell's any list"; }
rm -f "$repo/bell-any.tsv" "$repo/bell-any.tsv.sig"
if "$gurt" sync bell > "$t/out/none" 2>&1; then fail "sync passed with no package lists at all"; fi
grep -q 'has no package lists' "$t/out/none" || { cat "$t/out/none"; fail "no 'has no package lists'"; }
lists; "$gurt" sync bell >/dev/null 2>&1 || fail "sync after putting the lists back failed"

# an AUR package whose download is signed: the key comes with it (keys/pgp), a bad signature always stops it, and with
# no key to be found the recipe's checksum decides (keyservers: not reachable from here)
if command -v python3 >/dev/null; then
  w=$t/www; mkdir -p "$w"; tar -czf "$w/duck-1.tar.gz" -C /etc hostname; gpg --batch --quiet --yes --armor --detach-sign -o "$w/duck-1.tar.gz.asc" "$w/duck-1.tar.gz"
  python3 -c 'import http.server, functools, sys
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[1]))
open(sys.argv[2], "w").write(str(s.server_port)); s.serve_forever()' "$w" "$t/port" 2>/dev/null & web=$!
  for _ in $(seq 50); do [[ -s $t/port ]] && break; sleep 0.1; done; url="http://127.0.0.1:$(cat "$t/port")"
  fpr=$(gpg --batch --with-colons --list-keys | awk -F: '$1 == "fpr" { print $10; exit }')
  aurpkg() { # sha256 → a PKGBUILD in $t/aurpkg
    rm -rf "$t/aurpkg" "$GURT_CACHE/sources/duck"; mkdir -p "$t/aurpkg/keys/pgp"; gpg --batch --quiet --armor --export > "$t/aurpkg/keys/pgp/$fpr.asc"
    printf '%s\n' pkgname=duck pkgver=1 pkgrel=1 'arch=(any)' "source=($url/duck-1.tar.gz $url/duck-1.tar.gz.asc)" "sha256sums=($1 SKIP)" "validpgpkeys=($fpr)" 'package() { mkdir -p "$pkgdir/usr/share/duck"; cp "$srcdir"/duck-1.tar.gz "$pkgdir/usr/share/duck/"; }' > "$t/aurpkg/PKGBUILD"; }
  aurbuild() { no_proxy=127.0.0.1 https_proxy=http://127.0.0.1:1 HTTPS_PROXY=http://127.0.0.1:1 GURT_ALLOW_ROOT=1 GURT_SRC=aur timeout 30 "$gurt" build "$t/aurpkg" "$t/aurout" > "$t/out/aur" 2>&1 < <(sleep 31); }   # (nothing may wait for you to type)
  good=$(sha256sum "$w/duck-1.tar.gz" | cut -d' ' -f1)
  aurpkg "$good"; aurbuild && grep -q "signature ok" "$t/out/aur" || { cat "$t/out/aur"; fail "a signed AUR download, with its key in keys/pgp"; }
  aurpkg "$good"; rm -r "$t/aurpkg/keys"; aurbuild && grep -q "going by its checksums" "$t/out/aur" || { cat "$t/out/aur"; fail "no key to be found, but the checksum matches"; }
  aurpkg SKIP; rm -r "$t/aurpkg/keys"; if aurbuild; then cat "$t/out/aur"; fail "no key and no checksum, and it built"; fi
  echo junk >> "$w/duck-1.tar.gz"
  aurpkg SKIP; if aurbuild; then cat "$t/out/aur"; fail "a tampered download with a bad signature built"; fi
  grep -q "BAD signature" "$t/out/aur" || { cat "$t/out/aur"; fail "it doesn't say the signature is bad"; }
  kill $web 2>/dev/null || true
fi

# another distro's package goes straight on Bell, like on any distro: Bell's own libraries first, the rest from its distro
if command -v dpkg-deb >/dev/null; then
  m=$t/debian; da=$(dpkg --print-architecture 2>/dev/null || echo amd64); mkdir -p "$m/pool" "$m/dists/trixie/main/binary-$da"
  deb() { # name depends files… (path=content)
    local n=$1 dep=$2 d="$t/debbuild/$1" f; shift 2; mkdir -p "$d/DEBIAN"
    printf 'Package: %s\nVersion: 1.0-1\nArchitecture: %s\nMaintainer: t <t@t>\nDescription: test %s\n' "$n" "$da" "$n" > "$d/DEBIAN/control"
    [[ -n $dep ]] && printf 'Depends: %s\n' "$dep" >> "$d/DEBIAN/control"
    for f; do mkdir -p "$d/$(dirname "${f%%=*}")"; printf '%s\n' "${f#*=}" > "$d/${f%%=*}"; done
    dpkg-deb -Zgzip --root-owner-group -b "$d" "$m/pool/${n}_1.0-1_$da.deb" >/dev/null
  }
  deb hello-deb "libfoo1, libbar1" usr/bin/hello-deb=hello
  deb libfoo1 "" usr/lib/libfoo.so.1=foo-from-debian
  deb libbar1 "" usr/lib/libbar.so.1=bar
  ( cd "$m" && for f in pool/*.deb; do
      dpkg-deb -f "$f"; printf 'Filename: %s\nSize: %s\nSHA256: %s\n\n' "$f" "$(stat -c %s "$f")" "$(sha256sum "$f" | cut -d' ' -f1)"
    done ) > "$m/dists/trixie/main/binary-$da/Packages"
  gzip -kf "$m/dists/trixie/main/binary-$da/Packages"
  APT_MIRROR="file://$m" APT_SUITE=trixie APT_COMPONENTS=main "$gurt" -y install apt/hello-deb > "$t/out/deb" 2>&1 ||
    { cat "$t/out/deb"; fail "apt/hello-deb didn't install on Bell"; }
  [[ -d $db/apt:hello-deb && $(cat "$root/usr/bin/hello-deb") == hello ]] || { cat "$t/out/deb"; fail "apt/hello-deb isn't on Bell itself"; }
  grep -q '^pond' "$db/apt:hello-deb/info" && fail "apt/hello-deb went into a Pond (Bell takes it directly now)"
  [[ -d $db/bell:libfoo && $(cat "$root/usr/lib/libfoo.so.1") == foo-from-bell ]] || { cat "$t/out/deb"; fail "libfoo1 didn't come from Bell's repo"; }
  [[ ! -d $db/apt:libfoo1 ]] || fail "Debian's libfoo1 went in next to Bell's libfoo"
  [[ -d $db/apt:libbar1 ]] || { cat "$t/out/deb"; fail "libbar1 (not in Bell's repo) didn't come from Debian"; }
else echo "bell-selftest: no dpkg-deb, skipping the .deb on Bell"; fi

# deleting a desktop always asks on the terminal (never -y): script gives it one
command -v script >/dev/null || { echo "bell-selftest: no script(1), skipping de remove"; rm -rf "${t:?}"; exit 0; }
printf 'y\n' | script -qefc "\"$gurt\" -y de remove kde" /dev/null > "$t/out/rm" 2>&1 || { cat "$t/out/rm"; fail "gurt de remove kde failed"; }
[[ ! -d $db/bell:plasma-desktop && ! -f $root/usr/share/xsessions/plasma.desktop ]] || { cat "$t/out/rm"; fail "the desktop is still there"; }
[[ $(cat "$root/usr/lib/libbellbase.so.1") == base ]] || fail "removing the desktop touched Bell's base"
# ── sys/ sources: who has to have signed them ──
sg=$t/sig; mkdir -p "$sg/keys" "$sg/src"; echo tarball > "$sg/src/thing.tar"
for u in signer second stranger; do gpg --batch --quiet --passphrase '' --quick-gen-key "$u" ed25519 sign never 2>/dev/null; done
fp() { gpg --batch --with-colons --list-keys "$1" | awk -F: '$1 == "fpr" { print $10; exit }'; }
sigtry() { # who signs… → does a recipe that trusts "signer" (and has second's key without trusting it) build?
  local us=() u; for u; do us+=(-u "$u"); done
  rm -f "$sg/src/thing.tar.sig"; gpg --batch --quiet "${us[@]}" --detach-sign -o "$sg/src/thing.tar.sig" "$sg/src/thing.tar"; sigbuild; }
sigbuild() { local c; c=$(mktemp -d "$t/sc.XXXX"); mkdir -p "$c/sources/thing"; cp "$sg/src/thing.tar" "$sg/src/thing.tar.sig" "$c/sources/thing/"   # (as if downloaded)
  GURT_CACHE="$c" GURT_ROOT='' GURT_ALLOW_ROOT=1 GURT_SRC=sys "$gurt" build "$sg" "$sg/out" > "$t/out/sig" 2>&1; }
gpg --batch --quiet --export signer second > "$sg/keys/k.gpg"
printf 'pkgname=thing\npkgver=1\npkgrel=1\npkgdesc=x\narch=(any)\nurl=x\nlicense=(MIT)\nvalidpgpkeys=(%s)\nsource=("https://sig.invalid/thing.tar" "https://sig.invalid/thing.tar.sig")\nnoextract=(thing.tar)\nsha256sums=(%s SKIP)\npackage() { install -Dm644 "$srcdir/thing.tar" "$pkgdir/usr/share/thing"; }\n' \
  "$(fp signer)" "$(sha256sum "$sg/src/thing.tar" | cut -d' ' -f1)" > "$sg/GURTBUILD"
sigtry signer || { cat "$t/out/sig"; fail "a source its signer signed didn't build"; }
sigtry stranger signer || { cat "$t/out/sig"; fail "a second, unknown signer cancelled out the trusted one"; }
sigtry stranger && fail "a source only a stranger signed got built"
sigtry second && fail "a source signed by a key that isn't in validpgpkeys got built"
echo other > "$sg/src/x"; gpg --batch --quiet -u signer -u stranger --detach-sign -o "$sg/src/x.sig" "$sg/src/x"; mv "$sg/src/x.sig" "$sg/src/thing.tar.sig"
sigbuild && fail "a source whose signature is for another file got built"
grep -q 'BAD signature' "$t/out/sig" || { cat "$t/out/sig"; fail "a bad signature wasn't called one"; }

# ── the same repo on any other distro: a GURT Pond, its base from sys/ (GURT's own C library, bash, coreutils) ──
o=$t/other; sysr=$t/sysrel; mkdir -p "$o/bin" "$o/root" "$t/gurtrepo/sys"
printf '#!/bin/sh\nexit 0\n' > "$o/bin/bwrap"; chmod +x "$o/bin/bwrap"
for n in glibc bash coreutils; do
  d=$t/gurtrepo/sys/$n; mkdir -p "$d"; echo "$n by GURT" > "$d/f"; w=usr/bin/$n; [[ $n == glibc ]] && w=usr/lib/libc.so.6
  printf 'pkgname=%s\npkgver=9\npkgrel=1\npkgdesc="test %s"\narch=(x86_64 aarch64)\nurl=x\nlicense=(MIT)\ncore=yes\n%s\nsource=(f)\nsha256sums=(%s)\npackage() { install -Dm755 f "$pkgdir/%s"; }\n' \
    "$n" "$n" "$([[ $n == glibc ]] && echo "sys_kind=libc" || echo "depends=(sys/glibc)")" "$(sha256sum "$d/f" | cut -d' ' -f1)" "$w" > "$d/GURTBUILD"
  mkdir -p "$sysr/sys-$n-9-1"; GURT_ROOT='' GURT_ALLOW_ROOT=1 GURT_SRC=sys "$gurt" build "$d" "$sysr/sys-$n-9-1" > "$t/build.log" 2>&1 || { cat "$t/build.log"; fail "couldn't build the test sys/$n"; }
  gpg --batch --quiet --detach-sign "$sysr/sys-$n-9-1/$n-9-1-$arch.gurt"
done
lists; cp "$t/key.gpg" "$t/gurtrepo/sys/release-key.gpg"
other() { BELL_OS_RELEASE=/dev/null GURT_PM=apt GURT_ROOT="$o/root" GURT_CACHE="$o/cache" GURT_SYS_URL="file://$sysr" PATH="$o/bin:$PATH" "$gurt" -y "$@"; }
other install bell/konsole > "$t/out/other" 2>&1 || { cat "$t/out/other"; fail "bell/konsole didn't install on another distro"; }
pd=$o/root/var/lib/pond/bell
for k in sys:glibc sys:bash sys:coreutils bell:konsole; do [[ -d $pd/var/lib/gurt/local/$k ]] || { cat "$t/out/other"; fail "$k isn't in the GURT Pond"; }; done
[[ $(cat "$pd/usr/lib/libc.so.6") == "glibc by GURT" && ! -e $o/root/usr/lib/libc.so.6 && ! -e $o/root/usr/bin/konsole ]] || fail "GURT's packages landed on the system instead of in their Pond"
[[ -x $o/root/usr/local/bin/konsole ]] || fail "no command for bell/konsole on the system"
# a basic tool your system has too stays in the Pond (a sed that starts gurt, which starts with sed, never ends)
other install bell/sed > "$t/out/osed" 2>&1 || { cat "$t/out/osed"; fail "bell/sed didn't install on another distro"; }
[[ $(cat "$pd/usr/bin/sed") == bell-sed && ! -e $o/root/usr/local/bin/sed && -x $o/root/usr/local/bin/sedextra ]] || fail "a Pond's sed took over the system's (or its other command is missing)"
grep -q 'your system has its own sed' "$t/out/osed" || { cat "$t/out/osed"; fail "it didn't say whose sed you get"; }
other remove bell/sed > "$t/out/osed" 2>&1 && [[ ! -e $pd/usr/bin/sed && ! -e $o/root/usr/local/bin/sedextra ]] || { cat "$t/out/osed"; fail "bell/sed didn't leave the Pond"; }
echo junk >> "$sysr/sys-glibc-9-1/glibc-9-1-$arch.gurt"
if GURT_POND_DIR="$t/pond3" other install bell/dolphin > "$t/out/badsys" 2>&1; then fail "a base that isn't signed by GURT's key went into the Pond"; fi
[[ ! -e $t/pond3/bell/.seeded ]] || fail "a Pond without its base counts as ready"
rm -rf "${t:?}"
echo "Bell: its own GURT-hosted repo (signed lists, checked packages), gurt de install kde, never over Bell's base ✅"
