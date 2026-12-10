# GitHub Growth

GitHub Growth handles how you come across on GitHub. It builds a profile README whose graphics redraw themselves every day, scores a profile out of 100 with fixes ranked by points, and gets one repo ready to pin. It never pushes to your account until you say yes.

```
claude plugin marketplace add Ebraheem-03/ebraheem-claude-kits
claude plugin install github-growth@ebraheem-claude-kits
```

Then ask Claude for what you want: "make my GitHub profile stand out", "audit my GitHub" or "polish this repo".

## Skills

| Skill | What it does |
| --- | --- |
| `gh-profile` | Builds or refreshes the README in your `<user>/<user>` repo: dot-matrix portrait, typing banner, skill and language radars, 3D contribution calendar, snake, stat cards and project cards. Each graphic comes in a dark and a light version, and a GitHub Action redraws them all once a day |
| `gh-audit` | Scores a profile out of 100 on ten items (photo, bio, links, README, pinned repos, activity, consistency) and lists fixes in the order that earns the most points first, with copy-ready bio options |
| `gh-repo-polish` | Reads a repo's code, then writes a README whose first screen says what it is, shows it and says how to run it, plus a description, topics and a social preview image |

## How the profile stays up

The graphics come from small Python scripts that are copied into your own profile repo. They use only the standard library, so no shared third-party card service can rate-limit or break your page. A daily workflow fetches your GitHub data once (`ghdata.py`), draws every SVG from it, and then runs `check_readme.py`. That check refuses to commit if an image is missing, if a card contains an error message, if a file is over 1 MB, or if a template placeholder is still there.

You do two things in GitHub settings yourself, and the skill walks you through both: allow Actions to write to the profile repo, and, if you want the 3D calendar and streaks, add a `METRICS_TOKEN` secret with `read:user`. Claude never handles your tokens.

## How it's tested

`tests/run.sh` runs every drawing script against a fixed sample of GitHub data. It checks that each dark and light SVG parses and stays under 1 MB, that repo text is escaped, that a description in `projects.json` overrides the repo's own, and that streaks are counted the way GitHub counts them (an empty today doesn't break the run). It also feeds `check_readme.py` a clean README, which must pass, and four broken ones, which must fail. When Pillow is installed, it draws a dot-matrix portrait from a test image too.

## Limits

- The portrait needs Pillow. Cutting a person out of a busy photo needs `rembg`, which downloads a model of about 176 MB the first time it runs. Both happen once, on your machine.
- Without `METRICS_TOKEN` there is no contribution calendar or streak; everything else still draws.
- The audit is a rubric that Claude applies by looking at your profile in a browser. The score is Claude's judgement against that rubric, and it's strict on purpose.
- Bio, photo, pinned repos, description and topics are set in your GitHub settings. The skills give you the text and the steps.
