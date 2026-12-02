#!/usr/bin/env bash
# 🍇 Grape's self-test, on a real Mac (CI's macOS runner): a tiny Flathub-style app, served from this machine, built
# natively by `gurt grape install` the way a real one is: a library from shared-modules (meson, with a pkg-config file),
# a cmake module, an autotools module, a simple one that writes to /app, a module skipped on this arch, and the app itself
# from git at a pinned commit, patched. then the .app it made has to start, find its library and say the patched line.
#   tools/grape-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
t=$(mktemp -d); trap 'kill "${srv:-0}" 2>/dev/null || true' EXIT
sum() { if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
port=8771; www=$t/www; R=$www/flathub; src=$t/src
mkdir -p "$R/org.gurt.Hello/master/patches" "$R/shared-modules/master/hellolib" "$src/hellolib" "$src/hello" "$src/cm" "$src/at"

cat > "$src/hellolib/meson.build" <<'EOF'
project('hellolib', 'c')
l = library('hello', 'hello.c', install: true)
install_headers('hello.h')
import('pkgconfig').generate(l, name: 'hellolib', description: 'Grape self-test library')
EOF
echo 'const char *hello(void) { return "hello from a lib built by Grape"; }' > "$src/hellolib/hello.c"
echo 'const char *hello(void);' > "$src/hellolib/hello.h"
tar -C "$src" -czf "$www/hellolib-1.0.tar.gz" hellolib

cat > "$src/hello/meson.build" <<'EOF'
project('hello', 'c')
executable('hello-app', 'main.c', dependencies: dependency('hellolib'), install: true)
install_data('org.gurt.Hello.desktop', install_dir: get_option('datadir') / 'applications')
EOF
printf '#include <stdio.h>\n#include <hello.h>\nint main(int c, char **v) { printf("%%s (UNPATCHED)\\n", hello()); for (int i = 1; i < c; i++) printf("arg %%s\\n", v[i]); return 0; }\n' > "$src/hello/main.c"
printf '[Desktop Entry]\nType=Application\nName=Hello Grape\nComment=says hi natively\nExec=hello-app %%F\nIcon=org.gurt.Hello\n' > "$src/hello/org.gurt.Hello.desktop"
( cd "$src/hello" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -qm init && git tag v1.0 )
commit=$(git -C "$src/hello" rev-parse HEAD)
cp -R "$src/hello" "$t/patched" && sed -i.bak 's/(UNPATCHED)/(patched)/' "$t/patched/main.c"
( cd "$t" && diff -u src/hello/main.c patched/main.c | sed 's|^--- src/hello/|--- a/|; s|^+++ patched/|+++ b/|' ) > "$R/org.gurt.Hello/master/patches/fix.patch" || true

printf 'cmake_minimum_required(VERSION 3.10)\nproject(cm C)\nfile(WRITE ${CMAKE_BINARY_DIR}/cm.txt "cmake ok")\ninstall(FILES ${CMAKE_BINARY_DIR}/cm.txt DESTINATION share/cm)\n' > "$src/cm/CMakeLists.txt"
tar -C "$src" -czf "$www/cm-1.0.tar.gz" cm
printf '#!/bin/sh\nfor a; do case $a in --prefix=*) P=${a#*=};; esac; done\nprintf "all:\\n\\ttrue\\ninstall:\\n\\tmkdir -p %%s/share/at && echo autotools ok > %%s/share/at/at.txt\\n" "$P" "$P" > Makefile\n' > "$src/at/configure"
chmod +x "$src/at/configure"; tar -C "$src" -czf "$www/at-1.0.tar.gz" at

cat > "$R/shared-modules/master/hellolib/hellolib.json" <<EOF
{ "name": "hellolib", "buildsystem": "meson", "sources": [ { "type": "archive", "url": "http://127.0.0.1:$port/hellolib-1.0.tar.gz", "sha256": "$(sum "$www/hellolib-1.0.tar.gz")" } ] }
EOF
cat > "$R/org.gurt.Hello/master/org.gurt.Hello.yml" <<EOF
app-id: org.gurt.Hello
runtime: org.freedesktop.Platform
sdk: org.freedesktop.Sdk
command: hello-app
modules:
  - shared-modules/hellolib/hellolib.json
  - name: cm
    buildsystem: cmake-ninja
    sources: [ { type: archive, url: "http://127.0.0.1:$port/cm-1.0.tar.gz", sha256: "$(sum "$www/cm-1.0.tar.gz")" } ]
  - name: at
    sources: [ { type: archive, url: "http://127.0.0.1:$port/at-1.0.tar.gz", sha256: "$(sum "$www/at-1.0.tar.gz")" } ]
  - name: skipped-on-this-arch
    only-arches: [ riscv64 ]
    buildsystem: simple
    build-commands: [ "exit 1" ]
  - name: notes
    buildsystem: simple
    build-commands: [ "install -m644 -D note.txt /app/share/notes/note.txt" ]
    sources: [ { type: script, dest-filename: note.txt, commands: [ "simple ok" ] } ]
  - name: hello
    buildsystem: meson
    sources:
      - { type: git, url: "file://$src/hello", tag: v1.0, commit: $commit }
      - { type: patch, path: patches/fix.patch }
EOF

( cd "$www" && exec python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1 ) & srv=$!
sleep 2
export GRAPE_RAW="http://127.0.0.1:$port" GRAPE_DIR="$t/Applications" XDG_DATA_HOME="$t/data" GURT_CACHE="$t/cache"
"$gurt" -y grape install flatpak/org.gurt.Hello
app="$t/Applications/Hello Grape.app"
test -x "$app/Contents/MacOS/grape-launch" || { echo "::error::no Hello Grape.app"; exit 1; }
out=$("$app/Contents/MacOS/grape-launch" "$HOME/a file.txt")
echo "$out"
grep -qx 'hello from a lib built by Grape (patched)' <<<"$out" || { echo "::error::the native app didn't run right"; exit 1; }
grep -qx "arg $HOME/a file.txt" <<<"$out"
P="$t/data/gurt/grape/native/org.gurt.Hello"
grep -qx 'cmake ok' "$P/share/cm/cm.txt"; grep -qx 'autotools ok' "$P/share/at/at.txt"; grep -q 'simple ok' "$P/share/notes/note.txt"
"$gurt" grape apps | tee "$t/apps.txt"; grep -q 'org.gurt.Hello' "$t/apps.txt"
"$gurt" -y grape remove org.gurt.Hello
[[ ! -e $app && ! -e $P ]] || { echo "::error::grape remove left things behind"; exit 1; }
# a tarball that doesn't match its sha256 never gets built
echo junk >> "$www/cm-1.0.tar.gz"; rm -rf "${GURT_CACHE:?}/grape-src"
if "$gurt" -y grape install flatpak/org.gurt.Hello </dev/null 2>&1 | tee "$t/bad.txt"; then :; fi
grep -q "doesn't match its sha256" "$t/bad.txt" || { echo "::error::a tampered tarball wasn't caught"; exit 1; }
[[ ! -e $P ]] || { echo "::error::a tampered build left an app behind"; exit 1; }
echo "Grape built a native Mac app and it ran 🍇✅"
