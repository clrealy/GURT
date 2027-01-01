#!/usr/bin/env bash
# obs/ and nur/ with fakes, on any Linux with gpg:
#   NUR: a pretend nix (logs what gurt asks it) + a tiny NUR package list (file://)
#   OBS: a pretend OBS mirror (file://, a Debian_12 and an Arch build signed with a throwaway key), pretend apt / dpkg /
#        pacman / pacman-key, a fake root. the repo + key only go in after you trust the key, and come back out with the
#        project's last package
#   tools/obs-nur-selftest.sh [path to gurt]
set -euo pipefail
gurt=${1:-$(cd "$(dirname "$0")/.." && pwd)/gurt}
command -v gpg >/dev/null || { echo "obs-nur-selftest: needs gpg, skipping"; exit 0; }
command -v jq >/dev/null || { echo "obs-nur-selftest: needs jq, skipping"; exit 0; }
t=$(mktemp -d); root=$t/root; bin=$t/bin; log=$t/log
fail() { echo "::error::obs-nur-selftest: $*" >&2; exit 1; }
mkdir -p "$root/etc" "$bin" "$t/home" "$t/inst" "$t/out"; : > "$log"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME   # (GitHub's runners set one: these users are pretend)
export HOME="$t/home" GURT_CACHE="$t/cache" GURT_NO_WIZARD=1 GURT_PLAIN=1 GURT_HOOK_NET=0 GURT_ROOT="$root" PATH="$bin:$PATH" T_LOG=$log T_INST=$t/inst
db=$root/var/lib/gurt/local

# ── NUR ──
cat > "$bin/nix" <<'S'
#!/bin/sh
echo "nix $*" >> "$T_LOG"
case " $* " in *" profile add "*|*" profile install "*) mkdir -p "$HOME/.nix-profile"; echo '{}' > "$HOME/.nix-profile/manifest.json"; exit 0 ;;   # like nix does
  *" profile remove "*) exit 0 ;; esac
exit 1
S
cat > "$t/nur.json" <<'J'
{ "nur.repos.alice.coolthing": { "_repo": "alice", "_attr": "coolthing", "version": "1.2",
    "meta": { "description": "a cool\tthing", "homepage": "https://example.org/cool", "license": { "free": true } } },
  "nur.repos.bob.secret": { "_repo": "bob", "_attr": "secret", "version": "3", "meta": { "description": "closed one", "unfree": true } } }
J
printf '#!/bin/sh\nexit 1\n' > "$bin/nix-instantiate"   # no channels: a nix profile, like a fresh Nix
chmod +x "$bin/nix" "$bin/nix-instantiate"
export GURT_NUR_INDEX="file://$t/nur.json"
"$gurt" search nur/coolthing > "$t/out/s" 2>&1; grep -q 'nur/alice.coolthing 1.2' "$t/out/s" || { cat "$t/out/s"; fail "gurt search nur/ didn't find alice's coolthing"; }
"$gurt" info nur/alice/coolthing > "$t/out/i" 2>&1; grep -q 'https://example.org/cool' "$t/out/i" || { cat "$t/out/i"; fail "gurt info nur/ is off"; }
"$gurt" -y install nur/alice/coolthing > "$t/out/n" 2>&1 || { cat "$t/out/n" "$log"; fail "nur/alice/coolthing didn't install"; }
grep -q 'profile add github:nix-community/NUR#repos.alice.coolthing' "$log" || { cat "$log"; fail "gurt didn't ask nix for NUR's repos.alice.coolthing"; }
[[ $(sed -n 's/^pkgver = //p' "$db/nur:alice.coolthing/info") == 1.2 ]] || fail "nur:alice.coolthing isn't in the db with its version"
grep -q "nixpkgs didn't review it" "$t/out/n" || { cat "$t/out/n"; fail "it didn't say NUR is people's own packages"; }
GURT_FOSS=on "$gurt" -y foss on >/dev/null 2>&1 || true
if "$gurt" -y install nur/bob/secret > "$t/out/f" 2>&1; then fail "FOSS-only mode let a closed NUR package in"; fi
"$gurt" -y foss off >/dev/null 2>&1 || true
"$gurt" -y remove nur/alice.coolthing > "$t/out/r" 2>&1 || { cat "$t/out/r"; fail "nur/ remove failed"; }
grep -q 'profile remove coolthing' "$log" && [[ ! -d $db/nur:alice.coolthing ]] || { cat "$log"; fail "nur/ remove didn't take it out of the profile + db"; }
if "$gurt" -y install nur/not-a-name > "$t/out/b" 2>&1; then fail "nur/not-a-name was taken as a NUR name"; fi

