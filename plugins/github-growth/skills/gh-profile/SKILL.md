---
name: gh-profile
description: Builds or refreshes a distinctive GitHub profile README - dot-matrix portrait hero, self-hosted typing banner, skill and language radars, 3D contribution calendar, snake, stat cards and project cards, all in matching dark and light versions, kept fresh by GitHub Actions. Use when the user says "make my GitHub profile stand out", "profile README", "redo my GitHub page", "update my GitHub profile", "add a project to my profile", "change my banner", or shares another profile and wants one like it.
---

# gh-profile

Build the profile README that lives in the special repo named exactly after
the username (`github.com/<user>/<user>`). Its README is what GitHub shows on
the profile page.

Read `references/design.md` in this folder before designing anything. It
records what makes a profile like this feel designed, and the three things
that broke on the reference profile when inspected in a browser.

## 1. Gather, in one batched question

- GitHub username
- A photo of themselves (any background; it gets cut out) - or "no portrait"
- Accent colour, or "keep GitHub green"
- Three banner lines: name, what they build in about five words, one line people remember
- The `whoami` facts: what they are building now, where to see it, what they are learning, one human fact
- Socials worth linking (LinkedIn, email, portfolio, LeetCode, Kaggle, etc.)
- Up to four repos to feature
- 5-8 skills with an honest 0-100 self-rating

If the user has an existing profile repo, clone it first and keep anything
they wrote. If the user is also using the linkedin-growth plugin and has a
voice profile, use it for the `whoami` text.

Never invent facts, ratings, projects or numbers. Leave a visible
`{{placeholder}}` and say so; `check_readme.py` will refuse to pass until it
is filled.

## 2. Build it in the working directory

Copy from this skill folder into a new directory named after the username:

```
scripts/*.py                      -> scripts/
templates/workflows/*.yml         -> .github/workflows/
templates/assets/*                -> assets/   (then fill skills.json, projects.json, banner.txt)
templates/README.md.tmpl          -> README.md (then fill every {{...}})
```

Filling the README:
- `{{BADGES}}`: one row of shields.io `for-the-badge` badges, one style only,
  e.g. `<a href="URL"><img src="https://img.shields.io/badge/LinkedIn-0A66C2?style=for-the-badge&logo=linkedin&logoColor=white" alt="LinkedIn"></a>`
- `{{SKILLICONS}}`: comma-separated skillicons.dev ids, 10-16 of them
- `{{PROJECT_TABLE}}`: a 2x2 `<table>` of `<picture>` blocks pointing at
  `assets/card-<repo>-dark.svg` / `-light.svg`, each wrapped in a link to the repo
- `{{ACCENT_HEX}}`: accent without the `#`
- `{{FOOTER_BINARY}}`: a short phrase in 8-bit binary, or delete the line

If the accent is not the default, set `ACCENT` and `ACCENT_LIGHT` in
`scripts/theme.py` (the light one darker, so it passes contrast on white).

### Preparing the photo

Any photo works, including full-length shots against a busy background.
Prepare it once, locally (it does not change daily):

```bash
pip install pillow numpy "rembg[cpu]"
python scripts/prep_photo.py photo.jpg -o assets/
python scripts/dotify.py assets/portrait-cutout.png -o assets/portrait --animate --cols 90
```

`prep_photo.py` cuts the person out, crops to head and shoulders, corrects
white balance and levels (on the person only, keeping skin warm), upscales,
and writes `avatar.png` for the GitHub profile picture. `dotify.py` then uses
the cut-out's transparency as its mask, so dark hair and clothing survive.

Render both portrait files and look at them before going on. Colour mode
keeps a minimum dot size so the photo's own colours draw the face, and the
dark version lifts shadows so a dark suit does not vanish into the page.
If the auto crop is off, rerun `prep_photo.py` with `--box left,top,size`.
Do not commit the original photo or the cut-out PNG unless the user wants
them public; only the SVGs are needed.

The avatar is uploaded by the user at github.com/settings/profile. Never
upload it for them.

The daily assets (radars, cards, calendar, banner) are drawn by the workflow
from live data. To preview before pushing, write a sample `assets/ghdata.json`
by hand (or run `scripts/ghdata.py` where the GitHub API is reachable) and
run the same commands as the `Draw` step in
`.github/workflows/profile-assets.yml`.

## 3. Check, then show

```bash
python scripts/check_readme.py README.md
```

Every FIX line must be resolved. Then render the SVGs on both a dark
(#0d1117) and a white background and look at them, including at phone width.
Show the user the result before anything is pushed.

## 4. Publish - only on an explicit yes

Pushing changes their public profile. Ask first, every time. Then push to the
`<user>/<user>` repo (create it public if it does not exist; the repo must be
public or every image breaks).

Then the user does three things in GitHub settings themselves. Never handle
their tokens:

1. Repo -> Settings -> Actions -> General -> Workflow permissions -> **Read and write** -> Save
2. Optional, for the 3D calendar and streaks: create a classic token with
   `read:user` at github.com/settings/tokens, add it as the repo secret
   `METRICS_TOKEN`. Without it, delete the calendar block from the README.
3. Actions tab -> run **Profile assets** and **Snake** once by hand

Afterwards open the profile in the browser, in dark and light, and confirm
every section rendered. Broken images usually mean the repo is private, the
workflow permission step was skipped, or the snake has not run yet.

## Refreshing later

- New featured project: edit `assets/projects.json`, push. The workflow redraws.
- New banner lines: edit `assets/banner.txt`.
- Skills changed: edit `assets/skills.json`.
- New photo: rerun `dotify.py` locally.

Each is a small, reviewable commit. Show the diff and ask before pushing.
