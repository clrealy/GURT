#!/usr/bin/env bash
# does a built sys/ package need a library that isn't its own or the C library's? (then it only works on the distro
# that built it, and Bell / a GURT Pond has none of those). CI runs this before anything gets signed
#   tools/sys-needs.sh <file.gurt>...
set -euo pipefail
libc='^(ld-linux[-a-z0-9_]*\.so\.[0-9]+|lib(c|m|dl|pthread|rt|util|resolv|anl|BrokenLocale|thread_db|nss_[a-z]+|c_malloc_debug|mvec)\.so\.[0-9]+)$'
command -v readelf >/dev/null || { echo "sys-needs: needs readelf (binutils)"; exit 1; }
fail=0
for f; do
  t=$(mktemp -d); tar -xzf "$f" -C "$t" 2>/dev/null || { echo "::error::can't open $f"; fail=1; continue; }
  own=$(find "$t" -name '*.so*' -printf '%f\n' | sort -u); n=0; bad=""
  while IFS= read -r -d '' x; do
    [[ $(head -c4 "$x" | od -An -tx1 | tr -d ' ') == 7f454c46 ]] || continue
    n=$((n + 1))
    while IFS= read -r l; do
      [[ $l =~ $libc ]] || grep -qxF -- "$l" <<<"$own" || bad+="  ${x#"$t"} needs $l"$'\n'
    done < <(readelf -d "$x" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
  done < <(find "$t" -type f -print0)
  if [[ -n $bad ]]; then printf '%s' "$bad"; echo "::error::${f##*/} needs libraries GURT's base doesn't have"; fail=1
  else echo "${f##*/}: $n program(s) and libraries, nothing needed but the C library ✅"; fi
  chmod -R u+rwX "$t"; rm -rf "${t:?}"
done
exit $fail
