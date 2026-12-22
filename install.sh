#!/bin/sh
# gurt installer — works on any distro with sh + git
# GURTSetupWizard.exe runs this inside WSL (people install with the GURTSetupWizard downloads, not this)
set -eu
REPO="${GURT_REPO_URL:-https://github.com/clrealy/GURT.git}"
# AerynOS: moss swaps in a whole new /usr (/usr/local too) on every update, so gurt lives in /opt/gurt there
AERYN=""
if command -v moss >/dev/null && { [ -f /usr/.stateID ] || { [ -r /etc/os-release ] && (. /etc/os-release; case " ${ID:-} ${ID_LIKE:-} " in *" aerynos "*|*" serpentos "*) exit 0 ;; *) exit 1 ;; esac); }; }; then AERYN=1; fi
# icontd: installed from its installer, as root inside arch-chroot (no systemd, no session, nobody to ask). gurt goes to
# /usr/bin/gurt (icontd moves it to /usr/lib/icontd/bin itself), and nothing here asks or starts anything
ICONTD=""
if [ "$(sed -n 's/^ID=//p' /etc/os-release 2>/dev/null | tr -d "\"'")" = icontd ]; then ICONTD=1; fi
# NixOS: gurt and what it installs live in /opt/gurt too (appimage-run puts its own /usr over the real one)
NIXOS=""; if [ -e /etc/NIXOS ] || grep -qs '^ID="\{0,1\}nixos' /etc/os-release; then NIXOS=1; fi
if [ -n "$AERYN" ] || [ -n "$NIXOS" ]; then BIN="${GURT_BIN:-/opt/gurt/bin}"; SHARE="${GURT_SHARE:-/opt/gurt/share/gurt}"
elif [ -n "$ICONTD" ]; then BIN="${GURT_BIN:-/usr/bin}"; SHARE="${GURT_SHARE:-/usr/share/gurt}"; GURT_WIZARD=0
else BIN="${GURT_BIN:-/usr/local/bin}"; SHARE="${GURT_SHARE:-/usr/local/share/gurt}"; fi
say() { printf '\033[32m==>\033[0m %s\n' "$*"; }
die() { printf '\033[31m==> nah:\033[0m %s\n' "$*" >&2; exit 1; }
# 🍎 macOS: Homebrew does the heavy lifting, and Homebrew's folder is yours (no sudo). gurt goes next to Homebrew's
# commands, GURT's app into ~/Applications. Intel Macs: Homebrew's installer refuses them, so MacPorts does it there
# (set up here when it's missing, needs your password), and gurt goes to /usr/local
if [ "$(uname -s)" = Darwin ]; then
  BREWBIN=""; for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do if [ -x "$b" ]; then BREWBIN=$b; break; fi; done
  PORTBIN=""; [ -x /opt/local/bin/port ] && PORTBIN=/opt/local/bin/port
  [ "$(uname -m)" = x86_64 ] && [ -n "$PORTBIN" ] && BREWBIN=""
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  W=""   # what writing to gurt's folder takes
  if [ -n "$BREWBIN" ]; then
    PFX=$("$BREWBIN" --prefix); GIT="$PFX/bin/git"
    say "getting what gurt needs from Homebrew (bash 5, GNU's tools, git)"
    "$BREWBIN" install bash coreutils gnu-sed gnu-tar findutils grep gawk git >/dev/null || die "Homebrew couldn't install gurt's tools"
  elif [ -n "$PORTBIN" ] || [ "$(uname -m)" = x86_64 ]; then
    if [ -z "$PORTBIN" ]; then
      if ! xcode-select -p >/dev/null 2>&1; then
        xcode-select --install >/dev/null 2>&1 || true
        die "macOS is asking to install Apple's Command Line Tools: click Install, wait until it's done, then run this again"
      fi
      say "this is an Intel Mac: Homebrew doesn't do those anymore, so gurt uses MacPorts. getting it (macOS asks for your password)"
      os=$(sw_vers -productVersion | cut -d. -f1)
      case $os in 11) nm=BigSur ;; 12) nm=Monterey ;; 13) nm=Ventura ;; 14) nm=Sonoma ;; 15) nm=Sequoia ;; 26) nm=Tahoe ;; *) die "no MacPorts for macOS $os here: https://www.macports.org/install.php, then run this again" ;; esac
      mv=$(curl -fsSL -o /dev/null -w '%{url_effective}' https://github.com/macports/macports-base/releases/latest | sed 's|.*/v||')
      curl -fL --progress-bar -o "$tmp/macports.pkg" "https://github.com/macports/macports-base/releases/download/v$mv/MacPorts-$mv-$os-$nm.pkg" || die "couldn't download MacPorts $mv: https://www.macports.org/install.php, then run this again"
      pkgutil --check-signature "$tmp/macports.pkg" | grep -q 'signed by a developer certificate issued by Apple' || die "MacPorts' installer isn't signed like it should be, not running it"
      sudo installer -pkg "$tmp/macports.pkg" -target / >/dev/null || die "macOS's installer couldn't install MacPorts"
      PORTBIN=/opt/local/bin/port; [ -x "$PORTBIN" ] || die "MacPorts didn't end up in /opt/local"
    fi
    PFX=/usr/local; GIT=/opt/local/bin/git; W=sudo
    say "getting what gurt needs from MacPorts (bash 5, GNU's tools, git): the first time takes a few minutes"
    "$PORTBIN" -q info --version bash >/dev/null 2>&1 || sudo "$PORTBIN" -q selfupdate || die "MacPorts couldn't get its list of ports"
    sudo "$PORTBIN" -N -q install bash coreutils gsed gnutar findutils grep gawk git || die "MacPorts couldn't install gurt's tools"
  else die "gurt on macOS needs Homebrew first: https://brew.sh (one line in Terminal), then run this again"; fi
  say "grabbing gurt"
  "$GIT" clone -q --depth 1 "$REPO" "$tmp/gurt" || die "couldn't download gurt"
  $W mkdir -p "$PFX/bin" "$PFX/share/gurt"
  $W install -m755 "$tmp/gurt/gurt" "$PFX/bin/gurt"
  for f in deps.map vibes.map gh-only.map keys.map packs.map; do $W install -m644 "$tmp/gurt/$f" "$PFX/share/gurt/$f"; done
  $W install -m644 "$tmp/gurt/assets/wilhelm.mp3" "$PFX/share/gurt/wilhelm.mp3"
  $W install -m644 "$tmp/gurt/site/assets/apple-touch-icon.png" "$PFX/share/gurt/gurt.png"
  say "gurt installed to $PFX/bin/gurt 🦆"
  # GURT's app (Apple Silicon + Intel), from the latest release, checked against the release's SHA256SUMS
  u=https://github.com/clrealy/GURT/releases/latest/download
  if curl -fsSL -o "$tmp/app.zip" "$u/GURT-macos.zip" 2>/dev/null && curl -fsSL -o "$tmp/sums" "$u/SHA256SUMS" 2>/dev/null &&
     [ "$(shasum -a 256 "$tmp/app.zip" | cut -d' ' -f1)" = "$(awk '$2 == "GURT-macos.zip" { print $1 }' "$tmp/sums")" ]; then
    mkdir -p "$HOME/Applications" && rm -rf "$HOME/Applications/GURT.app" "$HOME/Applications/Grape.app" && ditto -x -k "$tmp/app.zip" "$HOME/Applications" &&
      say "GURT's app is in your Applications folder 🖥️ (and Grape 🍇, for Linux apps: gurt grape)"
  else
    say "couldn't grab GURT's app right now (gurt gui gets it later)"
  fi
  "$PFX/bin/gurt" yo
  case "${GURT_WIZARD:-1}" in 0|no|off|false) echo "next: gurt install firefox · gurt gui"; exit 0 ;; esac
  if [ -d "$HOME/Applications/GURT.app" ]; then say "🧙 opening the GURT Setup Wizard"; open -a "$HOME/Applications/GURT.app" --args --gurt "$PFX/bin/gurt" --wizard || true; fi
  echo "next: gurt install firefox · gurt gui"
  exit 0