# ── nixpkgs: the list GURT makes, no nix needed to search it ──
mkdir "$t/lists"; printf 'btop\t1.4\tfree\ta monitor of resources\npython3Packages.btop\t0.1\tfree\tbindings\nspotify\t1\tclosed\tmusic\n' | gzip > "$t/lists/nixpkgs.tsv.gz"
printf 'games/0ad\t0.27\topenSUSE_Tumbleweed\ta strategy game\ngames/zeroad\t1\tDebian_12\t0ad, for Debian\ntools/btop\t1.4\tDebian_12,openSUSE_Tumbleweed\ta monitor\n' | gzip > "$t/lists/obs.tsv.gz"
export GURT_LISTS_URL="file://$t/lists"
mv "$bin/nix" "$t/nix"; "$gurt" search nix/btop > "$t/out/x" 2>&1 || { cat "$t/out/x"; fail "gurt search nix/btop needs nix"; }; mv "$t/nix" "$bin/nix"
[[ $(grep -c '^nix/' "$t/out/x") == 2 && $(grep -m1 '^nix/' "$t/out/x") == "nix/btop 1.4" ]] || { cat "$t/out/x"; fail "gurt search nix/btop is off"; }
"$gurt" search nix/spotify > "$t/out/x" 2>&1; grep -q 'closed source' "$t/out/x" || { cat "$t/out/x"; fail "a closed nixpkgs app isn't labeled"; }
for s in nix nur obs; do GURT_OBS_WEB="file://$t" "$gurt" sync "$s" > "$t/out/x" 2>&1 && grep -q "packages in $s" "$t/out/x" || { cat "$t/out/x"; fail "gurt sync $s failed"; }; done

