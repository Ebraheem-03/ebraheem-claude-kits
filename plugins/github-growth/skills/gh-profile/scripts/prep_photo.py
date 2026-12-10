#!/usr/bin/env python3
"""Prepare a photo for GitHub: cut out, crop to head and shoulders, correct
colour, upscale, and build a profile avatar.

  pip install pillow numpy "rembg[cpu]"
  python prep_photo.py photo.jpg -o assets/

Writes:
  portrait-cutout.png   transparent head-and-shoulders (feed this to dotify.py)
  avatar.png            1000x1000 profile picture: cut-out on #0d1117 with a
                        soft accent glow behind the head (upload in GitHub settings)

The crop is found from the cut-out's shape: the head's centre sets x, the top
of the hair sets y, the shoulders set the size. If it lands wrong, pass
--box left,top,size in original-image pixels.

rembg downloads its person-segmentation model (~176 MB) on first run.
"""
import argparse
import os
import sys

try:
    import numpy as np
    from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps
    from rembg import new_session, remove
except ImportError:
    sys.exit('needs: pip install pillow numpy "rembg[cpu]"')

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from theme import ACCENT, THEMES  # noqa: E402


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def auto_box(alpha):
    a = np.asarray(alpha) > 128
    rows = np.where(a.any(1))[0]
    top, bottom = rows[0], rows[-1]
    height = bottom - top
    head = a[top: top + max(1, int(height * 0.12))]
    xs = np.where(head.any(0))[0]
    cx = (xs[0] + xs[-1]) / 2
    # shoulders: widest extent in the band 20-35% down the figure
    band = a[top + int(height * 0.2): top + int(height * 0.35)]
    bx = np.where(band.any(0))[0]
    size = int((bx[-1] - bx[0]) * 1.08) if len(bx) else int(height * 0.35)
    left = int(cx - size / 2)
    t = int(top - size * 0.06)
    return max(0, left), max(0, t), size


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("image")
    ap.add_argument("-o", "--out", default=".")
    ap.add_argument("--box", help="manual crop: left,top,size")
    ap.add_argument("--size", type=int, default=1000)
    ap.add_argument("--glow", type=int, default=60, help="0-255 strength of the accent glow; 0 for none")
    ap.add_argument("--accent", default=ACCENT)
    a = ap.parse_args()

    src = ImageOps.exif_transpose(Image.open(a.image)).convert("RGB")
    cut = remove(src, session=new_session("u2net_human_seg")).convert("RGBA")
    if a.box:
        l, t, s = (int(v) for v in a.box.split(","))
    else:
        l, t, s = auto_box(cut.getchannel("A"))
    crop = cut.crop((l, t, l + s, t + s))
    print(f"crop box: {l},{t},{s}")

    rgb = np.asarray(crop.convert("RGB")).astype(float)
    m = np.asarray(crop.getchannel("A")) > 200
    if m.sum() < 100:
        sys.exit("the cut-out found almost no person in that box; pass --box")
    # grey-world white balance on the person only, at 60% strength (keeps skin warm)
    means = rgb[m].mean(0)
    rgb *= 1 + 0.6 * (means.mean() / means - 1)
    lo, hi = np.percentile(rgb[m], 1), np.percentile(rgb[m], 99.5)
    rgb = np.clip((rgb - lo) * 255 / max(1, hi - lo), 0, 255)
    img = Image.fromarray(rgb.astype("uint8"))
    img = ImageEnhance.Contrast(img).enhance(1.06)
    img = ImageEnhance.Color(img).enhance(1.05)
    S = a.size
    img = img.resize((S, S), Image.LANCZOS).filter(ImageFilter.UnsharpMask(radius=2, percent=70, threshold=2))
    alpha = crop.getchannel("A").resize((S, S), Image.LANCZOS).filter(ImageFilter.GaussianBlur(S / 800))
    person = img.convert("RGBA")
    person.putalpha(alpha)
    os.makedirs(a.out, exist_ok=True)
    person.save(os.path.join(a.out, "portrait-cutout.png"), optimize=True)

    bg = Image.new("RGBA", (S, S), hex_rgb(THEMES["dark"]["bg"]) + (255,))
    if a.glow:
        glow = Image.new("L", (S, S), 0)
        ImageDraw.Draw(glow).ellipse((int(S * .17), int(S * .04), int(S * .83), int(S * .70)), fill=a.glow)
        glow = glow.filter(ImageFilter.GaussianBlur(S * .14))
        bg = Image.composite(Image.new("RGBA", (S, S), hex_rgb(a.accent) + (255,)), bg, glow)
    bg.alpha_composite(person)
    bg.convert("RGB").save(os.path.join(a.out, "avatar.png"), optimize=True)
    print(f"wrote portrait-cutout.png and avatar.png ({S}x{S}) in {a.out}")
    if s < 300:
        print(f"note: the crop was only {s}px in the original, so the output is upscaled "
              f"{S/s:.1f}x. Fine for an avatar; a closer or higher-resolution photo will be sharper.")


if __name__ == "__main__":
    main()
