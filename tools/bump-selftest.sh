#!/usr/bin/env bash
# the bump bot against a pretend GitHub API (files) and real release downloads, in a throwaway copy of the repo:
#   jq 1.8.0 → 1.8.1 (both CPUs, checksums = the real files'), a release missing the recipe's file (left alone, listed)
#   tools/bump-selftest.sh
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d)
mkdir -p "$t/repo/tools" "$t/repo/packages/jq" "$t/repo/packages/fake" "$t/api/repos/jqlang/jq/releases" "$t/api/repos/x/fake/releases"
cp "$root/tools/bump.py" "$t/repo/tools/"; cp "$root/gurt" "$root/deps.map" "$t/repo/"
sed 's/^pkgver=.*/pkgver=1.8.0/; s/^pkgrel=.*/pkgrel=3/' "$root/packages/jq/GURTBUILD" > "$t/repo/packages/jq/GURTBUILD"
echo '{"tag_name":"jq-1.8.1"}' > "$t/api/repos/jqlang/jq/releases/latest"
printf '%s\n' 'pkgname=fake' 'pkgver=1.0.0' 'pkgrel=1' 'arch=(x86_64)' 'url="https://github.com/x/fake"' \
  'source=("https://github.com/x/fake/releases/download/v$pkgver/fake.tar.gz")' \
  'sha256sums=(1111111111111111111111111111111111111111111111111111111111111111)' > "$t/repo/packages/fake/GURTBUILD"
echo '{"tag_name":"v1.2.0"}' > "$t/api/repos/x/fake/releases/latest"
cp "$t/repo/packages/fake/GURTBUILD" "$t/fake.before"
( cd "$t/repo" && git init -q && git add -A && git -c user.name=t -c user.email=t@t commit -qm init )
GURT_BUMP_API="file://$t/api" python3 "$t/repo/tools/bump.py" --write | tee "$t/out.txt"
fail() { echo "::error::$*"; exit 1; }
j=$t/repo/packages/jq
grep -qx 'pkgver=1.8.1' "$j/GURTBUILD" && grep -qx 'pkgrel=1' "$j/GURTBUILD" || fail "jq's pkgver / pkgrel weren't bumped"
for a in amd64:x86_64 arm64:aarch64; do
  want=$(curl -fsSL "https://github.com/jqlang/jq/releases/download/jq-1.8.1/jq-linux-${a%%:*}" | sha256sum | cut -d' ' -f1)
  grep -q "^sha256sums_${a#*:}=('$want')" "$j/GURTBUILD" || fail "jq's ${a#*:} sum isn't the real file's ($want)"
done
grep -qx 'pkgver = 1.8.1' "$j/.gurtinfo" || fail "jq's .gurtinfo wasn't regenerated"
cmp -s "$t/fake.before" "$t/repo/packages/fake/GURTBUILD" || fail "a release without the recipe's file still changed the recipe"
grep -q '🙋 fake' "$t/out.txt" || fail "the bot didn't say it left fake for a human"
echo "bump bot ✅ ($t)"
