#!/usr/bin/env bash
# do GURT's own packages work with nothing else around? a bare root (chroot) with only the base (sys/ glibc, bash,
# coreutils: the released, signed prebuilts, or ones in <base dir>) and the bell/ packages of <out dir>:
#   every program and library finds everything it needs (symbols too), the basic tools do their job, and when gcc is
#   there it builds C, C++ and a real GNU package (configure + make) that then runs
# CI runs this before anything gets signed. needs root (chroot)
#   tools/bell-tryout.sh <out dir> [base dir] [source tarball of GNU sed]
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); out=$(cd "$1" && pwd); base=${2:-}; src=${3:-}
(( EUID == 0 )) || { echo "bell-tryout: needs root (chroot)"; exit 1; }
a=$(uname -m); t=$(mktemp -d "${TMPDIR:-/tmp}/bell-tryout.XXXXXX"); r=$t/root; mkdir -p "$r"/{usr/bin,usr/lib,usr/lib64,tmp,dev,etc,root} "$t/dl"
trap 'rm -rf "${t:?}"' EXIT
rel=https://github.com/clrealy/GURT/releases/download
for s in glibc bash coreutils; do
  info=$(GURT_SRC=sys "$here/gurt" srcinfo "$here/sys/$s"); v=$(sed -n 's/^pkgver = //p' <<<"$info")-$(sed -n 's/^pkgrel = //p' <<<"$info")
  f=$s-$v-$a.gurt
  if [[ -n $base && -f $base/$f ]]; then cp "$base/$f" "$t/dl/"
  else
    curl -fsSL --retry 3 -o "$t/dl/$f" "$rel/sys-$s-$v/$f"; curl -fsSL --retry 3 -o "$t/dl/$f.sig" "$rel/sys-$s-$v/$f.sig"
    gpgv --keyring "$here/sys/release-key.gpg" "$t/dl/$f.sig" "$t/dl/$f" 2>/dev/null || { echo "::error::$f isn't signed by GURT"; exit 1; }
  fi
  tar -xzf "$t/dl/$f" -C "$r" usr
