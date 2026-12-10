#!/usr/bin/env python3
"""Stat card, language bar and project cards, dark and light, from ghdata.json.

  python cards.py --data assets/ghdata.json --projects assets/projects.json --out assets

Writes into --out:
  card-stats-{dark,light}.svg       stars, repos, followers (+ contributions, streaks with a PAT)
  card-langs-{dark,light}.svg       language share bar
  card-<repo>-{dark,light}.svg      one per entry in projects.json

These replace github-readme-stats / streak-stats / profile-trophy. Those are
shared public servers that rate-limit and go down, and when they do the
section shows a broken image or an error. Files in your own repo do not.

projects.json: {"projects": [{"repo": "name", "description": "optional override"}]}
"""
import argparse
import json
import os
import sys
import textwrap

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from theme import SANS, esc, theme, write  # noqa: E402

LANG_COLOURS = {
    "Python": "#3572A5", "JavaScript": "#f1e05a", "TypeScript": "#3178c6", "HTML": "#e34c26",
    "CSS": "#663399", "Java": "#b07219", "C++": "#f34b7d", "C": "#555555", "C#": "#178600",
    "Go": "#00ADD8", "Rust": "#dea584", "Kotlin": "#A97BFF", "Swift": "#F05138", "Dart": "#00B4AB",
    "PHP": "#4F5D95", "Ruby": "#701516", "Jupyter Notebook": "#DA5B0B", "Shell": "#89e051",
    "Vue": "#41b883", "SCSS": "#c6538c", "R": "#198CE7", "MATLAB": "#e16737", "Svelte": "#ff3e00",
}


def fmt(n):
    return f"{n/1000:.1f}k" if n >= 10000 else f"{n:,}"