fi
# ChromeOS itself (developer mode / Brunch, with Chromebrew): /usr/local is yours and the rest is read-only, so no sudo
CROS=""; grep -qs '^CHROMEOS_RELEASE_NAME=' /etc/lsb-release && [ ! -e /dev/.cros_milestone ] && CROS=1
if [ "$(id -u)" -eq 0 ] || { [ -n "$CROS" ] && [ -w /usr/local ]; }; then SUDO=""; elif command -v sudo >/dev/null; then SUDO=sudo; elif command -v doas >/dev/null; then SUDO=doas; else die "need sudo or doas"; fi
# 😈 the BSDs: bash, GNU's tools (gurt finds them by their g-names: gsed, gtar…), git and curl from the BSD's own
# packages, then gurt goes to /usr/local/bin (BSD's install has no -D, so the folders get made first)
case $(uname -s) in FreeBSD|DragonFly|MidnightBSD|OpenBSD|NetBSD)
  OS=$(uname -s)
  case $OS in
    OpenBSD) say "getting what gurt needs from OpenBSD's packages (bash, GNU's tools, git, curl, python3)"
             $SUDO pkg_add -I bash coreutils gsed gtar-- ggrep findutils gawk gmake git curl python%3 || die "pkg_add couldn't install gurt's tools" ;;
    NetBSD)  if ! command -v pkgin >/dev/null; then
               say "setting up pkgin (NetBSD's binary packages)"
               # the folders are quarterlies (11.0_2026Q3), built for a branch's .0 release: the newest one there is
               u="https://cdn.NetBSD.org/pub/pkgsrc/packages/NetBSD/$(uname -p)"; r=$(uname -r); v=""
               l=$(ftp -o - "$u/" 2>/dev/null || true)
               for b in "$r" "${r%%.*}.0"; do [ -n "$v" ] || v=$(printf '%s\n' "$l" | grep -oE "${b}_[0-9]{4}Q[0-9]" | sort | tail -n 1); done
               PKG_PATH="$u/${v:-${r%%.*}.0}/All"; export PKG_PATH
               $SUDO env PKG_PATH="$PKG_PATH" pkg_add pkgin || die "couldn't install pkgin"
               echo "$PKG_PATH" | $SUDO tee /usr/pkg/etc/pkgin/repositories.conf >/dev/null
               $SUDO pkgin -y update || true
             fi
             say "getting what gurt needs from pkgsrc (bash, GNU's tools, git, curl, python3)"
             $SUDO pkgin -y install bash coreutils gsed gtar grep findutils gawk gmake git curl python311 || die "pkgin couldn't install gurt's tools" ;;
    *)       say "getting what gurt needs from pkg (bash, GNU's tools, git, curl, python3)"
             $SUDO env ASSUME_ALWAYS_YES=yes pkg bootstrap -y >/dev/null 2>&1 || true
             $SUDO env ASSUME_ALWAYS_YES=yes pkg install -y bash coreutils gsed gtar gnugrep findutils gawk gmake git curl python3 || die "pkg couldn't install gurt's tools" ;;
  esac
  PATH="$PATH:/usr/local/bin:/usr/pkg/bin"; export PATH
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  say "grabbing gurt"
  git clone -q --depth 1 "$REPO" "$tmp/gurt" || die "couldn't download gurt"
  $SUDO mkdir -p "$BIN" "$SHARE"
  $SUDO install -m755 "$tmp/gurt/gurt" "$BIN/gurt"
  for f in deps.map vibes.map gh-only.map keys.map packs.map; do $SUDO install -m644 "$tmp/gurt/$f" "$SHARE/$f"; done
  $SUDO install -m644 "$tmp/gurt/assets/wilhelm.mp3" "$SHARE/wilhelm.mp3"
  $SUDO install -m644 "$tmp/gurt/site/assets/apple-touch-icon.png" "$SHARE/gurt.png"
  [ -f /etc/gurt.conf ] || $SUDO install -m644 "$tmp/gurt/gurt.conf" /etc/gurt.conf
  say "gurt installed to $BIN/gurt 🦆"
  case $OS in FreeBSD) say "Linux apps run through FreeBSD's Linux layer (the first one sets it up). GURT's app: install rust, then gurt gui builds it" ;;
              *) say "$OS runs its own programs: gurt builds apps from source here. GURT's app: install rust, then gurt gui builds it" ;; esac
  "$BIN/gurt" yo
  echo "next: gurt install <app> · gurt search <name> · gurt setup"
  exit 0 ;;
