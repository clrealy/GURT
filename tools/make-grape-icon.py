#!/usr/bin/env python3
# makes Grape's icon from app/macos/grape-source.png (the bunch of green grapes, transparent background), centered
# on a transparent square with macOS's usual margin. writes:
#   app/macos/Grape.icns   Grape.app's icon       app/macos/grape.png   its window icon (256)
# needs: pip install pillow
import io, os, struct
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = Image.open(os.path.join(ROOT, "app/macos/grape-source.png")).convert("RGBA")
src = src.crop(src.getchannel("A").getbbox())


def square(n):
    """the grapes, fit inside 82% of an n×n transparent square (macOS icons leave a margin)"""
    c = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    g = src.copy()
    g.thumbnail((int(n * 0.82), int(n * 0.82)), Image.LANCZOS)
    c.alpha_composite(g, ((n - g.width) // 2, (n - g.height) // 2))
    return c


def png(n):
    b = io.BytesIO()
    square(n).save(b, "PNG", optimize=True)
    return b.getvalue()


# icns: "icns" + total length, then (type, length, png) chunks
chunks = b""
for t, n in (("ic10", 1024), ("ic14", 512), ("ic09", 512), ("ic13", 256), ("ic08", 256), ("ic07", 128)):
    data = png(n)
    chunks += t.encode() + struct.pack(">I", len(data) + 8) + data
with open(os.path.join(ROOT, "app/macos/Grape.icns"), "wb") as f:
    f.write(b"icns" + struct.pack(">I", len(chunks) + 8) + chunks)
square(256).save(os.path.join(ROOT, "app/macos/grape.png"), optimize=True)
print("made app/macos/Grape.icns + app/macos/grape.png")
