#!/usr/bin/env python3
# makes John 🦆, GURT's duck: flat GURT yellow, an ink outline, a light sticker border (so he reads on dark and light),
# a hard offset shadow (no blur, no glow, like the logo's letters) and the 4-block brand stripe as his scarf. writes:
#   assets/john.svg, site/assets/john.svg
# then tools/render-logo.js makes assets/john.png + site/assets/john.png. no dependencies
import os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INK, Y, OR, RED, GREEN, BLUE, W, STICK = "#141414", "#ffc629", "#ff7a1a", "#e8302a", "#1fa64a", "#2456e0", "#ffffff", "#fdfbf6"


def sticker(shapes, sh=9, ow=11, sw=26):
    """shapes: (element with {f} for its fill, color). hard shadow → sticker border → ink outline → flat fills"""
    def layer(c): return "".join(s.format(f=c) for s, _ in shapes)
    return (f'<g transform="translate({sh} {sh})" stroke="{INK}" stroke-width="{sw}" stroke-linejoin="round">{layer(INK)}</g>'
            f'<g stroke="{STICK}" stroke-width="{sw}" stroke-linejoin="round">{layer(STICK)}</g>'
            f'<g stroke="{INK}" stroke-width="{ow}" stroke-linejoin="round">{layer(INK)}</g>'
            + "".join(s.format(f=c) for s, c in shapes))


def scarf(path, x0, x1, y0, y1):
    w = (x1 - x0) / 4
    rects = "".join(f'<rect x="{x0 + i * w:.1f}" y="{y0}" width="{w + .5:.1f}" height="{y1 - y0}" fill="{c}"/>'
                    for i, c in enumerate((RED, Y, GREEN, BLUE)))
    return (f'<clipPath id="john-scarf"><path d="{path}"/></clipPath>'
            f'<path d="{path}" fill="{INK}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>'
            f'<g clip-path="url(#john-scarf)">{rects}</g>'
            f'<path d="{path}" fill="none" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>')


BODY = [
    ('<path d="M74 226 L60 248 L106 248 L98 226 Z" fill="{f}"/>', OR),           # feet
    ('<path d="M142 226 L134 248 L180 248 L166 226 Z" fill="{f}"/>', OR),
    ('<path d="M56 166 Q30 178 42 210 Q62 202 70 182 Z" fill="{f}"/>', Y),       # wings
    ('<path d="M184 166 Q210 178 198 210 Q178 202 170 182 Z" fill="{f}"/>', Y),
    ('<ellipse cx="120" cy="180" rx="70" ry="56" fill="{f}"/>', Y),              # body
    ('<circle cx="120" cy="96" r="58" fill="{f}"/>', Y),                         # head
    ('<path d="M110 40 Q114 16 132 24 Q120 30 124 42 Z" fill="{f}"/>', Y),       # his tuft
]
JOHN = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 260 290" role="img" aria-label="John, GURT's duck">
<title>John, GURT's duck</title><g transform="translate(10 10) rotate(3 120 140)">
{sticker(BODY)}
<ellipse cx="120" cy="114" rx="26" ry="13" fill="{OR}" stroke="{INK}" stroke-width="5"/>
<path d="M97 114 Q120 122 143 114" fill="none" stroke="{INK}" stroke-width="4" stroke-linecap="round"/>
<circle cx="94" cy="88" r="9.5" fill="{INK}"/><circle cx="97" cy="85" r="3" fill="{W}"/>
<circle cx="146" cy="88" r="9.5" fill="{INK}"/><circle cx="149" cy="85" r="3" fill="{W}"/>
{scarf("M64 142 Q120 168 176 142 L180 162 Q120 192 60 162 Z", 56, 184, 130, 196)}
<path d="M150 160 L160 204 L180 196 L168 156 Z" fill="{BLUE}" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
</g></svg>
'''
for out in ("assets/john.svg", "site/assets/john.svg"):
    with open(os.path.join(ROOT, out), "w") as f:
        f.write(JOHN)
    print("wrote", out)
