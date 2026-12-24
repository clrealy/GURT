#!/usr/bin/env python3
# makes the gurt wordmark: g u r t traced from Liberation Serif Bold (SIL OFL), each letter its color (the g yellow,
# everywhere), a solid offset shadow (no blur, no glow), and a little bounce. writes:
#   assets/gurt-logo.svg, site/assets/gurt-logo.svg   → the logo (the site's and the app's too: app/src/icons.rs)
#   site/assets/favicon.svg                           → the icon (g + the color stripe)
# then tools/render-logo.js turns them into the PNGs.  needs: pip install fonttools
import os
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.boundsPen import BoundsPen

FONT = "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INK, RED, GREEN, BLUE, SHADOW, GOLD = "#141414", "#e8302a", "#1fa64a", "#2456e0", "#141414", "#ffc629"
f = TTFont(FONT); gs = f.getGlyphSet(); cmap = f.getBestCmap()
upm = f["head"].unitsPerEm

def glyph(ch):
    name = cmap[ord(ch)]; pen = SVGPathPen(gs); gs[name].draw(pen)
    bp = BoundsPen(gs); gs[name].draw(bp)
    return pen.getCommands(), gs[name].width, bp.bounds

# letter, fill, vertical bounce (font units, + = down), tilt (degrees)
LETTERS = [("g", GOLD, 0, -4), ("u", RED, 40, 3), ("r", GREEN, -70, -5), ("t", BLUE, 10, 4)]
SH = 70          # shadow offset (font units)
TRACK = -30      # letters a bit tighter than the font
x, parts, minx, maxx, miny, maxy = 0, [], 1e9, -1e9, 1e9, -1e9
for ch, fill, dy, rot in LETTERS:
    d, adv, (x0, y0, x1, y1) = glyph(ch)
    cx, cy = x + (x0 + x1) / 2, -(y0 + y1) / 2 + dy
    # font y goes up, svg y goes down → flip, then move + tilt around the letter's middle
    tf = f"rotate({rot} {cx:.0f} {cy:.0f}) translate({x} {dy}) scale(1 -1)"
    parts.append((ch, fill, tf, d))
    minx, maxx = min(minx, x + x0 - 60), max(maxx, x + x1 + SH + 60)
    miny, maxy = min(miny, -y1 + dy - 80), max(maxy, -y0 + dy + SH + 60)
    x += adv + TRACK
W, H = maxx - minx, maxy - miny

def svg():
    out = [f'<path transform="translate({SH} {SH}) {tf}" d="{d}" fill="{SHADOW}"/>' for ch, fill, tf, d in parts]
    out += [f'<path transform="{tf}" d="{d}" fill="{fill}" stroke="{SHADOW}" stroke-width="18"/>' for ch, fill, tf, d in parts]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{minx:.0f} {miny:.0f} {W:.0f} {H:.0f}" role="img" aria-label="gurt">'
            + "".join(out) + "</svg>")

for p in ("assets/gurt-logo.svg", "site/assets/gurt-logo.svg"):
    open(os.path.join(ROOT, p), "w").write(svg() + "\n")

# the icon: a big yellow g with the red/green/blue stripe under it, in a gray box with a dark outline. it has to read at
# 16px (a browser tab), so the box fills the square, the outline is thin and the g is as big as it fits.
# nothing outside the outline: the corners stay transparent
d, adv, (x0, y0, x1, y1) = glyph("g")
gw, gh = x1 - x0, y1 - y0
S = 1000; top, bottom = 70, 800; sc = (bottom - top) / gh
gx = (S - gw * sc) / 2 - x0 * sc - 14; gy = top + y1 * sc
icon = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {S} {S}">'
        f'<rect x="18" y="18" width="{S-36}" height="{S-36}" rx="120" fill="#34363c" stroke="{INK}" stroke-width="36"/>'
        f'<path transform="translate({gx + 30:.0f} {gy + 30:.0f}) scale({sc:.4f} {-sc:.4f})" d="{d}" fill="{SHADOW}"/>'
        f'<path transform="translate({gx:.0f} {gy:.0f}) scale({sc:.4f} {-sc:.4f})" d="{d}" fill="{GOLD}"/>'
        f'<rect x="130" y="842" width="247" height="76" fill="{RED}"/><rect x="377" y="842" width="246" height="76" fill="{GREEN}"/><rect x="623" y="842" width="247" height="76" fill="{BLUE}"/>'
        "</svg>")
open(os.path.join(ROOT, "site/assets/favicon.svg"), "w").write(icon + "\n")
print("logo %dx%d units, wrote svgs" % (W, H))
