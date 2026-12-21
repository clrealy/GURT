#!/usr/bin/env bash
# a .gurt built from bell/ → its line in Bell's package list (the same columns as every gurt index):
#   name  version  url  sha256:…  deps (a,b|c)  description  provides
#   tools/bell-row.sh <file.gurt> <url of the folder it's served from>
set -euo pipefail
f=$1 base=${2%/}
info=$(tar -xzOf "$f" .PKGINFO)
g() { sed -n "s/^$1 = //p" <<<"$info"; }
printf '%s\t%s\t%s\tsha256:%s\t%s\t%s\t%s\n' "$(g pkgname | head -n1)" "$(g pkgver | head -n1)-$(g pkgrel | head -n1)" \
  "$base/${f##*/}" "$(sha256sum "$f" | cut -d' ' -f1)" "$(g depends | sed 's/[<>=].*//' | paste -sd, -)" \
  "$(g pkgdesc | head -n1 | tr '\t' ' ')" "$(g provides | paste -sd, -)"
