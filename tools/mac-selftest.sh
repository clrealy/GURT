#!/usr/bin/env bash
# gurt on an Intel Mac, with fakes, on any Linux: uname says Darwin x86_64, a pretend MacPorts, and pretend casks (their
# JSON and downloads from a folder). apps go in from their maker's download only when the checksum is right, never over
# one of yours, get updated and removed; command-line tools go through MacPorts. CI's macos-intel job does it for real
#   tools/mac-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
for c in python3 zip unzip; do command -v $c >/dev/null || { echo "mac-selftest: needs $c, skipping"; exit 0; }; done
t=$(mktemp -d); mp=$t/macports; b=$t/bin; api=$t/api; apps=$t/Applications
fail() { echo "::error::mac-selftest: $*" >&2; exit 1; }
mkdir -p "$mp/bin" "$mp/libexec/gnubin" "$b" "$api/cask" "$apps" "$t/home" "$t/repo/packages/coolthing" "$t/dl" "$t/ports"
fake() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$1"; chmod +x "$1"; }
fake "$b/uname" 'case ${1:-} in -m) echo x86_64 ;; *) echo Darwin ;; esac'
fake "$b/sw_vers" 'echo 15.7.1'
fake "$b/sudo" 'while [[ ${1:-} == -* ]]; do shift; done; echo "sudo $*" >> "$T_LOG"; exec "$@"'
fake "$b/ditto" 'if [[ $1 == -x ]]; then exec unzip -q "$3" -d "$4"; fi; mkdir -p "$2"; exec cp -a "$1/." "$2/"'
fake "$b/xattr" 'echo "xattr $*" >> "$T_LOG"'
fake "$b/pkgutil" 'case $1 in --pkgs) cat "$T_PKGS" ;; --pkg-info) echo "volume: $T_ROOT"; echo "location: opt" ;;
  --files) printf "tool box\ntool box/a b\ntool box/link\nsolo\nyours\n" ;; --only-files) printf "tool box/a b\nsolo\n" ;; --only-dirs) printf "tool box\nyours\n" ;; --forget) : > "$T_PKGS" ;; esac'
fake "$b/installer" 'echo "installer $*" >> "$T_LOG"; echo org.toolbox.pkg >> "$T_PKGS"'
fake "$b/hdiutil" 'echo "hdiutil $*" >> "$T_LOG"; [[ $1 == attach ]] && { while [[ $1 != -mountpoint ]]; do shift; done; mkdir -p "$2/Goose.app/Contents/MacOS"; echo goose > "$2/Goose.app/Contents/MacOS/goose"; }; true'
for x in brew limactl mas; do fake "$b/$x" 'echo "$(basename "$0") $*" >> "$T_TRAP"; exit 1'; done
rm "$b/limactl" "$b/mas"
# MacPorts: jq 1.7 → 1.8, everything it's told lands in a log
fake "$mp/bin/port" 'echo "port $*" >> "$T_LOG"; while [[ ${1:-} == -* ]]; do shift; done; c=$1; shift
while [[ ${1:-} == --* ]]; do o+=" $1"; shift; done
case $c in
  info) [[ $1 == jq ]] || { echo "Error: Port $1 not found" >&2; exit 1; }; case ${o:-} in *version*) cat "$T_PORTS/ver" ;; *) echo "Command-line JSON" ;; esac ;;
  install) touch "$T_PORTS/$1" ;; uninstall) rm "$T_PORTS/$1" ;;
  installed) [[ -f $T_PORTS/$1 ]] && echo "  $1 @1.7_0 (active)"; true ;;
  outdated) [[ -f $T_PORTS/jq && $(cat "$T_PORTS/ver") == 1.8 ]] && echo "jq  1.7_0 < 1.8_0"; true ;;
  upgrade|selfupdate) ;;
  search) printf "jq\t1.7\ttextproc sysutils\tCommand-line JSON\n" ;;
esac'
echo 1.7 > "$t/ports/ver"; : > "$t/log"; : > "$t/trap"; : > "$t/pkgs"
app() { # version → a zip with Duck.app in it
  rm -rf "$t/dl/w"; mkdir -p "$t/dl/w/Duck.app/Contents/MacOS"; echo "duck $1" > "$t/dl/w/Duck.app/Contents/MacOS/duck"; (cd "$t/dl/w" && zip -qr "../duck-$1.zip" Duck.app); }
app 1.0; app 2.0; printf 'xar!pretend' > "$t/dl/tool.pkg"
{ printf 'BZh91AY'; head -c 600 /dev/zero; printf koly; head -c 508 /dev/zero; } > "$t/dl/goose.dmg"
sum() { sha256sum "$t/dl/$1" | cut -d' ' -f1; }
duck() { # version sha: the arm build at the top, Intel Sequoia's in variations (that one has to win)
  printf '{"token":"duck","desc":"A duck","version":"9-arm","url":"file://%s/dl/nope.zip","sha256":"00","depends_on":{"macos":{">=":["12"]}},"artifacts":[{"app":["Duck.app"]},{"binary":["$APPDIR/Duck.app/Contents/MacOS/duck",{"target":"gurt-selftest-duck"}]},{"zap":[{"trash":"x"}]}],"variations":{"sequoia":{"version":"%s","url":"file://%s/dl/duck-%s.zip","sha256":"%s"}}}' "$t" "$1" "$t" "$1" "$2" > "$api/cask/duck.json"; }
