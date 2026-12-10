"""Shared palette for every generated asset.

Each generator writes a -dark and a -light file so the README can swap them
with <picture> + prefers-color-scheme. Colours match GitHub's own UI so the
assets sit on the page instead of floating on it.

Override the accent with --accent on any script, or edit ACCENT below.
"""

ACCENT = "#39d353"          # GitHub contribution green
ACCENT_LIGHT = "#1a7f37"    # same hue, darkened to pass contrast on white

THEMES = {
    "dark": {
        "bg": "#0d1117", "panel": "#161b22", "border": "#30363d",
        "text": "#e6edf3", "muted": "#8b949e", "grid": "#21262d",
        "empty": "#161b22",
        "ramp": ["#0e4429", "#006d32", "#26a641", "#39d353"],
    },
    "light": {
        "bg": "#ffffff", "panel": "#f6f8fa", "border": "#d0d7de",
        "text": "#1f2328", "muted": "#656d76", "grid": "#eaeef2",
        "empty": "#ebedf0",
        "ramp": ["#9be9a8", "#40c463", "#30a14e", "#216e39"],
    },
}

SANS = "ui-sans-serif,-apple-system,Segoe UI,Helvetica,Arial,sans-serif"
MONO = "JetBrains Mono,ui-monospace,SFMono-Regular,Menlo,Consolas,monospace"


def theme(name, accent=None):
    t = dict(THEMES[name])
    if accent:
        t["accent"] = accent
    else:
        t["accent"] = ACCENT if name == "dark" else ACCENT_LIGHT
    return t


def esc(s):
    return (str(s).replace("&", "&amp;").replace("<", "&lt;")
            .replace(">", "&gt;").replace('"', "&quot;"))


def write(path, svg):
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(svg)
    print(f"wrote {path} ({len(svg):,} bytes)")
