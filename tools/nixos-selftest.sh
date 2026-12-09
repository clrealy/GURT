#!/usr/bin/env bash
# gurt's NixOS side, on any Linux (CI's lint job): a pretend NixOS (an os-release that says nixos, a fake `nix` that
# knows a few nixpkgs packages, a fake appimage-run, a fake root). the real nix + appimage-run run in CI's nixos job.
#   tools/nixos-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
repo=$(cd "$(dirname "$gurt")" && pwd)
t=$(mktemp -d)
mkdir -p "$t/bin" "$t/root" "$t/home/.nix-profile" "$t/profile/bin"
touch "$t/home/.nix-profile/manifest.json"   # a `nix profile` profile
printf 'NAME=NixOS\nID=nixos\n' > "$t/os-release"
cat > "$t/bin/nix" <<EOF
#!/bin/sh
# a pretend nix: nixpkgs has jq and appimage-run, \`profile add\` puts a command in the pretend profile
echo "nix \$*" >> "$t/nix.log"
case " \$* " in *" build "*)   # nix build --out-link L nixpkgs#attr: a pretend store path (glibc.out has the loader)
  while [ \$# -gt 0 ]; do case \$1 in --out-link) link=\$2; shift ;; nixpkgs\#*) attr=\${1#nixpkgs#} ;; esac; shift; done
  st="$t/store/\$attr"; mkdir -p "\$st/lib" "\$st/bin"
  [ "\$attr" = glibc.out ] && : > "\$st/lib/ld-linux-x86-64.so.2"
  [ "\$attr" = patchelf.out ] && cp "$t/bin/patchelf.fake" "\$st/bin/patchelf"
  [ "\$attr" = alsa-utils.out ] && printf '#!/bin/sh\ncat >/dev/null\n' > "\$st/bin/aplay" && chmod 755 "\$st/bin/aplay"
  ln -sfn "\$st" "\$link"; exit 0 ;;
esac
for a; do case \$a in
  *currentSystem*) echo x86_64-linux; exit 0 ;;
  *'"jq"'*) printf '1.8.1\tfree\tLightweight and flexible command-line JSON processor'; exit 0 ;;
  *'"appimage-run"'*) printf '0\tfree\tRun AppImages on NixOS'; exit 0 ;;
  *splitString*) exit 0 ;;
  nixpkgs\#*) n=\${a#nixpkgs#}; printf '#!/bin/sh\necho %s ran\n' "\$n" > "$t/profile/bin/\$n"; chmod 755 "$t/profile/bin/\$n" ;;
