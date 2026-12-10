#!/usr/bin/env bash
# GitHub Growth tests: run every profile script against a fixed sample of
# GitHub data, check the SVGs parse and carry what they should, and check that
# check_readme.py passes a clean README and fails broken ones.
# Plain bash + python3 (standard library only). Runs under bash 3.2 and bash 5.
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
skill="$root/skills/gh-profile"
scripts="$skill/scripts"
py="${PYTHON:-python3}"
export PYTHONDONTWRITEBYTECODE=1
pass=0 failures=0

ok()   { pass=$((pass + 1)); }
fail() { failures=$((failures + 1)); echo "FAIL: $1" >&2; }
check() { # label, command...
  local label="$1"; shift
  if "$@" >/dev/null 2>&1; then ok; else fail "$label"; fi
}
check_not() {
  local label="$1"; shift
  if "$@" >/dev/null 2>&1; then fail "$label (should have failed)"; else ok; fi
}
svg_ok() { # file: exists, parses as XML, root is <svg>, under 1 MB
  "$py" - "$1" <<'EOF'
import os, sys, xml.etree.ElementTree as ET
f = sys.argv[1]
assert os.path.getsize(f) < 1_000_000
assert ET.parse(f).getroot().tag.endswith("svg")
EOF
}
has() { grep -q -- "$2" "$1"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/assets"
cd "$work" || exit 1

# --- Sample data in the shape ghdata.py writes ---
"$py" - <<'EOF'
import datetime as dt, json
today = dt.date.today()
days = []
for i in range(364, -1, -1):
    d = today - dt.timedelta(days=i)
    n = 0 if i % 9 == 0 else (i * 7) % 11
    days.append([d.isoformat(), n])
days[-1][1] = 0          # today still empty: must not break the current streak
days[-2][1] = days[-3][1] = days[-4][1] = 3
data = {
  "user": "octo-sample", "name": "Octo Sample", "followers": 42, "public_repos": 5, "stars": 31,
  "languages": {"Python": 52000, "TypeScript": 31000, "Shell": 9000, "Go": 4000, "HTML": 2000},
  "repos": {
    "alpha-api": {"description": "Fast API for alpha things & <tests>", "stars": 20, "forks": 3,
                  "language": "Python", "homepage": "", "topics": ["api"], "pushed_at": "2026-12-01T00:00:00Z"},
    "beta-web":  {"description": "", "stars": 11, "forks": 0, "language": "TypeScript",
                  "homepage": "https://example.com", "topics": [], "pushed_at": "2026-11-01T00:00:00Z"}
  },
  "generated": "2026-12-10 00:00 UTC",
  "contributions": sum(n for _, n in days), "current_streak": 3, "longest_streak": 9, "days": days
}
json.dump(data, open("assets/ghdata.json", "w"))
json.dump({"projects": [{"repo": "alpha-api"}, {"repo": "beta-web", "description": "Overridden description"}]},
          open("assets/projects.json", "w"))
json.dump({"title": "Skill Radar", "axes": [{"label": l, "value": v} for l, v in
          [("Python", 80), ("TypeScript", 70), ("SQL", 60), ("ML", 55), ("DevOps", 50), ("Testing", 65)]]},
          open("assets/skills.json", "w"))
open("assets/banner.txt", "w").write("Octo Sample\nBuilds small sharp tools\nShips on Fridays\n")
EOF

# --- Scripts run and write both themes ---
check "radar --skills runs" "$py" "$scripts/radar.py" --skills assets/skills.json -o assets/radar
check "radar --langs runs"  "$py" "$scripts/radar.py" --langs assets/ghdata.json -o assets/radar-langs --limit 7
check "cards runs"          "$py" "$scripts/cards.py" --data assets/ghdata.json --projects assets/projects.json --out assets
check "typebanner runs"     "$py" "$scripts/typebanner.py" -o assets/typing --file assets/banner.txt
check "isocal runs"         "$py" "$scripts/isocal.py" --data assets/ghdata.json -o assets/isocal

for f in radar radar-langs typing isocal card-alpha-api card-beta-web; do
  for m in dark light; do
    check "$f-$m.svg is valid SVG" svg_ok "assets/$f-$m.svg"
  done
done
for f in assets/*.svg; do
  check "$(basename "$f") has no error text" "$py" -c "
import re,sys
b=open(sys.argv[1]).read()
sys.exit(1 if re.search(r'unexpected error|traceback|bad credentials', b, re.I) else 0)" "$f"
done

# --- Content ---
check "skill radar labels every axis"    has assets/radar-dark.svg "Testing"
if grep -q ">Shell<" assets/radar-langs-dark.svg; then fail "language radar should exclude Shell"; else ok; fi
check "language radar shows Python"      has assets/radar-langs-dark.svg "Python"
check "card shows repo name"             has assets/card-alpha-api-dark.svg "alpha-api"
check "card escapes & and <"             has assets/card-alpha-api-dark.svg "&amp;"
if grep -q "<tests>" assets/card-alpha-api-dark.svg; then fail "card must escape <tests>"; else ok; fi
check "projects.json description wins"   has assets/card-beta-web-dark.svg "Overridden description"
check "banner types each line"           has assets/typing-dark.svg "Ships on Fridays"
if [ "$(cat assets/radar-dark.svg)" != "$(cat assets/radar-light.svg)" ]; then ok; else fail "dark and light radar are identical"; fi

# --- isocal without a calendar exits non-zero so the workflow can skip it ---
"$py" -c "import json;d=json.load(open('assets/ghdata.json'));d.pop('days');json.dump(d,open('nocal.json','w'))"
check_not "isocal with no calendar" "$py" "$scripts/isocal.py" --data nocal.json -o assets/none

# --- --accent recolours ---
check "radar --accent runs" "$py" "$scripts/radar.py" --skills assets/skills.json -o accent --accent "#ff5500"
check "accent colour is used" grep -qi "ff5500" accent-dark.svg

# --- streaks(): today forgiven, gaps break the run ---
check "streaks counts back from yesterday" "$py" - "$scripts" <<'EOF'
import sys, datetime as dt
sys.path.insert(0, sys.argv[1])
from ghdata import streaks
t = dt.date.today()
day = lambda i: (t - dt.timedelta(days=i)).isoformat()
cur, lon = streaks([(day(5), 1), (day(4), 0), (day(3), 2), (day(2), 2), (day(1), 1), (day(0), 0)])
assert (cur, lon) == (3, 3), (cur, lon)
cur, lon = streaks([(day(2), 1), (day(1), 1), (day(0), 4)])
assert (cur, lon) == (3, 3), (cur, lon)
cur, lon = streaks([(day(1), 0), (day(0), 0)])
assert (cur, lon) == (0, 0), (cur, lon)
EOF

# --- check_readme.py: clean README passes ---
cat > README.md <<'EOF'
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/radar-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="assets/radar-light.svg">
  <img src="assets/radar-light.svg" alt="Skill radar">
</picture>
![banner](assets/typing-dark.svg)
EOF
check "check_readme passes a clean README" "$py" "$scripts/check_readme.py" README.md

# ...and fails each broken case
printf '![x](assets/missing.svg)\n' > bad-missing.md
check_not "check_readme catches a missing image" "$py" "$scripts/check_readme.py" bad-missing.md
printf 'Hi {{NAME}}\n' > bad-placeholder.md
check_not "check_readme catches a {{placeholder}}" "$py" "$scripts/check_readme.py" bad-placeholder.md
printf 'Repo: REPO_ONE\n' > bad-repo.md
check_not "check_readme catches REPO_ONE" "$py" "$scripts/check_readme.py" bad-repo.md
printf '<svg xmlns="http://www.w3.org/2000/svg"><text>Unexpected error: rate limit</text></svg>' > assets/err.svg
printf '![x](assets/err.svg)\n' > bad-error.md
check_not "check_readme catches an error card" "$py" "$scripts/check_readme.py" bad-error.md

# --- The templates ship with placeholders, so the unfilled README must fail ---
cp "$skill/templates/README.md.tmpl" tmpl.md
check_not "unfilled template fails check_readme" "$py" "$scripts/check_readme.py" tmpl.md

# --- Workflow and template sanity ---
for wf in "$skill"/templates/workflows/*.yml; do
  check "$(basename "$wf") has an on: trigger" grep -q '^on:' "$wf"
done
check "profile-assets runs every Draw script" "$py" - "$skill/templates/workflows/profile-assets.yml" <<'EOF'
import sys
w = open(sys.argv[1]).read()
for s in ("ghdata.py", "radar.py", "cards.py", "typebanner.py", "isocal.py", "check_readme.py"):
    assert s in w, s
EOF
for j in "$skill"/templates/assets/*.json; do
  check "$(basename "$j") is valid JSON" "$py" -m json.tool "$j"
done

# --- Skills have a name and description ---
for s in "$root"/skills/*/SKILL.md; do
  check "$(basename "$(dirname "$s")") has name"        grep -q '^name: ' "$s"
  check "$(basename "$(dirname "$s")") has description" grep -q '^description: ' "$s"
done

# --- dotify only when Pillow is there (it is optional for users too) ---
if "$py" -c "import PIL" 2>/dev/null; then
  "$py" -c "
from PIL import Image, ImageDraw
im = Image.new('RGBA', (120, 160), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.ellipse([30, 20, 90, 90], fill=(200, 160, 130, 255)); d.rectangle([20, 95, 100, 160], fill=(40, 40, 60, 255))
im.save('face.png')"
  check "dotify runs on a cut-out" "$py" "$scripts/dotify.py" face.png -o assets/portrait --cols 40
  check "dotify dark is valid SVG"  svg_ok assets/portrait-dark.svg
  check "dotify light is valid SVG" svg_ok assets/portrait-light.svg
else
  echo "note: Pillow not installed, dotify tests skipped"
fi

echo "github-growth: $pass passed, $failures failed"
[ "$failures" -eq 0 ]