duck 1.0 "$(sum duck-1.0.zip)"
printf '{"token":"siliconly","desc":"x","version":"1","url":"file:///x","sha256":"00","depends_on":{"arch":[{"type":"arm","bits":64}]},"artifacts":[{"app":["S.app"]}]}' > "$api/cask/siliconly.json"
printf '{"token":"toolbox","desc":"x","version":"3","url":"file://%s/dl/tool.pkg","sha256":"%s","depends_on":{},"artifacts":[{"uninstall":[{"pkgutil":"org.toolbox.pkg"}]},{"pkg":["tool.pkg"]}]}' "$t" "$(sum tool.pkg)" > "$api/cask/toolbox.json"
printf '{"token":"goose","desc":"x","version":"1","url":"file://%s/dl/goose.dmg","sha256":"%s","artifacts":[{"app":["Goose.app"]}]}' "$t" "$(sum goose.dmg)" > "$api/cask/goose.json"
printf '[{"token":"duck","version":"1.0","name":["Duck"],"desc":"A duck"},{"token":"pond","version":"2","name":["Pond"],"desc":"For ducks"},{"token":"goneduck","version":"1","name":["Gone"],"disabled":true}]' > "$api/cask.json"
printf 'pkgname = coolthing\npkgver = 1\npkgdesc = cool\nmac_cask = duck\n' > "$t/repo/packages/coolthing/.gurtinfo"; touch "$t/repo/packages/coolthing/GURTBUILD"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME
export HOME="$t/home" GURT_CACHE="$t/cache" GURT_REPO_DIR="$t/repo" GURT_PLAIN=1 GURT_NO_WIZARD=1 GURT_PORT_PREFIX="$mp" GURT_CASK_API="file://$api" GURT_APPDIR="$apps" \
  T_LOG="$t/log" T_TRAP="$t/trap" T_PKGS="$t/pkgs" T_ROOT="$t/root" T_PORTS="$t/ports" PATH="$b:$PATH"