def stats_card(d, t):
    tiles = [("Total stars", d["stars"]), ("Public repos", d["public_repos"]), ("Followers", d["followers"])]
    if "contributions" in d:
        tiles += [("Contributions (1y)", d["contributions"]), ("Current streak", d["current_streak"]),
                  ("Longest streak", d["longest_streak"])]
    rows = (len(tiles) + 2) // 3
    h = 70 + rows * 52
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 480 {h}" width="480" height="{h}" '
         f'role="img" aria-label="{esc(d["user"])} GitHub statistics" font-family="{SANS}">',
         f'<rect x=".5" y=".5" width="479" height="{h-1}" rx="10" fill="{t["bg"]}" stroke="{t["border"]}"/>',
         f'<text x="22" y="36" font-size="15" font-weight="700" fill="{t["accent"]}">{esc(d["user"])}</text>',
         f'<text x="458" y="36" font-size="11" text-anchor="end" fill="{t["muted"]}">at a glance</text>',
         f'<line x1="22" y1="48" x2="458" y2="48" stroke="{t["border"]}"/>']
    for i, (label, val) in enumerate(tiles):
        x = 22 + (i % 3) * 150
        y = 78 + (i // 3) * 52
        o.append(f'<text x="{x}" y="{y}" font-size="23" font-weight="700" fill="{t["text"]}">{fmt(val)}</text>'
                 f'<text x="{x}" y="{y+17}" font-size="11" fill="{t["muted"]}">{esc(label)}</text>')
    o.append("</svg>")
    return "".join(o)


def langs_card(d, t, limit=6):
    items = list(d["languages"].items())
    total = sum(v for _, v in items) or 1
    top = items[:limit]
    rest = total - sum(v for _, v in top)
    if rest > 0:
        top.append(("Other", rest))
    rows = (len(top) + 1) // 2
    h = 78 + rows * 22
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 480 {h}" width="480" height="{h}" '
         f'role="img" aria-label="most used languages" font-family="{SANS}">',
         f'<rect x=".5" y=".5" width="479" height="{h-1}" rx="10" fill="{t["bg"]}" stroke="{t["border"]}"/>',
         f'<text x="22" y="34" font-size="13" font-weight="700" fill="{t["text"]}">Most used languages</text>',
         '<clipPath id="bar"><rect x="22" y="48" width="436" height="8" rx="4"/></clipPath><g clip-path="url(#bar)">']
    x = 22.0
    for k, v in top:
        w = 436 * v / total
        o.append(f'<rect x="{x:.2f}" y="48" width="{w + .5:.2f}" height="8" fill="{LANG_COLOURS.get(k, t["muted"])}"/>')
        x += w
    o.append("</g>")
    for i, (k, v) in enumerate(top):
        cx = 22 + (i % 2) * 220
        cy = 82 + (i // 2) * 22
        o.append(f'<circle cx="{cx+5}" cy="{cy-4}" r="5" fill="{LANG_COLOURS.get(k, t["muted"])}"/>'
                 f'<text x="{cx+16}" y="{cy}" font-size="12" fill="{t["text"]}">{esc(k)}</text>'
                 f'<text x="{cx+200}" y="{cy}" font-size="12" text-anchor="end" fill="{t["muted"]}">{100*v/total:.1f}%</text>')
    o.append("</svg>")
    return "".join(o)


def repo_card(name, r, desc, t):
    lines = textwrap.wrap(desc or "No description yet.", 58)[:3]
    h = 118 + 16 * max(0, len(lines) - 2)
    lang = r.get("language") or ""
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 420 {h}" width="420" height="{h}" '
         f'role="img" aria-label="{esc(name)}" font-family="{SANS}">',
         f'<rect x=".5" y=".5" width="419" height="{h-1}" rx="10" fill="{t["bg"]}" stroke="{t["border"]}"/>',
         f'<g transform="translate(22 23)" fill="none" stroke="{t["muted"]}" stroke-width="1.4">'
         f'<path d="M2 1h9v11H3.5A1.5 1.5 0 0 0 2 13.5z"/><path d="M2 13.5A1.5 1.5 0 0 0 3.5 15H11v-3"/></g>',
         f'<text x="42" y="35" font-size="15" font-weight="700" fill="{t["accent"]}">{esc(name)}</text>']
    for i, ln in enumerate(lines):
        o.append(f'<text x="22" y="{62 + i*16}" font-size="12" fill="{t["muted"]}">{esc(ln)}</text>')
    fy = h - 20
    x = 22
    if lang:
        o.append(f'<circle cx="{x+5}" cy="{fy-4}" r="5" fill="{LANG_COLOURS.get(lang, t["muted"])}"/>'
                 f'<text x="{x+15}" y="{fy}" font-size="12" fill="{t["muted"]}">{esc(lang)}</text>')
        x += 30 + len(lang) * 7
    m = t["muted"]
    star = (f'<path transform="translate({x} {fy-11})" d="M6 .8l1.6 3.3 3.6.5-2.6 2.5.6 3.6L6 9 2.8 10.7l.6-3.6L.8 4.6l3.6-.5z" '
            f'fill="none" stroke="{m}" stroke-width="1.1" stroke-linejoin="round"/>')
    fx = x + 48
    fork = (f'<g transform="translate({fx} {fy-11})" fill="none" stroke="{m}" stroke-width="1.1">'
            f'<circle cx="2.5" cy="2" r="1.6"/><circle cx="9.5" cy="2" r="1.6"/><circle cx="6" cy="10" r="1.6"/>'
            f'<path d="M2.5 3.6v1.2a1.5 1.5 0 0 0 1.5 1.5h4a1.5 1.5 0 0 0 1.5-1.5V3.6M6 6.3v2.1"/></g>')
    o.append(star + f'<text x="{x+16}" y="{fy}" font-size="12" fill="{m}">{r.get("stars", 0)}</text>'
             + fork + f'<text x="{fx+16}" y="{fy}" font-size="12" fill="{m}">{r.get("forks", 0)}</text>')
    o.append("</svg>")
    return "".join(o)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--data", default="assets/ghdata.json")
    ap.add_argument("--projects", default="assets/projects.json")
    ap.add_argument("--out", default="assets")
    ap.add_argument("--accent")
    a = ap.parse_args()
    d = json.load(open(a.data, encoding="utf-8"))
    projects = []
    if os.path.exists(a.projects):
        projects = json.load(open(a.projects, encoding="utf-8")).get("projects", [])
    missing = [p["repo"] for p in projects if p["repo"] not in d["repos"]]
    if missing:
        print(f"warning: not found among public non-fork repos: {', '.join(missing)}", file=sys.stderr)
    for name in ("dark", "light"):
        t = theme(name, a.accent)
        write(os.path.join(a.out, f"card-stats-{name}.svg"), stats_card(d, t))
        if d.get("languages"):
            write(os.path.join(a.out, f"card-langs-{name}.svg"), langs_card(d, t))
        for p in projects:
            if p["repo"] not in d["repos"]:
                continue
            r = d["repos"][p["repo"]]
            desc = p.get("description") or r.get("description", "")
            write(os.path.join(a.out, f"card-{p['repo']}-{name}.svg"), repo_card(p["repo"], r, desc, t))


if __name__ == "__main__":
    main()
