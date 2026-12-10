---
name: gh-audit
description: Scores a GitHub profile out of 100 - bio, photo, pinned repos, profile README, repo descriptions and topics, activity - and lists fixes in the order that gains the most points. Use when the user says "audit my GitHub", "score my GitHub profile", "why doesn't my GitHub look good", "what should I fix on GitHub", "is my GitHub recruiter-ready", or before a job search.
---

# gh-audit

A GitHub profile gets about ten seconds from a recruiter or a possible
collaborator. They see the header, the pinned repos and the top of the
README. Score what they see.

## Look at it for real

Open `github.com/<user>` in the browser, logged out if possible. Look at it
in dark mode, light mode and phone width. Read it as a stranger. Then open
each pinned repo.

If the profile repo exists, clone it and run the checker from the gh-profile
skill:

```bash
python "${CLAUDE_PLUGIN_ROOT}/skills/gh-profile/scripts/check_readme.py" README.md
```

## Score it

| # | item | pts | full marks looks like |
| --- | --- | --- | --- |
| 1 | Photo | 5 | a real, recognisable face (or a deliberate mark), not the default identicon |
| 2 | Name and bio | 10 | real name; bio says what you build and for whom in one line, not a list of adjectives |
| 3 | Links | 5 | location, portfolio or LinkedIn, and a reachable email or contact route |
| 4 | Profile README exists | 5 | the `<user>/<user>` repo is public and has a README |
| 5 | README top screen | 15 | above the fold: who you are, what you do, one way to reach you. No wall of badges |
| 6 | README integrity | 10 | no broken images, no error cards, both themes look right, readable on a phone |
| 7 | Pinned repos | 15 | 4-6 pinned, your best work, not forks or tutorial clones |
| 8 | Pinned repo quality | 15 | each has a description, topics, a README with a screenshot or demo link, and a live URL if it is a web app |
| 9 | Activity | 10 | contributions across most months of the last year; long gaps explained by pinned work |
| 10 | Consistency | 10 | one name, photo and one-line pitch shared with LinkedIn and portfolio |

Be strict. Most profiles score 35-55 the first time. A generous score is
useless to the user.

## Output

```
GITHUB SCORE  47/100

  photo                 5/5
  name + bio            3/10   "Student | Developer | Learner" says nothing
  pinned repos          6/15   2 of 5 are course assignments
  pinned repo quality   4/15   no descriptions, no topics, no screenshots
  README integrity      2/10   2 broken images (github-readme-stats is down)
  ...

FIX FIRST (most points per minute)
1. Bio (+6): three options below
2. Pins (+7): swap X and Y for Z; run gh-repo-polish on each
3. ...
```

Then give the rewrites as copy-ready text: three bio options (160 characters
max), and which repos to pin and why.

Changing the bio, photo or pins happens in the user's GitHub settings. Give
the text and the steps; the user makes the change. For README and repo fixes,
hand off to `gh-profile` or `gh-repo-polish`. Re-score after the fixes, and
report the new score honestly.
