#!/usr/bin/env python3
"""3D isometric contribution calendar, dark and light.

  python isocal.py --data assets/ghdata.json -o assets/isocal

Needs the contribution calendar in ghdata.json, which needs a personal
access token (METRICS_TOKEN). Draws the last year as isometric columns whose
height follows the day's contribution count.

Unlike the lowlighter/metrics isocalendar, the base plane follows the theme,
so dark mode does not get a bright white slab across the middle of the README.
"""
import argparse
import datetime as dt
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from theme import SANS, esc, theme, write  # noqa: E402

S = 11.0                      # cube edge in px
C30, S30 = math.cos(math.pi / 6), math.sin(math.pi / 6)
MAXH = 46.0                   # tallest column in px


def shade(hex_, f):
    h = hex_.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    return "#%02x%02x%02x" % tuple(max(0, min(255, int(v * f))) for v in (r, g, b))


def level(n, qs):
    if n == 0:
        return -1
    for i, q in enumerate(qs):
        if n <= q:
            return i
    return 3


def build(days, total, cur, longest, t, ox, oy, w, h):
    counts = sorted(n for _, n in days if n)
    qs = [counts[int(len(counts) * f) - 1] if counts else 1 for f in (0.25, 0.5, 0.75)] + [max(counts or [1])]
    peak = max(counts or [1])
    start = dt.date.fromisoformat(days[0][0])
    cells = []
    for date, n in days:
        d = dt.date.fromisoformat(date)
        wd = (d.weekday() + 1) % 7          # Sunday first, like GitHub
        week = ((d - start).days + (start.weekday() + 1) % 7) // 7
        cells.append((week, wd, n))

    def iso(x, y, z=0.0):
        return ox + (x - y) * S * C30, oy + (x + y) * S * S30 - z

    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" '
         f'role="img" aria-label="isometric contribution calendar" font-family="{SANS}">',
         "<style>@keyframes up{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}"
         ".c{animation:up .5s ease-out both}</style>"]
    weeks = max(c[0] for c in cells) + 1
    # base plane in the theme's panel colour
    corners = [iso(0, 0), iso(weeks, 0), iso(weeks, 7), iso(0, 7)]
    o.append('<polygon points="%s" fill="%s" stroke="%s"/>' % (
        " ".join(f"{x:.1f},{y:.1f}" for x, y in corners), t["panel"], t["border"]))
    for week, wd, n in sorted(cells, key=lambda c: (c[0] + c[1], c[0])):
        lv = level(n, qs)
        top = t["ramp"][lv] if lv >= 0 else t["empty"]
        z = 2.0 if n == 0 else 3 + MAXH * (n / peak) ** 0.75
        x, y = week, wd
        g = 0.12
        p = [iso(x + g, y + g, z), iso(x + 1 - g, y + g, z), iso(x + 1 - g, y + 1 - g, z), iso(x + g, y + 1 - g, z)]
        pb = [iso(x + 1 - g, y + g), iso(x + 1 - g, y + 1 - g), iso(x + g, y + 1 - g)]
        pts = lambda arr: " ".join(f"{a:.1f},{b:.1f}" for a, b in arr)
        delay = f' style="animation-delay:{week*0.012:.2f}s"' if n else ""
        o.append(f'<g class="c"{delay}>'
                 f'<polygon points="{pts([p[1], p[2], pb[1], pb[0]])}" fill="{shade(top, .78)}"/>'
                 f'<polygon points="{pts([p[3], p[2], pb[1], pb[2]])}" fill="{shade(top, .62)}"/>'
                 f'<polygon points="{pts(p)}" fill="{top}"/></g>')
    tx = w - 24
    o.append(f'<text x="{tx}" y="36" text-anchor="end" font-size="22" font-weight="700" fill="{t["text"]}">{total:,}</text>'
             f'<text x="{tx}" y="54" text-anchor="end" font-size="11" fill="{t["muted"]}">contributions in the last year</text>'
             f'<text x="{tx}" y="84" text-anchor="end" font-size="15" font-weight="700" fill="{t["accent"]}">{longest} days</text>'
             f'<text x="{tx}" y="100" text-anchor="end" font-size="11" fill="{t["muted"]}">longest streak</text>'
             f'<text x="{tx}" y="130" text-anchor="end" font-size="15" font-weight="700" fill="{t["accent"]}">{cur} days</text>'
             f'<text x="{tx}" y="146" text-anchor="end" font-size="11" fill="{t["muted"]}">current streak</text>')
    o.append("</svg>")
    return "".join(o)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--data", default="assets/ghdata.json")
    ap.add_argument("-o", "--out", default="assets/isocal")
    ap.add_argument("--accent")
    a = ap.parse_args()
    d = json.load(open(a.data, encoding="utf-8"))
    if not d.get("days"):
        sys.exit("no contribution calendar in the data (needs METRICS_TOKEN); skipping isocal")
    days = d["days"][-371:]
    w, h = 820, 440
    for name in ("dark", "light"):
        write(f"{a.out}-{name}.svg", build(days, d["contributions"], d["current_streak"],
                                            d["longest_streak"], theme(name, a.accent), 90, 80, w, h))


if __name__ == "__main__":
    main()