# ── OBS ──
export GNUPGHOME=$t/gnupg; mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --passphrase '' --quick-gen-key 'home:alice OBS Project <home:alice@build.opensuse.org>' rsa2048 sign never 2>/dev/null
m=$t/obs; deb=$m/home:/alice/Debian_12; arch=$m/home:/alice/Arch/$(uname -m)
mkdir -p "$deb" "$arch" "$m/home:/nobuild/Fedora_41/repodata" "$m/home:/nokey/Debian_12"
echo 'Origin: obs://build.opensuse.org/home:alice/Debian_12' > "$deb/Release"; gpg --batch --armor --export > "$deb/Release.key"
echo 'Origin: no key here' > "$m/home:/nokey/Debian_12/Release"
echo db > "$arch/home_alice_Arch.db"; gpg --batch --armor --export > "$arch/home_alice_Arch.key"
gpg --batch --quiet --export > "$t/trusted.gpg"; unset GNUPGHOME   # gurt checks the key with its own gpg home
mkdir -m 700 "$t/gpghome"; export GNUPGHOME=$t/gpghome
printf 'ID=debian\nVERSION_ID="12"\n' > "$t/debian-release"
cat > "$bin/apt-get" <<'S'
#!/bin/sh
echo "apt-get $*" >> "$T_LOG"
for a; do case $a in install|remove) op=$a ;; -*|*=*) ;; *) [ -n "${op:-}" ] && { if [ "$op" = install ]; then touch "$T_INST/$a"; else rm -f "$T_INST/$a"; fi; } ;; esac; done
exit 0
S
cat > "$bin/dpkg-query" <<'S'
#!/bin/sh
for a; do n=$a; done; [ -e "$T_INST/$n" ] && { printf 'install ok installed'; exit 0; }; exit 1
S
printf '#!/bin/sh\necho "  Candidate: 1.0-1"\n' > "$bin/apt-cache"
chmod +x "$bin"/*
export GURT_PM=apt GURT_OBS_MIRROR="file://$m" GURT_OBS_OS_RELEASE="$t/debian-release"
lst=$root/etc/apt/sources.list.d/gurt-obs-home_alice.list
# the search: what's built for this distro first, then people's home: projects from the website's own search
mkdir "$t/web"; echo '<a href="/package/show/home:alice/0ad">x</a> <a href="/package/show/games/0ad">y</a>' > "$t/web/search"
GURT_OBS_WEB="file://$t/web" "$gurt" search obs/0ad > "$t/out/s" 2>&1 || { cat "$t/out/s"; fail "gurt search obs/ failed"; }
grep -q '^obs/games/zeroad 1' "$t/out/s" && grep -q '^obs/games/0ad 0.27' "$t/out/s" && grep -q 'not built for your distro' "$t/out/s" && [[ $(grep '^obs/' "$t/out/s" | head -1) == obs/games/zeroad* ]] || { cat "$t/out/s"; fail "gurt search obs/0ad is off"; }
[[ $("$gurt" obs key home:alice/coolapp 2>/dev/null) =~ ^[0-9A-F]{40}$'\t''home:alice OBS Project' ]] || { "$gurt" obs key home:alice; fail "gurt obs key is off"; }
if "$gurt" -y --trust-key 0000000000000000000000000000000000000000 install obs/home:alice/coolapp > "$t/out/k" 2>&1 < /dev/null; then fail "another key than the one you said yes to got in"; fi
grep -q "isn't the one you said yes to" "$t/out/k" || { cat "$t/out/k"; fail "it didn't say the key is a different one"; }
# no trust, no repo: -y doesn't say it for you
if "$gurt" -y install obs/home:alice/coolapp > "$t/out/o1" 2>&1 < /dev/null; then fail "OBS added a key nobody trusted"; fi
grep -q 'home:alice OBS Project' "$t/out/o1" || { cat "$t/out/o1"; fail "it didn't show whose key it is"; }
[[ ! -e $lst && ! -e $T_INST/coolapp ]] || fail "the repo (or the app) went in without trusting the key"
"$gurt" -y --trust-key "$("$gurt" obs key home:alice 2>/dev/null | cut -f1)" install obs/home:alice/coolapp > "$t/out/o2" 2>&1 || { cat "$t/out/o2" "$log"; fail "obs/home:alice/coolapp didn't install"; }
grep -qx "deb \[signed-by=/etc/apt/keyrings/gurt-obs-home_alice.gpg\] file://$m/home:/alice/Debian_12/ /" "$lst" || { cat "$lst"; fail "the apt line is off"; }
gpg --batch --show-keys "$root/etc/apt/keyrings/gurt-obs-home_alice.gpg" >/dev/null 2>&1 || fail "the keyring isn't a key"
grep -q 'apt-get update -o Dir::Etc::sourcelist=sources.list.d/gurt-obs-home_alice.list' "$log" || { cat "$log"; fail "apt didn't read the new repo"; }
[[ -e $T_INST/coolapp && $(sed -n 's/^project = //p' "$db/obs:coolapp/info") == home:alice ]] || fail "coolapp isn't installed + recorded with its project"
# the project's next package: its key is trusted already, so no asking
"$gurt" -y install obs/home:alice/otherapp > "$t/out/o3" 2>&1 < /dev/null || { cat "$t/out/o3"; fail "a 2nd package from a trusted project asked again"; }
"$gurt" obs list > "$t/out/l" 2>&1; grep -q 'home:alice' "$t/out/l" || { cat "$t/out/l"; fail "gurt obs list doesn't show home:alice"; }
"$gurt" -y remove obs/coolapp > "$t/out/r1" 2>&1 || { cat "$t/out/r1"; fail "removing obs/coolapp failed"; }
[[ -e $lst ]] || fail "the repo went before its last package did"
"$gurt" -y remove obs/otherapp > "$t/out/r2" 2>&1 || { cat "$t/out/r2"; fail "removing obs/otherapp failed"; }
[[ ! -e $lst && ! -e $root/etc/apt/keyrings/gurt-obs-home_alice.gpg ]] || fail "the repo + key stayed after the project's last package"
if GURT_OBS_TRUST=1 "$gurt" -y install obs/home:nobuild/x > "$t/out/o4" 2>&1; then fail "a project with no Debian build installed"; fi
grep -q 'has no build for your distro (looked for: Debian_12)' "$t/out/o4" || { cat "$t/out/o4"; fail "no 'no build for your distro'"; }
if GURT_OBS_TRUST=1 "$gurt" -y install obs/home:nokey/x > "$t/out/o5" 2>&1; then fail "an unsigned OBS repo got added"; fi
grep -q 'no signing key' "$t/out/o5" || { cat "$t/out/o5"; fail "no unsigned-repo refusal"; }

# pacman: a [section] in pacman.conf + pacman-key
cat > "$bin/pacman" <<'S'
#!/bin/sh
echo "pacman $*" >> "$T_LOG"
for a; do n=$a; done
case $1 in -T|-Q*) [ -e "$T_INST/$n" ] ;; -S*) touch "$T_INST/$n" ;; -R*) rm -f "$T_INST/$n" ;; *) exit 0 ;; esac
S
printf '#!/bin/sh\necho "pacman-key $*" >> "$T_LOG"\n' > "$bin/pacman-key"; chmod +x "$bin/pacman" "$bin/pacman-key"
printf '[options]\nArchitecture = auto\n' > "$root/etc/pacman.conf"; printf 'ID=arch\n' > "$t/arch-release"
GURT_PM=pacman GURT_OBS_OS_RELEASE="$t/arch-release" GURT_OBS_TRUST=1 "$gurt" -y install obs/home:alice/coolapp > "$t/out/p1" 2>&1 ||
  { cat "$t/out/p1"; fail "obs/ on pacman failed"; }
grep -qx '\[home_alice_Arch\]' "$root/etc/pacman.conf" && grep -qF "Server = file://$m/home:/alice/Arch/\$arch" "$root/etc/pacman.conf" ||
  { cat "$root/etc/pacman.conf"; fail "pacman.conf didn't get home:alice's repo"; }
grep -q 'pacman-key --lsign-key' "$log" || fail "pacman-key didn't sign the key"
GURT_PM=pacman "$gurt" -y remove obs/coolapp > "$t/out/p2" 2>&1 || { cat "$t/out/p2"; fail "obs/ remove on pacman failed"; }
[[ $(cat "$root/etc/pacman.conf") == $'[options]\nArchitecture = auto' ]] || { cat -A "$root/etc/pacman.conf"; fail "pacman.conf isn't back the way it was"; }
grep -q 'pacman-key --delete' "$log" || fail "the key stayed in pacman's keyring"

# GURT keys (gurt redeem) next to the repos' signing keys: the folder is there first, then a 1.7.1 file in its place
cfg="$HOME/.config/gurt"; rp="$t/repo"; mkdir -p "$rp" "$cfg/keys"
echo "$(printf 'gurt-key:GURT-AAAA-BBBB-CCCC' | sha256sum | cut -d' ' -f1)|skin:gold|test" > "$rp/keys.map"
GURT_REPO_DIR="$rp" "$gurt" redeem gurt-aaaa-bbbb-cccc > "$t/out/k" 2>&1 || { cat "$t/out/k"; fail "gurt redeem broke next to the signing keys' folder"; }
GURT_REPO_DIR="$rp" "$gurt" __paths | grep '^unlocks=skin:gold' >/dev/null || fail "__paths doesn't tell the app about the unlock"
rm -rf "${cfg:?}/keys"; mv "$cfg/unlocked" "$cfg/keys"
GURT_REPO_DIR="$rp" "$gurt" redeem list > "$t/out/k" 2>&1; grep -q 'Golden Duck' "$t/out/k" || { cat "$t/out/k"; fail "1.7.1's unlocks got lost"; }
[[ ! -e $cfg/keys ]] || fail "the old unlocks file is still where the signing keys go"
rm -rf "${t:?}"
echo "obs/ + nur/: NUR through nix, OBS repos only after you trust the key, out again with the last package; GURT keys ✅"