esac; done
exit 0
EOF
printf '#!/bin/sh\nexit 1\n' > "$t/bin/nix-instantiate"   # no channels: the flake registry's nixpkgs
cat > "$t/bin/patchelf.fake" <<'EOF2'
#!/bin/sh
# a pretend patchelf: writes the interpreter it was given into the file itself (so it moves with it)
case $1 in
  --print-interpreter) i=$(sed -n 's/^#interp://p' "$2" | tail -n1); [ -n "$i" ] && echo "$i" ;;
  --set-interpreter) i=$2; shift 2; while [ $# -gt 1 ]; do shift; done; echo "#interp:$i" >> "$1" ;;
esac
EOF2
chmod 755 "$t/bin/patchelf.fake"
cat > "$t/bin/appimage-run.real" <<EOF
#!/bin/sh
# a pretend appimage-run: -x <dir> <file> unpacks (a menu entry + an icon), anything else "runs" it
if [ "\$1" = -x ]; then mkdir -p "\$2"; printf '[Desktop Entry]\nType=Application\nName=Fake\nExec=AppRun\nIcon=fake\n' > "\$2/fake.desktop"; : > "\$2/fake.png"; exit 0; fi
echo "appimage-run \$*"
EOF
chmod 755 "$t/bin/nix" "$t/bin/nix-instantiate" "$t/bin/appimage-run.real"
export PATH="$t/profile/bin:$t/bin:$PATH" HOME="$t/home" NIXOS_OS_RELEASE="$t/os-release" NIXOS_MARKER="$t/none" \
  GURT_ROOT="$t/root" GURT_REPO_DIR="$repo" GURT_CACHE="$t/cache" XDG_CONFIG_HOME="$t/home/.config" XDG_DATA_HOME="$t/home/.local/share" \
  GURT_NO_WIZARD=1 GURT_PLAIN=1
fail() { echo "::error::$*"; exit 1; }

"$gurt" __paths | tee "$t/paths.txt"
grep -qx 'pm=nixos' "$t/paths.txt" && grep -qx 'nixos=yes' "$t/paths.txt" || fail "NixOS wasn't detected"

# a Main GURT app nixpkgs has: from nixpkgs, into your profile
"$gurt" -y install jq
grep -q 'nixpkgs#jq' "$t/nix.log" || fail "jq didn't come from nixpkgs"
"$gurt" list | grep -q 'nix/jq' || fail "gurt doesn't list nix/jq"
[[ ! -e $t/root/usr/local/bin/jq ]] || fail "jq's Linux download got installed anyway"

# an AppImage: appimage-run fetched from nixpkgs, the command runs it through appimage-run, the menu entry is there
printf '#!/bin/sh\necho hi\n' > "$t/Fake.AppImage"; chmod 755 "$t/Fake.AppImage"
mv "$t/bin/appimage-run.real" "$t/profile/bin/appimage-run.later"   # not installed yet
sed -i "s|nixpkgs#\\*) n=|nixpkgs#appimage-run) cp $t/profile/bin/appimage-run.later $t/profile/bin/appimage-run ;; nixpkgs#*) n=|" "$t/bin/nix"
"$gurt" -y install "$t/Fake.AppImage"
grep -q 'nixpkgs#appimage-run' "$t/nix.log" || fail "appimage-run didn't come from nixpkgs"
w=$(find "$t/root" -path '*/bin/*' -name 'fake*' -type f | head -n1)
[[ -n $w ]] && grep -q '^exec appimage-run ' "$w" || fail "the AppImage's command doesn't go through appimage-run ($w)"
[[ -n $(find "$t/root" -name 'gurt-*.desktop') ]] || fail "the AppImage has no menu entry"
[[ -n $(find "$t/root/opt/gurt" -name '*.AppImage') && -z $(find "$t/root/usr" -name '*.AppImage' 2>/dev/null) ]] ||
  fail "the AppImage isn't in /opt/gurt (appimage-run puts its own /usr over the real one, so it'd vanish)"
grep -q '^exec appimage-run "/opt/gurt/' "$w" || fail "the AppImage's command doesn't point into /opt/gurt"

# GURT's app: a copy with nixpkgs' loader (glibc.out's ld-linux) patched in, and that loader really exists
printf '#!/bin/sh\necho gurt-app\n' > "$t/gurt-app-x86_64"; chmod 755 "$t/gurt-app-x86_64"
a=$(GURT_APP="$t/gurt-app-x86_64" "$gurt" __app-path)
i=$(sed -n 's/^#interp://p' "$a" | tail -n1)
[[ $i == "$t"/store/glibc.out/lib/ld-linux-* && -e $i ]] || fail "the patched app's loader is '$i' (it has to be glibc.out's ld-linux, and exist)"
grep -q 'nixpkgs#libx11.out' "$t/nix.log" || fail "the app's X11 library didn't come from nixpkgs' libx11"

# its sounds + music: no player on your PATH → gurt gui hands the app nixpkgs' (no PipeWire / Pulse here: ALSA's aplay)
if ! command -v paplay >/dev/null && ! command -v pw-cat >/dev/null && ! command -v aplay >/dev/null; then
  printf '#!/bin/sh\ncommand -v aplay > "%s/player.txt"\n' "$t" > "$t/gurt-app-x86_64"; chmod 755 "$t/gurt-app-x86_64"; touch -d '+1 min' "$t/gurt-app-x86_64"
  DISPLAY=:99 GURT_APP="$t/gurt-app-x86_64" "$gurt" gui >/dev/null 2>&1 || true
  grep -q "$t/cache/app/nixos/bin/aplay" "$t/player.txt" 2>/dev/null || fail "GURT's app didn't get a sound player on NixOS ($(cat "$t/player.txt" 2>/dev/null))"
  grep -q 'nixpkgs#alsa-utils.out' "$t/nix.log" || fail "aplay didn't come from nixpkgs"
fi

# other distros' apps go in a Pond (a mirror that isn't there: this only checks the way there, CI's nixos job does it for real)
APT_MIRROR="file://$t/no-mirror" "$gurt" -y install apt/hello >"$t/out.txt" 2>&1 || true
grep -q 'apt/hello goes in the Pond' "$t/out.txt" || { cat "$t/out.txt"; fail "apt/hello didn't go to a Pond on NixOS"; }
[[ -f $t/root/var/lib/pond/apt/.pond && -L $t/root/var/lib/pond/apt/lib64 ]] || fail "the Pond wasn't laid out like Debian"
[[ -f $t/root/var/lib/pond/apt/usr/lib/locale/locale-archive ]] || fail "the Pond has no stand-in for your locales"
"$gurt" pond list > "$t/out.txt"; grep -q 'Debian (apt/)' "$t/out.txt" || fail "gurt pond list doesn't show the Pond"
if "$gurt" pond run debian nope 2>"$t/err.txt"; then fail "pond run ran a command the Pond doesn't have"; fi
grep -q 'Debian Pond has no nope' "$t/err.txt" || { cat "$t/err.txt"; fail "pond run didn't say what's missing"; }
"$gurt" -y pond remove debian >/dev/null; [[ ! -e $t/root/var/lib/pond/apt ]] || fail "gurt pond remove left the Pond"
AUR_URL="file://$t/no-aur" PACMAN_MIRROR="file://$t/no-mirror" "$gurt" -y install aur/yay >"$t/out.txt" 2>&1 || true
grep -q 'aur/yay goes in the Pond' "$t/out.txt" || { cat "$t/out.txt"; fail "aur/yay didn't go to the Arch Pond on NixOS"; }
[[ -L $t/root/var/lib/pond/pacman/lib64 ]] || fail "the Arch Pond wasn't laid out like Arch"
"$gurt" -y pond remove arch >/dev/null
# what can't go on NixOS says so (and installs nothing)
if GENTOO_BINHOST="file://$t/no-mirror" "$gurt" -y install gentoo/hello 2>"$t/err.txt"; then fail "NixOS installed gentoo/hello"; fi
grep -q "can't go on NixOS" "$t/err.txt" || { cat "$t/err.txt"; fail "gentoo/hello's refusal didn't say why"; }
if ! command -v flatpak >/dev/null; then
  if "$gurt" -y install flatpak/org.gnome.Boxes 2>"$t/err.txt"; then fail "flatpak/ worked without Flatpak"; fi
  grep -q 'services.flatpak.enable = true;' "$t/err.txt" || { cat "$t/err.txt"; fail "flatpak/ didn't name the config line"; }
fi
# programs.gurt.apps (the flake's module runs gurt __declare): jq is installed already, so the list adopts it;
# then the list owns it (gurt remove points at the config), and taking it off the list removes it
printf 'jq\n# comment\n' > "$t/apps"
"$gurt" -y __declare "$t/apps" > "$t/out.txt" 2>&1 || { cat "$t/out.txt"; fail "__declare failed"; }
grep -q $'^jq\tnix:jq$' "$t/root/var/lib/gurt/declared" || { cat "$t/root/var/lib/gurt/declared" "$t/out.txt"; fail "__declare didn't remember jq"; }
if "$gurt" -y remove nix/jq 2>"$t/err.txt"; then fail "gurt remove took an app programs.gurt.apps lists"; fi
grep -q 'programs.gurt.apps' "$t/err.txt" || { cat "$t/err.txt"; fail "the refusal didn't name programs.gurt.apps"; }
: > "$t/apps"; "$gurt" -y __declare "$t/apps" > "$t/out.txt" 2>&1 || { cat "$t/out.txt"; fail "__declare (empty) failed"; }
grep -q "jq isn't in programs.gurt.apps anymore" "$t/out.txt" || { cat "$t/out.txt"; fail "jq wasn't removed"; }
[[ ! -e $t/root/var/lib/gurt/declared && ! -d $t/root/var/lib/gurt/local/nix:jq ]] || fail "jq (or the list's record) stayed"
echo "NixOS: nixpkgs first, AppImages through appimage-run, other distros in a Pond, the rest says why ✅ ($t)"
