#!/usr/bin/env bash
# builds GURT's own packages (bell/) in dependency order, each one against the ones before it and never against the
# libraries of the distro it's built on: headers, pkg-config files and libraries come from a sysroot made of GURT's
# packages, and a package whose programs or libraries need anything else (than itself, its depends= and the C library)
# fails here. packages already in the output folder aren't built again
#   tools/bell-build.sh <out dir> [recipe…]      (default: all of them; what they depend on comes along)
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd); shift
a=$(uname -m); root=$(mktemp -d "${TMPDIR:-/tmp}/bell-sysroot.XXXXXX"); lib=usr/lib/$a-linux-gnu
declare -A deps ver state
for d in "$here"/bell/*/; do
  n=$(basename "$d"); info=$(GURT_SRC=bell "$here/gurt" srcinfo "$d")
  ver[$n]=$(sed -n 's/^pkgver = //p' <<<"$info")-$(sed -n 's/^pkgrel = //p' <<<"$info")
  deps[$n]=$(sed -n 's/^depends = //p' <<<"$info" | grep -v '^sys/' | tr '\n' ' ' || true)
done
order=()
visit() { # name → what it needs first, then it
  local d
  [[ -n ${ver[$1]:-} ]] || { echo "::error::bell/ has no $1"; exit 1; }
  case ${state[$1]:-} in done) return 0 ;; busy) echo "::error::$1 depends on itself (in a circle)"; exit 1 ;; esac
  state[$1]=busy; for d in ${deps[$1]}; do visit "$d"; done; state[$1]="done"; order+=("$1")
}
if (( $# )); then for n; do visit "$n"; done; else for n in "${!ver[@]}"; do visit "$n"; done; fi
closure() { local d; for d in ${deps[$1]}; do echo "$d"; closure "$d"; done; }
export GURT_SRC=bell GURT_NO_WIZARD=1 GURT_CACHE="${GURT_CACHE:-$out/.cache}"
export PKG_CONFIG_LIBDIR="$root/$lib/pkgconfig:$root/usr/share/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$root" CMAKE_PREFIX_PATH="$root/usr"
export CPPFLAGS="-I$root/usr/include" CFLAGS="-O2 -pipe -fstack-protector-strong -I$root/usr/include" LDFLAGS="-L$root/$lib -Wl,-rpath-link,$root/$lib -Wl,-z,relro,-z,now -Wl,--as-needed"
export CXXFLAGS="$CFLAGS"
libc='^(ld-linux.*|libc|libm|libdl|libpthread|librt|libresolv|libutil)\.so\.[0-9]+$'
failed=()
for n in "${order[@]}"; do
  f=$out/$n-${ver[$n]}-$a.gurt; [[ -f $out/$n-${ver[$n]}-any.gurt ]] && f=$out/$n-${ver[$n]}-any.gurt
  skip=""; for d in ${deps[$n]}; do [[ " ${failed[*]} " == *" $d "* ]] && skip=$d; done
  [[ -n $skip ]] && { echo "::error::bell/$n: skipped, $skip didn't build"; failed+=("$n"); continue; }
  if [[ ! -f $f ]]; then
    echo "::group::bell/$n ${ver[$n]}"; s=$SECONDS; ok=yes
    "$here/gurt" build "$here/bell/$n" "$out" || ok=""
    echo "::endgroup::"
    [[ -n $ok ]] || { echo "::error::bell/$n didn't build"; failed+=("$n"); continue; }
    [[ -f $f ]] || f=$out/$n-${ver[$n]}-any.gurt
    echo "bell/$n ${ver[$n]}: built in $((SECONDS - s))s"
  fi
  mkdir -p "$root/.pkg/$n"; tar -xzf "$f" -C "$root/.pkg/$n"
  # what its programs + libraries need: its own, its depends=, the C library. nothing of this distro's
  have=$( { find "$root/.pkg/$n" -name '*.so*' -printf '%f\n'; for d in $(closure "$n" | sort -u); do find "$root/.pkg/$d" -name '*.so*' -printf '%f\n'; done; } | sort -u)
  bad=$(find "$root/.pkg/$n/usr" -type f 2>/dev/null | while IFS= read -r x; do
    [[ $(head -c4 "$x" | od -An -c | tr -d ' ') == 177ELF ]] || continue
    readelf -d "$x" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | while IFS= read -r l; do
      [[ $l =~ $libc ]] || grep -qxF -- "$l" <<<"$have" || echo "${x#"$root/.pkg/$n"} needs $l"; done
    readelf -d "$x" 2>/dev/null | grep -E '\((RPATH|RUNPATH)\)' | grep -vF "[/$lib]" | sed "s|^|${x#"$root/.pkg/$n"} has a |" || true
  done)
  if [[ -n $bad ]] || grep -rlIF -- "$root" "$root/.pkg/$n/usr" 2>/dev/null; then
    printf '%s\n' "${bad:-it has the build folder written into those files ^}"; echo "::error::bell/$n isn't clean: it needs something that isn't GURT's"; rm -f "$f"; failed+=("$n"); continue
  fi
  (cd "$root/.pkg/$n" && tar cf - --exclude='.*' usr 2>/dev/null) | tar xf - -C "$root" 2>/dev/null || true
done
rm -rf "${root:?}"
(( ! ${#failed[@]} )) || { echo "::error::didn't make it: ${failed[*]}"; exit 1; }
echo "GURT's own: ${#order[@]} package(s) in $out, each needing nothing but GURT's packages and the C library ✅"
