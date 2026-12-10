#!/usr/bin/env python3
"""Self-hosted animated typing banner.

Replaces readme-typing-svg.demolab.com: a shared public service that can be
slow or down, which leaves an empty gap under the portrait while it loads.
This writes a static SVG into your repo that animates itself (SMIL), so it
loads with the page and never depends on someone else's server.

  python typebanner.py -o assets/typing "Your Name" "What you build" "One more line"
  python typebanner.py -o assets/typing --file assets/banner.txt
  python typebanner.py -o assets/typing --size 26 --width 600 --accent "#58a6ff" "Line one" "Line two"

Writes <out>-dark.svg and <out>-light.svg.
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from theme import MONO, esc, theme, write  # noqa: E402

TYPE_PER_CHAR = 0.07   # seconds per character typed
HOLD = 1.6             # seconds a finished line stays up
ERASE_PER_CHAR = 0.03


def build(lines, t, size, width, height):
    cw = size * 0.6                         # monospace advance, close enough for centring
    durs = []
    for ln in lines:
        d = len(ln) * TYPE_PER_CHAR + HOLD + len(ln) * ERASE_PER_CHAR
        durs.append(d)
    total = sum(durs)
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" '
             f'width="{width}" height="{height}" role="img" aria-label="{esc(" / ".join(lines))}">']
    y = height / 2 + size * 0.35
    start = 0.0
    for i, ln in enumerate(lines):
        n = len(ln)
        tw = n * cw
        x0 = (width - tw) / 2
        a = start / total
        b = (start + n * TYPE_PER_CHAR) / total
        c = (start + n * TYPE_PER_CHAR + HOLD) / total
        d = (start + durs[i]) / total
        # stepped reveal: one keyframe per character so it types, not wipes
        kt, kv, cx = [0.0], [0.0], [x0]
        if a > 0:
            kt.append(a); kv.append(0.0); cx.append(x0)
        for k in range(1, n + 1):
            kt.append(a + (b - a) * k / n); kv.append(k * cw); cx.append(x0 + k * cw)
        kt.append(c); kv.append(tw); cx.append(x0 + tw)
        kt.append(d); kv.append(0.0); cx.append(x0)
        if d < 1:
            kt.append(1.0); kv.append(0.0); cx.append(x0)
        kts = ";".join(f"{v:.4f}" for v in kt)
        vis = ";".join(f"{v:.1f}" for v in kv)
        cxs = ";".join(f"{v:.1f}" for v in cx)
        # cursor shows only while this line is active
        on = [0.0, a, d, 1.0] if a > 0 else [0.0, d, 1.0]
        ov = ["0", "1", "0", "0"] if a > 0 else ["1", "0", "0"]
        parts.append(
            f'<clipPath id="c{i}"><rect x="{x0:.1f}" y="0" height="{height}" width="0">'
            f'<animate attributeName="width" dur="{total:.2f}s" repeatCount="indefinite" '
            f'calcMode="discrete" keyTimes="{kts}" values="{vis}"/></rect></clipPath>'
            f'<text x="{x0:.1f}" y="{y:.1f}" font-family="{MONO}" font-size="{size}" '
            f'font-weight="600" fill="{t["accent"]}" clip-path="url(#c{i})" '
            f'xml:space="preserve">{esc(ln)}</text>'
            f'<rect y="{y - size*0.8:.1f}" width="{max(2, size*0.1):.1f}" height="{size*0.95:.1f}" '
            f'fill="{t["accent"]}" opacity="0">'
            f'<animate attributeName="x" dur="{total:.2f}s" repeatCount="indefinite" '
            f'calcMode="discrete" keyTimes="{kts}" values="{cxs}"/>'
            f'<animate attributeName="opacity" dur="{total:.2f}s" repeatCount="indefinite" '
            f'calcMode="discrete" keyTimes="{";".join(f"{v:.4f}" for v in on)}" values="{";".join(ov)}"/>'
            f'</rect>')
        start += durs[i]
    parts.append("</svg>")
    return "".join(parts)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("lines", nargs="*")
    ap.add_argument("--file", help="read lines from a text file, one per line")
    ap.add_argument("-o", "--out", default="typebanner")
    ap.add_argument("--size", type=int, default=26)
    ap.add_argument("--width", type=int, default=600)
    ap.add_argument("--height", type=int, default=56)
    ap.add_argument("--accent")
    a = ap.parse_args()
    if a.file:
        a.lines += [l.strip() for l in open(a.file, encoding="utf-8") if l.strip()]
    if not a.lines:
        sys.exit("give the lines as arguments or with --file")
    longest = max(len(l) for l in a.lines) * a.size * 0.6
    if longest > a.width - 20:
        print(f"warning: longest line is ~{longest:.0f}px, wider than --width {a.width}; "
              "raise --width or shorten it", file=sys.stderr)
    for name in ("dark", "light"):
        write(f"{a.out}-{name}.svg", build(a.lines, theme(name, a.accent), a.size, a.width, a.height))


if __name__ == "__main__":
    main()
