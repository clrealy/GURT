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

# what doesn't run on NixOS says so (and installs nothing)
for spec in apt/hello aur/yay; do
  if "$gurt" -y install "$spec" 2>"$t/err.txt"; then fail "NixOS installed $spec"; fi
  grep -q "don't run on NixOS" "$t/err.txt" || { cat "$t/err.txt"; fail "$spec's refusal didn't say why"; }
done
if ! command -v flatpak >/dev/null; then
  if "$gurt" -y install flatpak/org.gnome.Boxes 2>"$t/err.txt"; then fail "flatpak/ worked without Flatpak"; fi
  grep -q 'services.flatpak.enable = true;' "$t/err.txt" || { cat "$t/err.txt"; fail "flatpak/ didn't name the config line"; }
fi
echo "NixOS: nixpkgs first, AppImages through appimage-run, the rest says why ✅ ($t)"