esac
command -v bash >/dev/null || die "install bash first, then rerun"
if ! command -v git >/dev/null && ! command -v curl >/dev/null; then
  { [ -n "$NIXOS" ] && die "NixOS: run it with git around: nix-shell -p git curl --run 'sh install.sh'"; } || die "install git (or curl) first, then rerun"
fi
tar --version 2>/dev/null | grep -q GNU || die "gurt needs GNU tar (Alpine: apk add tar)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
say "grabbing gurt"
if command -v git >/dev/null; then git clone -q --depth 1 "$REPO" "$tmp/gurt"
else   # no git (ChromeOS itself): GitHub's tarball
  mkdir -p "$tmp/gurt"
  curl -fsSL "${GURT_TARBALL:-https://github.com/clrealy/GURT/archive/refs/heads/main.tar.gz}" | tar -xz -C "$tmp/gurt" --strip-components=1 || die "couldn't download gurt"
fi
$SUDO install -Dm755 "$tmp/gurt/gurt" "$BIN/gurt"
$SUDO install -Dm644 "$tmp/gurt/deps.map" "$SHARE/deps.map"
$SUDO install -Dm644 "$tmp/gurt/vibes.map" "$SHARE/vibes.map"
$SUDO install -Dm644 "$tmp/gurt/gh-only.map" "$SHARE/gh-only.map"
$SUDO install -Dm644 "$tmp/gurt/keys.map" "$SHARE/keys.map"
$SUDO install -Dm644 "$tmp/gurt/packs.map" "$SHARE/packs.map"
$SUDO install -Dm644 "$tmp/gurt/assets/wilhelm.mp3" "$SHARE/wilhelm.mp3"
$SUDO install -Dm644 "$tmp/gurt/site/assets/apple-touch-icon.png" "$SHARE/gurt.png"
[ -n "$CROS" ] || [ -f /etc/gurt.conf ] || $SUDO install -Dm644 "$tmp/gurt/gurt.conf" /etc/gurt.conf   # ChromeOS: /etc is read-only
say "gurt installed to $BIN/gurt 🦆"
if [ -n "$NIXOS" ]; then   # NixOS doesn't look in /opt/gurt by itself
  "$BIN/gurt" __nixos-env && say "NixOS ❄️: gurt lives in /opt/gurt, on your PATH from your next login (/etc/profile.local). apps come from nixpkgs first, AppImages run through appimage-run"
