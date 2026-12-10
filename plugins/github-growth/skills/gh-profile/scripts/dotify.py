#!/usr/bin/env python3
"""Turn a photo into a dot-matrix (halftone) SVG portrait.

Each pixel of a downsampled image becomes one dot. Dot radius follows
brightness, so the face is drawn by the dots, not by a background. The SVG
has no background of its own, so it sits cleanly on GitHub's dark and light
pages.

  python dotify.py me.jpg -o assets/portrait                 # photo colours
  python dotify.py me.jpg -o assets/portrait --mono          # accent-tinted

Always writes <out>-dark.svg and <out>-light.svg.
  python dotify.py me.jpg -o assets/portrait --circle --animate --cols 90

Best input: a cut-out PNG with a transparent background (the transparency is
used as the mask, so dark clothing is kept). A photo with a plain background
also works: its border colour is detected and dropped. A busy background:
cut it out first (see "Preparing the photo" in SKILL.md).

Needs Pillow (pip install pillow). Keep --cols between 60 and 110: more dots
means a bigger file, and GitHub stops rendering SVGs past ~1 MB reliably.
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from theme import theme, write  # noqa: E402

try:
    from PIL import Image, ImageOps
except ImportError:
    sys.exit("dotify.py needs Pillow: pip install pillow")


def load(path, cols, equalize, circle):
    """Returns (rgb, mask). mask is the alpha channel if the image has one
    (a cut-out PNG), else None and the border colour is used instead."""
    img = ImageOps.exif_transpose(Image.open(path))
    has_alpha = img.mode in ("RGBA", "LA") or (img.mode == "P" and "transparency" in img.info)
    img = img.convert("RGBA")
    w, h = img.size
    side = min(w, h)
    img = img.crop(((w - side) // 2, (h - side) // 2,
                    (w - side) // 2 + side, (h - side) // 2 + side))
    img = img.resize((cols, cols), Image.LANCZOS)
    mask = img.getchannel("A") if has_alpha else None
    rgb = img.convert("RGB")
    if equalize:
        rgb = ImageOps.autocontrast(rgb, cutoff=1, mask=mask)
    return rgb, mask


def border_colour(img):
    px, n = img.load(), img.size[0]
    edge = [px[i, 0] for i in range(n)] + [px[i, n - 1] for i in range(n)] + \
           [px[0, i] for i in range(n)] + [px[n - 1, i] for i in range(n)]
    edge.sort(key=sum)
    return edge[len(edge) // 2]            # median by brightness, robust to a stray edge pixel


def build(img, cell, colour_fn, threshold, circle, animate, gamma, invert=False,
          bg=None, bg_tol=0, mask=None, floor=0.0):
    cols = img.size[0]
    px = img.load()
    mk = mask.load() if mask is not None else None
    size = cols * cell
    rows_svg = []
    style = ""
    if animate:
        # rows fade in top to bottom, ~1.2s total, then the portrait stays put
        step = 1.2 / cols
        style = ("<style>@keyframes rv{from{opacity:0}to{opacity:1}}"
                 ".rw{animation:rv .45s ease-out both}</style>")
    c = cols / 2
    for y in range(cols):
        dots = []
        for x in range(cols):
            if circle and ((x + .5 - c) ** 2 + (y + .5 - c) ** 2) > c * c:
                continue
            r, g, b = px[x, y]
            if mk is not None:
                if mk[x, y] < 128:
                    continue               # transparent: not part of the person
            elif bg and bg_tol and abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) < bg_tol:
                continue                   # photo background: leave it to the page
            lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
            if invert:          # light page: dark pixels draw, light ones vanish
                lum = 1 - lum
            if lum < threshold and not floor:
                continue
            # floor > 0 (colour mode): every dot keeps a minimum size so the
            # photo's own colours draw the face; size only adds shading
            rad = cell * 0.5 * (floor + (1 - floor) * (lum ** gamma))
            if rad < cell * 0.08:
                continue
            fill = colour_fn(r, g, b, lum)
            dots.append(f'<circle cx="{x*cell+cell/2:.1f}" cy="{y*cell+cell/2:.1f}" '
                        f'r="{rad:.2f}" fill="{fill}"/>')
        if not dots:
            continue
        if animate:
            rows_svg.append(f'<g class="rw" style="animation-delay:{y*step:.3f}s">'
                            + "".join(dots) + "</g>")
        else:
            rows_svg.append("".join(dots))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" '
            f'width="{size}" height="{size}" role="img" aria-label="dot-matrix portrait">'
            f'{style}{"".join(rows_svg)}</svg>')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("image")
    ap.add_argument("-o", "--out", default="portrait", help="output path without extension")
    ap.add_argument("--cols", type=int, default=90)
    ap.add_argument("--cell", type=int, default=10, help="px per dot cell")
    ap.add_argument("--mono", action="store_true", help="tint with the accent colour, write -dark and -light")
    ap.add_argument("--accent", help="override accent colour for --mono")
    ap.add_argument("--circle", action="store_true", help="crop to a circle")
    ap.add_argument("--animate", action="store_true", help="rows fade in on load")
    ap.add_argument("--equalize", action="store_true", help="stretch contrast first (good for flat photos)")
    ap.add_argument("--threshold", type=float, default=0.12, help="skip pixels darker than this (0-1)")
    ap.add_argument("--gamma", type=float, default=0.8, help="<1 makes mid-tones fatter")
    ap.add_argument("--floor", type=float, default=None,
                    help="minimum dot size 0-1; default 0.45 in colour mode, 0 with --mono")
    ap.add_argument("--bg-tol", type=int, default=70,
                    help="drop pixels this close (sum of RGB diffs) to the photo's border colour; 0 keeps them")
    a = ap.parse_args()

    img, mask = load(a.image, a.cols, a.equalize, a.circle)
    bg = None if mask is not None else border_colour(img)
    # Two files, always. On a dark page the bright pixels draw the face; on a
    # light page that reads as a negative, so the light file sizes dots by
    # darkness instead. The README swaps them with <picture>.
    for name in ("dark", "light"):
        if a.mono:
            accent = theme(name, a.accent)["accent"]
            fill = lambda r, g, b, l, c=accent: c
        elif name == "dark":
            # lift shadows so dark hair and clothing do not vanish into #0d1117
            lift = [round(255 * (v / 255) ** 0.62) for v in range(256)]
            fill = lambda r, g, b, l, L=lift: f"#{L[r]:02x}{L[g]:02x}{L[b]:02x}"
        else:
            fill = lambda r, g, b, l: f"#{r:02x}{g:02x}{b:02x}"
        svg = build(img, a.cell, fill, a.threshold, a.circle, a.animate,
                    a.gamma, invert=(name == "light"), bg=bg, bg_tol=a.bg_tol, mask=mask,
                    floor=(0.0 if a.mono else 0.45) if a.floor is None else a.floor)
        write(f"{a.out}-{name}.svg", svg)


if __name__ == "__main__":
    main()
