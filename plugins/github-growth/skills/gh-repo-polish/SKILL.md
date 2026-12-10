---
name: gh-repo-polish
description: Makes one repository presentable - a README that sells it in the first screen, a one-line description, topics, a homepage link, a social preview image, and a release. Use when the user says "polish this repo", "write a README for my project", "make this repo look professional", "prepare this for my portfolio", "what should my repo description be", or before pinning a repo or adding it to the profile README.
---

# gh-repo-polish

Most people who open a repo read the first screen of its README and leave.
That screen has to say what the project is, show it, and say how to run it.

## Read the code first

Clone the repo and read it before writing anything: entry point, dependency
file, scripts, any existing README, the last 20 commits. Work out what it
actually does. Do not describe features that are not in the code.

Ask the user for only what the code cannot say: who it is for, the one
result they are proudest of, a live URL, a screenshot or GIF.

## The README, in this order

1. **Title and one line.** What it is and who it is for. No "A simple app that..."
2. **The picture.** Screenshot or GIF directly under the title. If none
   exists, say where it goes: `![demo](docs/demo.png)` and flag it.
3. **Live link and badges.** Demo URL first. At most four badges, one style.
4. **Why.** Two or three sentences: the problem and what is different here.
5. **Features.** Up to six bullets, each a thing a user can do, not a technology.
6. **Quick start.** Copy-paste commands that work from a fresh clone.
   Test them in the workspace if the stack allows. If a step needs a secret,
   use a `.env.example`, never a real value.
7. **How it works.** A short paragraph, or a small Mermaid diagram if there is real architecture.
8. **Stack.** One line.
9. **Roadmap / status**, if the project is ongoing.
10. **Licence.** If there is none, tell the user that without one nobody
    may legally reuse the code, and offer MIT. Their choice.

Keep it under about 150 lines. Longer material belongs in `docs/`.

## The metadata

Give copy-ready values:
- **Description** (under 120 characters, no ending full stop)
- **Topics**: 5-10 lowercase tags people actually search for
- **Homepage**: the live URL
- **Social preview**: 1280x640. Offer to build it as SVG, then PNG: project
  name, the one-liner, the accent colour from the profile's `theme.py`

## Publish, only on a yes

Show the README and the diff. Push only after the user says yes; this is
public. Description, topics, homepage and social preview are set in the
repo's settings (the gear beside "About" on the repo page), which the user
does themselves unless a connected GitHub tool can set them and they ask for it.

If the repo is featured on the profile, update `assets/projects.json` in the
profile repo too, so the project card picks up the new description.