fi
if [ -n "$AERYN" ]; then   # /opt/gurt on PATH (and the library path + app menu) for every login
  "$BIN/gurt" __aeryn-env && say "AerynOS: gurt lives in /opt/gurt (moss replaces /usr on every update). open a new terminal to use it"
fi
# GURT's app (a native window) for your CPU, from the latest release, checked against the release's SHA256SUMS.
# no luck (offline, an unusual CPU)? gurt gui gets it later
LIB="${GURT_LIB:-$(dirname "$BIN")/lib/gurt}"
case $(uname -m) in x86_64|amd64) A=x86_64 ;; aarch64|arm64) A=aarch64 ;; *) A="" ;; esac
if [ -n "$A" ] && command -v curl >/dev/null && command -v sha256sum >/dev/null; then
  u=https://github.com/clrealy/GURT/releases/latest/download
  if curl -fsSL -o "$tmp/app" "$u/gurt-app-$A" 2>/dev/null && curl -fsSL -o "$tmp/sums" "$u/SHA256SUMS" 2>/dev/null &&
     [ "$(sha256sum "$tmp/app" | cut -d' ' -f1)" = "$(awk -v f="gurt-app-$A" '$2 == f { print $1 }' "$tmp/sums")" ]; then
    $SUDO install -Dm755 "$tmp/app" "$LIB/gurt-app-$A" && say "GURT's app installed too 🖥️"
  else
    say "couldn't grab GURT's app right now (gurt gui gets it later)"
  fi
fi
"$BIN/gurt" yo
# Donk OS 🫏 runs on gurt, so gurt sets up the utilities apps need right away (everywhere else: gurt utils)
if [ -r /etc/os-release ] && (. /etc/os-release; case " ${ID:-} ${ID_LIKE:-} " in *" donkos "*|*" donk "*) exit 0 ;; *) exit 1 ;; esac); then
  say "Donk OS detected 🫏 installing the utilities apps need"
  "$BIN/gurt" -y utils || say "couldn't get every utility, run: gurt utils"
fi

# 🧙 the setup wizard: installing gurt = setting it up. GURT_WIZARD=0 skips it (scripts, CI, the website's one-liners)
case "${GURT_WIZARD:-1}" in 0|no|off|false)
  echo "next: gurt setup (the setup wizard) · or: gurt search · gurt gui"; exit 0 ;;
esac
if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && [ "$(id -u)" -ne 0 ]; then
  say "🧙 setting up the GURT app (its own window + a menu entry)"
  "$BIN/gurt" gui --setup </dev/tty || say "GURT's app didn't set up this time (gurt gui --setup tries again)"
  say "🧙 opening the GURT Setup Wizard"
  if command -v setsid >/dev/null; then setsid "$BIN/gurt" gui --wizard >/dev/null 2>&1 &
  else nohup "$BIN/gurt" gui --wizard >/dev/null 2>&1 & fi
  echo "  the wizard is opening in its own window 👀  (nothing showed up? run: gurt setup)"
elif [ -r /dev/tty ] && (exec </dev/tty) 2>/dev/null; then
  say "🧙 no desktop here, so the setup wizard runs right in this terminal"
  "$BIN/gurt" setup </dev/tty || echo "the wizard stopped early. run it again anytime: gurt setup"
else
  echo "next: gurt setup (the setup wizard) · or: gurt search · gurt gui"
fi
