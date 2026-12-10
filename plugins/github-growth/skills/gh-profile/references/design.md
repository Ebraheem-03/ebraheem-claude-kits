# What makes a profile like this feel designed

Notes from going through github.com/gargibhardwaj24 section by section in a
real browser (dark, light, and a 375px phone width), September 2026. Use
these as principles. Do not copy that profile: its repo has no licence, and a
profile that looks like someone else's defeats the point.

## The six moves that make it work

1. **One face, rendered as a technique, not a photo.** The hero is the owner's
   portrait turned into a dot matrix. It is personal (a real face) and
   technical (it is obviously generated) at the same time, and it animates in
   row by row. This one element carries most of the identity.
   Ours: `dotify.py`. Pick a photo with a plain background.

2. **One accent colour, used everywhere.** Everything generated uses the same
   green as GitHub's contribution squares (#39d353), so the charts look like
   they belong to the page, not pasted onto it. The typing text, radar fill,
   stat numbers and card titles all share it. Choosing the accent is the
   single biggest design decision; `theme.py` holds it.

3. **A repeated heading motif.** Every section title is `~/ name` with the
   `~/` in inline code, which reads as a terminal prompt. A repeated device
   like this makes nine different widgets read as one page. Pick one motif
   and never break it.

4. **Monospace for identity, sans for reading.** The typing banner and the
   `$ cat about.txt` block are monospace; the actual paragraph is normal text.
   Code styling only where it is decoration.

5. **Dual-theme assets.** Every chart ships a -dark and a -light file inside
   `<picture>` with `prefers-color-scheme`. That is why the page still looks
   intentional when the viewer is in light mode. Any asset without this
   looks broken for half your visitors.

6. **Centered column, generous rules.** Everything is centred inside
   `<div align="center">`, with `---` between sections. On a phone it simply
   stacks, which is why it survived the 375px check.

## What went wrong on that profile (and what we do instead)

| seen in the browser | cause | our fix |
| --- | --- | --- |
| Blank space under the portrait for a second or two on load; the typing banner pops in late | banner served by an external typing-SVG service | `typebanner.py` writes the animated SVG into the repo |
| Bright white slab across the 3D calendar in dark mode | lowlighter/metrics isocalendar draws a light base plane regardless of theme | `isocal.py` draws dark and light versions |
| "Achievements - Unexpected error" card on the live profile | a metrics workflow step failed and committed its error card | dropped that widget; `check_readme.py` blocks any SVG containing an error message from being committed |
| Radar labels tiny on phones | two 400px charts side by side in a table | acceptable trade-off; keep radars to 5-8 short labels |

## Section order and why

1. Hero: portrait, typing banner (name, then what you do, then one memorable line), socials, view counter
2. `whoami`: four bullets max. What you are building now, where to see it, what you are learning, one human fact
3. `toolbox`: skill icons, 10-16 of them. Only tools you would be happy to be interviewed on
4. `skill radar`: self-rated beside measured. The pairing is the clever bit: what you claim next to what your repos show
5. `contribution calendar`: 3D calendar, then the snake
6. `the numbers`: stat card and language bar
7. `selected work`: four repo cards, 2x2, each linking to the repo, plus a small table with live links and stack
8. Footer: a line in binary or a small joke. Tiny (`<sub>`), and optional

The page reads top to bottom as: who, what, how good, how active, what built.
Keep that arc even if you drop sections.

## Things that make it look cheap

- Five different badge styles. Use one (`for-the-badge`) or none.
- Trophy walls and "GitHub stats" cards from shared public instances. They break, and they all look the same.
- More than one animated thing in the same viewport.
- Emoji in every heading.
- A skills list with 40 icons.
- An empty `projects.json`: the selected-work section is what a recruiter clicks.