db=$t/home/.local/share/gurt/db; g() { "$gurt" -y "$@" > "$t/out" 2>&1 < /dev/null; }; must() { g "$@" || { cat "$t/out"; fail "gurt $*"; }; }
fresh() { rm -f "$t"/cache/cask/*.json; }

must __paths; grep -qx pm=port "$t/out" && grep -qx mac=yes "$t/out" || { cat "$t/out"; fail "it isn't an Intel Mac with MacPorts"; }
must install duck; [[ $(cat "$apps/Duck.app/Contents/MacOS/duck") == "duck 1.0" ]] || { cat "$t/out"; fail "Duck.app 1.0 (Intel's) isn't in Applications"; }
grep -q 'com.apple.quarantine' "$t/log" || fail "macOS doesn't get to check who signed it"
must list; grep -q 'cask/duck 1.0' "$t/out" || { cat "$t/out"; fail "gurt list doesn't have it"; }
duck 2.0 "$(sum duck-1.0.zip)"; fresh; g upgrade || true   # 2.0's download with the wrong checksum
[[ $(cat "$apps/Duck.app/Contents/MacOS/duck") == "duck 1.0" ]] && grep -q "doesn't match its checksum" "$t/out" || { cat "$t/out"; fail "a tampered update went in"; }
duck 2.0 "$(sum duck-2.0.zip)"; must update; grep -q 'cask/duck 1.0 -> 2.0' "$t/out" || { cat "$t/out"; fail "gurt update doesn't see 2.0"; }
must upgrade; [[ $(cat "$apps/Duck.app/Contents/MacOS/duck") == "duck 2.0" && ! -e $(echo "$apps"/Duck.app.old.*) ]] || { cat "$t/out"; fail "Duck.app isn't 2.0"; }
[[ $(sed -n 's/^pkgver = //p' "$db/cask:duck/info") == 2.0 ]] || fail "the db still says 1.0"
must remove duck; [[ ! -e $apps/Duck.app && ! -e $db/cask:duck ]] || { cat "$t/out"; fail "Duck.app is still there"; }
must install coolthing; grep -qx 'recipe = coolthing' "$db/cask:duck/info" || fail "a recipe's mac_cask= didn't get its app"
must remove coolthing; [[ ! -e $apps/Duck.app ]] || fail "removing by the recipe's name left the app"
mkdir -p "$apps/Duck.app"; echo mine > "$apps/Duck.app/mine"
if g install cask/duck; then fail "it installed over an app of yours"; fi
[[ $(cat "$apps/Duck.app/mine") == mine ]] && grep -q "gurt didn't put it there" "$t/out" || { cat "$t/out"; fail "your own Duck.app"; }
if g install cask/siliconly; then fail "an Apple Silicon app went on an Intel Mac"; fi
grep -q 'only for Apple Silicon' "$t/out" || { cat "$t/out"; fail "it doesn't say why"; }
must install cask/goose; [[ -f $apps/Goose.app/Contents/MacOS/goose ]] && grep -q '^hdiutil detach' "$t/log" || { cat "$t/out"; fail "a .dmg that starts like a bzip2 file"; }
must remove cask/goose
must install cask/toolbox; grep -q '^sudo installer -pkg' "$t/log" && grep -qx 'pkgid = org.toolbox.pkg' "$db/cask:toolbox/info" || { cat "$t/out"; fail "a .pkg cask"; }
mkdir -p "$t/root/opt/tool box" "$t/root/opt/yours"; touch "$t/root/opt/tool box/a b" "$t/root/opt/solo" "$t/root/opt/yours/file"; ln -s nowhere "$t/root/opt/tool box/link"   # (macOS's --only-files doesn't list links)
must remove toolbox; [[ ! -e "$t/root/opt/tool box" && ! -e $t/root/opt/solo && -e $t/root/opt/yours/file && ! -s $t/pkgs ]] || { cat "$t/out"; find "$t/root"; fail "a .pkg cask didn't come out clean"; }
must install jq; grep -q "^sudo $mp/bin/port -N install jq" "$t/log" && [[ -d $db/port:jq ]] || { cat "$t/out"; fail "jq didn't come from MacPorts"; }
must info jq; grep -q 'MacPorts      : jq 1.7 - Command-line JSON' "$t/out" || { cat "$t/out"; fail "gurt info jq"; }
echo 1.8 > "$t/ports/ver"; must update; grep -q 'port/jq 1.7 -> 1.8' "$t/out" || { cat "$t/out"; fail "gurt update doesn't see jq 1.8"; }
must search duck; grep -qx 'cask/duck 1.0' "$t/out" && grep -qx 'cask/pond 2' "$t/out" && grep -q '^port/jq' "$t/out" && ! grep -q goneduck "$t/out" || { cat "$t/out"; fail "gurt search"; }
must remove port/jq; [[ ! -e $t/ports/jq && ! -e $db/port:jq ]] || fail "jq is still there"
if g install brew/jq; then fail "brew/ on an Intel Mac"; fi; grep -q 'port/jq' "$t/out" || { cat "$t/out"; fail "it doesn't point at port/"; }
[[ ! -s $t/trap ]] || { cat "$t/trap"; fail "gurt asked Homebrew for something ^"; }
# no DIRT on a Mac, however it's asked for
for x in "install dirt/x" "dirt on" "install x -r dirt" "vm install dirt/x"; do
  # shellcheck disable=SC2086
  if g $x; then fail "gurt $x worked on a Mac"; fi; grep -q "no DIRT on a Mac" "$t/out" || { cat "$t/out"; fail "gurt $x"; }
done
# Grape: only the VM on an Intel Mac, and asking for it by name (Grape's button: no terminal) is the yes
printf '{"token":"xquartz","desc":"x","version":"3","url":"file://%s/dl/tool.pkg","sha256":"%s","artifacts":[{"pkg":["tool.pkg"]}]}' "$t" "$(sum tool.pkg)" > "$api/cask/xquartz.json"
if g install apt/hello; then fail "a Linux VM without asking"; fi
grep -q "run the same gurt command in Terminal" "$t/out" || { cat "$t/out"; fail "apt/hello doesn't say how to get the VM"; }
if g grape install gimp; then fail "Grape's VM without asking"; fi
grep -q "gurt grape setup --vm" "$t/out" && ! grep -qi "can't run natively" "$t/out" || { cat "$t/out"; fail "grape install doesn't go for the VM"; }
export LIMA_HOME="$t/lima"
fake "$b/limactl" 'echo "limactl $*" >> "$T_LOG"; y=$LIMA_HOME/gurt/lima.yaml; st=$LIMA_HOME/gurt/status
case $1 in list) if [[ -f $st ]]; then cat "$st"; fi ;; start) mkdir -p "$LIMA_HOME/gurt"; echo Running > "$st"; [[ -f $y ]] || echo "vmType: vz" > "$y" ;;
  stop) echo Stopped > "$st" ;; edit) echo "  forwardX11: true" >> "$y" ;; shell) [[ $* != *" test -f "* ]] ;; esac'
must grape setup; grep -q '^limactl start --name=gurt' "$t/log" && grep -q '^limactl edit' "$t/log" && grep -q "Linux VM is ready" "$t/out" || { cat "$t/out"; fail "Grape's VM didn't get set up without a terminal"; }
must grape status; grep -qx vmonly=yes "$t/out" && grep -qx vm=Running "$t/out" || { cat "$t/out"; fail "gurt grape status"; }
[[ ! -s $t/trap ]] || { cat "$t/trap"; fail "Grape asked Homebrew for something ^"; }
chmod -R u+w "$t"; rm -rf "${t:?}"
echo "Intel Mac: apps straight from their makers (checked, never over yours, updated, removed), tools from MacPorts, no Homebrew ✅"
