#!/usr/bin/env python3
"""Radar (spider) charts, dark and light.

  python radar.py --skills assets/skills.json -o assets/radar
  python radar.py --langs assets/ghdata.json -o assets/radar-langs --limit 7

--skills reads {"title": "...", "axes": [{"label": "Python", "value": 80}, ...]}
(self-rated, 0-100, 5 to 8 axes reads best).
--langs builds the axes from real language byte counts across your repos,
scaled so the top language is 100.
"""
import argparse
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from theme import SANS, esc, theme, write  # noqa: E402

W, H = 520, 400
CX, CY, R = 260, 212, 125


def pt(i, n, frac):
    ang = -math.pi / 2 + 2 * math.pi * i / n
    return CX + R * frac * math.cos(ang), CY + R * frac * math.sin(ang)


def build(title, axes, t, show_values):
    n = len(axes)
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
         f'role="img" aria-label="{esc(title)}" font-family="{SANS}">',
         f'<text x="{CX}" y="30" text-anchor="middle" font-size="14" font-weight="700" fill="{t["text"]}">{esc(title)}</text>']
    for ring in (0.25, 0.5, 0.75, 1.0):
        pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in (pt(i, n, ring) for i in range(n)))
        o.append(f'<polygon points="{pts}" fill="none" stroke="{t["grid"]}" stroke-width="1"/>')
    for i in range(n):
        x, y = pt(i, n, 1)
        o.append(f'<line x1="{CX}" y1="{CY}" x2="{x:.1f}" y2="{y:.1f}" stroke="{t["grid"]}"/>')
    vals = [max(0, min(100, a["value"])) / 100 for a in axes]
    pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in (pt(i, n, v) for i, v in enumerate(vals)))
    o.append(f'<polygon points="{pts}" fill="{t["accent"]}" fill-opacity="0.22" stroke="{t["accent"]}" '
             f'stroke-width="2" stroke-linejoin="round">'
             f'<animate attributeName="fill-opacity" from="0" to="0.22" dur="0.8s" fill="freeze"/></polygon>')
    for i, v in enumerate(vals):
        x, y = pt(i, n, v)
        o.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="3.5" fill="{t["accent"]}"/>')
    for i, a in enumerate(axes):
        x, y = pt(i, n, 1.17)
        anchor = "middle" if abs(x - CX) < 20 else ("start" if x > CX else "end")
        o.append(f'<text x="{x:.1f}" y="{y:.1f}" text-anchor="{anchor}" font-size="12" '
                 f'font-weight="600" fill="{t["text"]}">{esc(a["label"])}</text>')
        if show_values:
            o.append(f'<text x="{x:.1f}" y="{y+14:.1f}" text-anchor="{anchor}" font-size="10" '
                     f'fill="{t["muted"]}">{a["value"]:.0f}</text>')
    o.append("</svg>")
    return "".join(o)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--skills")
    g.add_argument("--langs")
    ap.add_argument("-o", "--out", required=True)
    ap.add_argument("--limit", type=int, default=7)
    ap.add_argument("--exclude", default="shell,makefile,dockerfile,batchfile,procfile,powershell")
    ap.add_argument("--accent")
    a = ap.parse_args()

    if a.skills:
        d = json.load(open(a.skills, encoding="utf-8"))
        title, axes, show = d.get("title", "Skills"), d["axes"], False
    else:
        d = json.load(open(a.langs, encoding="utf-8"))
        skip = {s.strip().lower() for s in a.exclude.split(",")}
        langs = [(k, v) for k, v in d["languages"].items() if k.lower() not in skip][: a.limit]
        if len(langs) < 3:
            sys.exit("need at least 3 languages for a radar; lower --exclude or skip this chart")
        top = langs[0][1]
        axes = [{"label": k, "value": 100 * v / top} for k, v in langs]
        title, show = "Language mix", True
    if not 3 <= len(axes) <= 10:
        sys.exit("a radar needs 3 to 10 axes")
    for name in ("dark", "light"):
        write(f"{a.out}-{name}.svg", build(title, axes, theme(name, a.accent), show))


if __name__ == "__main__":
    main()
