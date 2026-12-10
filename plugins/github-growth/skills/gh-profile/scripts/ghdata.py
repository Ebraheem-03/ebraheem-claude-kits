#!/usr/bin/env python3
"""Fetch everything the profile assets need from GitHub, once, into one JSON.

  GITHUB_TOKEN=... python ghdata.py USERNAME -o assets/ghdata.json

Every other script reads that JSON, so the API is hit once per run.
With a personal access token (read:user) you also get the contribution
calendar and streaks; with only the Actions GITHUB_TOKEN you get repos,
stars, followers and languages, and the calendar tiles are left out.
Standard library only.
"""
import argparse
import datetime as dt
import json
import os
import sys
import urllib.error
import urllib.request

API = "https://api.github.com"


def req(url, token, body=None):
    headers = {"Accept": "application/vnd.github+json", "User-Agent": "profile-assets"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    data = json.dumps(body).encode() if body is not None else None
    r = urllib.request.Request(url, data=data, headers=headers)
    with urllib.request.urlopen(r, timeout=30) as resp:
        return json.load(resp)


def repos(user, token):
    out, page = [], 1
    while True:
        batch = req(f"{API}/users/{user}/repos?per_page=100&page={page}&type=owner", token)
        out += batch
        if len(batch) < 100:
            return out
        page += 1


def calendar(user, token):
    q = """query($u:String!){user(login:$u){contributionsCollection{
      contributionCalendar{totalContributions weeks{contributionDays{date contributionCount}}}}}}"""
    d = req(f"{API}/graphql", token, {"query": q, "variables": {"u": user}})
    if "errors" in d:
        raise RuntimeError(d["errors"][0].get("message"))
    cal = d["data"]["user"]["contributionsCollection"]["contributionCalendar"]
    days = [(x["date"], x["contributionCount"]) for w in cal["weeks"] for x in w["contributionDays"]]
    return cal["totalContributions"], days


def streaks(days):
    today = dt.date.today().isoformat()
    longest = cur = 0
    for _, n in days:
        cur = cur + 1 if n else 0
        longest = max(longest, cur)
    # current streak: count back from today, forgiving today if it is still empty
    current = 0
    seq = [n for d, n in days if d <= today]
    if seq and seq[-1] == 0:
        seq = seq[:-1]
    for n in reversed(seq):
        if not n:
            break
        current += 1
    return current, longest


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("user")
    ap.add_argument("-o", "--out", default="assets/ghdata.json")
    ap.add_argument("--skip-langs", action="store_true", help="skip per-repo language calls")
    a = ap.parse_args()
    token = os.environ.get("GITHUB_TOKEN")

    try:
        profile = req(f"{API}/users/{a.user}", token)
        rs = [r for r in repos(a.user, token) if not r.get("fork")]
    except urllib.error.HTTPError as e:
        sys.exit(f"GitHub API refused the request ({e.code}). Set GITHUB_TOKEN and retry.")

    langs = {}
    if not a.skip_langs:
        for r in rs:
            try:
                for k, v in req(r["languages_url"], token).items():
                    langs[k] = langs.get(k, 0) + v
            except urllib.error.HTTPError:
                pass

    data = {
        "user": a.user,
        "name": profile.get("name") or a.user,
        "followers": profile.get("followers", 0),
        "public_repos": profile.get("public_repos", len(rs)),
        "stars": sum(r.get("stargazers_count", 0) for r in rs),
        "languages": dict(sorted(langs.items(), key=lambda kv: -kv[1])),
        "repos": {r["name"]: {
            "description": r.get("description") or "",
            "stars": r.get("stargazers_count", 0),
            "forks": r.get("forks_count", 0),
            "language": r.get("language") or "",
            "homepage": r.get("homepage") or "",
            "topics": r.get("topics", []),
            "pushed_at": r.get("pushed_at"),
        } for r in rs},
        "generated": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d %H:%M UTC"),
    }
    try:
        total, days = calendar(a.user, token) if token else (None, [])
        if days:
            cur, longest = streaks(days)
            data.update(contributions=total, current_streak=cur,
                        longest_streak=longest, days=days)
    except Exception as e:  # the built-in Actions token cannot read this; fine
        print(f"note: no contribution calendar ({e}); add a METRICS_TOKEN secret to get it",
              file=sys.stderr)

    os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=1)
    print(f"wrote {a.out}: {len(rs)} repos, {data['stars']} stars, "
          f"{'calendar ok' if 'days' in data else 'no calendar'}")


if __name__ == "__main__":
    main()
