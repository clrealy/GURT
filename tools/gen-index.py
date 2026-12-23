#!/usr/bin/env python3
"""Builds site/packages.json (Main GURT), site/recent.json (the front page's "just updated") and site/dirt.json (DIRT, shown behind the 18+ gate) from .gurtinfo files (never executes recipes)."""
import json, pathlib, subprocess, time
root = pathlib.Path(__file__).resolve().parent.parent
LIST = {"arch", "depends", "makedepends", "source", "alias"}
FLATHUB_ICON = "https://dl.flathub.org/repo/appstream/x86_64/icons/128x128/{}.png"   # also in app/src/data.rs
def collect(tree):
    pkgs = []
    for info in sorted(root.glob(f"{tree}/*/.gurtinfo")):
        p = {k: [] for k in LIST}
        for line in info.read_text().splitlines():
            if " = " not in line:
                continue
            k, v = line.split(" = ", 1)
            (p[k].append(v) if k in LIST else p.__setitem__(k, v))
        try:
            ts = subprocess.run(["git", "log", "-1", "--format=%ct", "--", str(info.parent)],
                                cwd=root, capture_output=True, text=True).stdout.strip()
            p["updated"] = int(ts) if ts else int(time.time())
        except Exception:
            p["updated"] = int(time.time())
        if p.get("hidden") == "true":
            continue   # hidden = installable by name, but not listed in the store
        if not p.get("icon") and p.get("via_type") == "flatpak" and p.get("via_pkg"):   # Flathub apps: Flathub's own icon
            p["icon"] = FLATHUB_ICON.format(p["via_pkg"])
        pkgs.append(p)
    return pkgs

for tree, fname in (("packages", "packages.json"), ("dirt", "dirt.json")):
    pkgs = collect(tree)
    out = root / "site" / fname
    out.write_text(json.dumps({"generated": int(time.time()), "packages": pkgs}, indent=1))
    print(f"wrote {len(pkgs)} {tree} -> {out.relative_to(root)}")
    if tree == "packages":   # apps with a version of their own (Flathub and official repos have theirs), newest first
        new = sorted((p for p in pkgs if not p.get("via_repo") and p.get("secret") != "true"), key=lambda p: (-p["updated"], p["pkgname"]))[:11]
        (root / "site/recent.json").write_text(json.dumps({"count": len(pkgs), "recent": [[p["pkgname"], p["pkgver"]] for p in new]}))