done
n=0; for f in "$out"/*-"$a".gurt "$out"/*-any.gurt; do [[ -f $f ]] && { tar -xzf "$f" -C "$r" usr; n=$((n + 1)); }; done
for l in bin sbin lib lib64; do [[ $l == sbin ]] && { ln -s usr/bin "$r/sbin"; continue; }; ln -s "usr/$l" "$r/$l"; done
[[ -e $r/usr/bin/sh ]] || ln -s bash "$r/usr/bin/sh"
mknod -m 666 "$r/dev/null" c 1 3; mknod -m 666 "$r/dev/zero" c 1 5; mknod -m 666 "$r/dev/urandom" c 1 9
[[ -n $src ]] && cp "$src" "$r/tmp/src.tar"
cat > "$r/tmp/try.sh" <<'T'
set -euo pipefail
export PATH=/usr/bin LC_ALL=C HOME=/root; cd /tmp
bad() { echo "::error::$*"; exit 1; }
has() { type -P "$1" >/dev/null; }
# every program + library: everything it needs is here, every symbol is somewhere (bind now, but don't start it)
ld=$(echo /usr/lib/*-linux-gnu/ld-linux*.so.*); ld=${ld%% *}; c=0; miss=0
shopt -s nullglob globstar
for f in /usr/bin/* /usr/lib/*-linux-gnu/*.so* /usr/lib/gcc/**/*; do
  [[ -f $f && ! -L $f ]] || continue
  read -r -N 4 m < "$f" 2>/dev/null || continue; [[ $m == $'\x7fELF' ]] || continue
  [[ $f == */ld-linux* || $f == */libc.so.6 || $f == *.o ]] && continue
  c=$((c + 1)); o=$(LD_TRACE_LOADED_OBJECTS=1 LD_WARN=1 LD_BIND_NOW=1 "$ld" "$f" 2>&1 || true)
  while IFS= read -r l; do case $l in *"not found"*) echo "$f: $l"; miss=1 ;;
    # (a debugger gives libthread_db its symbols, and gcc its plugins theirs)
    *"undefined symbol"*) [[ $f == */libthread_db.so* || $f == /usr/lib/gcc/* ]] || { echo "$f: $l"; miss=1; } ;; esac; done <<<"$o"
done
(( ! miss )) || bad "something in there can't load"
echo "$c programs and libraries load"
printf 'b 2\na 1\n' > f
if has sed;   then [[ $(sed 's/a/z/' f | sort | tail -n1) == "z 1" ]] || bad sed; fi
if has grep;  then [[ $(grep -c . f) == 2 && $(grep -oP '\d(?=$)' f | head -n1) == 2 && $(egrep 'a|x' f) == "a 1" ]] || bad grep; fi
if has gawk;  then [[ $(awk '{ s += $2 } END { print s }' f) == 3 ]] || bad gawk; fi
if has find;  then [[ $(find . -name f -print0 | xargs -0 cat | wc -l) == 2 ]] || bad findutils; fi
if has diff;  then cp f g; echo c >> g; diff -u f g > d && bad diff; if has patch; then cp f h; patch -s h d; cmp h g || bad patch; fi; fi
for z in gzip bzip2 xz zstd; do has $z && { [[ $($z -c f | $z -dc) == "$(cat f)" ]] || bad "$z"; }; done
if has tar;   then mkdir -p x; for z in "" z j J --zstd; do
    case $z in z) has gzip || continue ;; j) has bzip2 || continue ;; J) has xz || continue ;; --zstd) has zstd || continue ;; esac
    if [[ $z == --* ]]; then tar $z -cf t.tar f; tar $z -xf t.tar -C x; else tar -c${z}f t.tar f; tar -x${z}f t.tar -C x; fi; cmp f x/f || bad "tar $z"; done; fi
if has zgrep && has gzip; then gzip -c f > f.gz; [[ $(zgrep a f.gz) == "a 1" ]] || bad zgrep; fi
if has m4;    then [[ $(echo 'define(x,duck)x' | m4) == duck ]] || bad m4; fi
if has file;  then [[ $(file -b /usr/bin/bash) == ELF* ]] || bad file; fi
if has less;  then less --version > lv; read -r l < lv; [[ $l == less* ]] || bad less; fi
if has tput;  then [[ $(tput -T xterm-256color colors) == 256 ]] || bad ncurses; fi
if has jq;    then [[ $(echo '{"a":1}' | jq .a) == 1 ]] || bad jq; fi
echo "the basic tools do their job"
if has gcc && has make; then
  printf '#include <stdio.h>\n#include <math.h>\n#include <linux/limits.h>\nint main(int c, char **v) { (void)v; printf("C %%.0f %%d\\n", sqrt(c * 16.0), PATH_MAX); return 0; }\n' > c.c
  printf '#include <iostream>\n#include <vector>\n#include <thread>\nint main() { std::vector<int> v{1, 2, 3}; int s = 0; std::thread t([&] { for (int i : v) s += i; }); t.join(); try { throw s; } catch (int x) { std::cout << "C++ " << x << "\\n"; } }\n' > p.cpp
  printf 'all: c p s\nc: c.c\n\tcc -O2 -Wall -Werror -o c c.c -lm\np: p.cpp\n\tg++ -std=c++23 -O2 -Wall -o p p.cpp\ns: c.c\n\tgcc -static -o s c.c -lm\n' > Makefile
  make -s; [[ $(./c) == "C 4 4096" && $(./s) == "C 4 4096" && $(./p) == "C++ 6" ]] || bad "what gcc built doesn't work"
  echo "gcc: C, C++ (threads, exceptions) and a static program ✅"
  if [[ -f src.tar ]]; then
    mkdir s0; tar -xf src.tar -C s0; cd s0/*; ./configure --disable-nls --without-selinux > /tmp/log 2>&1 && make -j"$(nproc)" >> /tmp/log 2>&1 || { tail -n 30 /tmp/log; bad "GURT's gcc couldn't build a GNU package"; }
    [[ $(echo duck | ./sed/sed s/duck/John/) == John ]] || bad "the GNU package it built doesn't work"
    echo "$(basename "$PWD"): configured, built and run with nothing but GURT's own tools 🦆"
  fi
fi
T
chroot "$r" /usr/bin/bash /tmp/try.sh
echo "GURT's own Linux: $n package(s) and the base work with nothing else around ✅"
