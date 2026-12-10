#!/usr/bin/env python3
"""Pre-push check for a profile README. Catches what breaks a profile quietly.

  python check_readme.py README.md

Checks:
  - every local image the README points at exists
  - every <picture> has both a dark and a light source, and both files exist
  - no SVG is over 1 MB (GitHub's image proxy gives up on big files)
  - no generated SVG contains an error message (a failed workflow step
    commits an "Unexpected error" card and nobody notices)
  - external image services known to rate-limit or go down are listed,
    so you can decide whether to self-host them
  - tracker/placeholder text left over from a template (YOUR_USERNAME etc.)

Exit code 1 if anything must be fixed before pushing. Standard library only.
"""
import os
import re
import sys

FLAKY = {
    "github-readme-stats.vercel.app": "shared instance, rate-limited; use cards.py",
    "github-readme-streak-stats": "shared instance, often 503; use cards.py",
    "github-profile-trophy": "shared instance, returns 402 when over quota; drop or self-host",
    "readme-typing-svg": "external; slow first paint leaves a blank gap; use typebanner.py",
    "activity-graph.herokuapp.com": "heroku free tier is gone; this is dead",
}
PLACEHOLDERS = re.compile(r"YOUR_[A-Z_]+|(PROJECT|REPO)_(ONE|TWO|THREE|FOUR)|\{\{[^}]+\}\}|lorem ipsum", re.I)
ERROR_TEXT = re.compile(r"unexpected error|rate limit|bad credentials|not found|error:", re.I)


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "README.md"
    root = os.path.dirname(os.path.abspath(path))
    text = open(path, encoding="utf-8").read()
    must, should = [], []

    srcs = re.findall(r'(?:src|srcset)="([^"]+)"', text) + re.findall(r"!\[[^\]]*\]\(([^)\s]+)", text)
    local = [s for s in srcs if not re.match(r"https?://|mailto:", s)]
    for s in sorted(set(local)):
        f = os.path.join(root, s)
        if not os.path.exists(f):
            must.append(f"missing file: {s}")
            continue
        if s.endswith(".svg"):
            size = os.path.getsize(f)
            if size > 1_000_000:
                must.append(f"{s} is {size/1e6:.1f} MB; lower --cols or simplify it")
            body = open(f, encoding="utf-8", errors="ignore").read()
            texts = " ".join(re.findall(r">([^<]{3,})<", body))
            if ERROR_TEXT.search(texts):
                must.append(f"{s} contains an error message; a generator step failed")

    for pic in re.findall(r"<picture>(.*?)</picture>", text, re.S):
        schemes = re.findall(r"prefers-color-scheme:\s*(dark|light)", pic)
        if set(schemes) != {"dark", "light"}:
            should.append("a <picture> block is missing its dark or light source")

    for s in set(srcs):
        for host, why in FLAKY.items():
            if host in s:
                should.append(f"external: {host} ({why})")

    for m in sorted(set(m.group(0) for m in PLACEHOLDERS.finditer(text))):
        must.append(f"template placeholder left in: {m}")

    alts = re.findall(r"<img(?![^>]*\balt=)[^>]*>", text)
    if alts:
        should.append(f"{len(alts)} image(s) without alt text")

    print(f"checked {path}: {len(set(srcs))} images, {len(set(local))} local")
    for m in must:
        print(f"  FIX    {m}")
    for m in should:
        print(f"  CHECK  {m}")
    if not must and not should:
        print("  all clear")
    sys.exit(1 if must else 0)


if __name__ == "__main__":
    main()
