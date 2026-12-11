"""claude-terminal-touch: an intro for the question card, drawn with ttfx.

card_args() picks a random ttfx effect and its options in the active Omarchy
theme's colours. The card (question-card/shell.qml) runs ttfx itself, over a grid
laid out like its own text, so the effect draws the real window:

  {"pre": [global options], "effect": name, "post": [effect options]}

None on battery, without ttfx, or with CLAUDE_TOUCH_FX=0.

render() is the older whole-text renderer, kept for testing effects from Python.
"""
import glob
import json
import os
import random
import re
import subprocess
import textwrap
import time

# Effects that end by themselves when unpaced. matrix and thunderstorm run on the
# wall clock instead, and unpaced they write gigabytes in a few seconds: never them.
EFFECTS = [
    "beams", "binarypath", "blackhole", "bouncyballs", "bubbles", "burn", "colorshift",
    "crumble", "decrypt", "errorcorrect", "expand", "fireworks", "highlight", "laseretch",
    "middleout", "orbittingvolley", "overflow", "pour", "print", "rain", "randomsequence",
    "rings", "scattered", "slice", "slide", "smoke", "spotlights", "spray", "swarm", "sweep",
    "synthgrid", "unstable", "vhstape", "waves", "wipe",
]
MAX_OUTPUT = 24 * 1024 * 1024   # bytes of ttfx output before giving up
MAX_SECONDS = 3.0
PLAY_FRAMES = 96                 # frames kept: about 1.6 s at 60 fps
THEME = os.path.expanduser("~/.local/state/omarchy/current/theme/colors.toml")


def on_ac_power():
    """True on mains power, or on a machine with no mains supply listed (a desktop)."""
    mains = []
    for d in glob.glob("/sys/class/power_supply/*"):
        try:
            with open(os.path.join(d, "type")) as f:
                if f.read().strip() != "Mains":
                    continue
            with open(os.path.join(d, "online")) as f:
                mains.append(f.read().strip() == "1")
        except OSError:
            continue
    return any(mains) if mains else True


def enabled():
    return (os.environ.get("CLAUDE_TOUCH_FX", "1") != "0" and on_ac_power()
            and bool(subprocess.run(["sh", "-c", "command -v ttfx"], capture_output=True).stdout))


def palette():
    """Theme colours as hex without '#': (gradient stops, background)."""
    colors = {}
    try:
        with open(THEME) as f:
            for line in f:
                m = re.match(r'\s*([a-z_]+)\s*=\s*"#([0-9a-fA-F]{6})"', line)
                if m:
                    colors[m.group(1)] = m.group(2)
    except OSError:
        pass
    # Only what the theme shows on the desktop: its accent and its text colour (the
    # terminal palette's red, magenta... are defined but most themes never show them).
    pick = [colors.get(k) for k in ("accent", "bright_foreground", "foreground")]
    stops = [c for c in pick if c] or ["8A008A", "00D1FF", "ffffff"]
    seen = []
    for c in stops:  # gradients need distinct stops
        if c.lower() not in seen:
            seen.append(c.lower())
    return seen, colors.get("background", "000000")


def color_options(effect):
    """The effect's colour options: (lists of colours, single colours).
    Lists are its gradient stops and colour sets (--ciphertext-colors, --rain-colors...)."""
    try:
        h = subprocess.run(["ttfx", effect, "--help"], capture_output=True, text=True, timeout=2).stdout
    except (OSError, subprocess.TimeoutExpired):
        return [], []
    names = set(re.findall(r"^\s+(--[a-z-]+)\b", h, re.M))
    lists = sorted(n for n in names if n.endswith("-gradient-stops") or n.endswith("-colors"))
    singles = sorted(n for n in names if n.endswith("-color") and "background" not in n)
    return lists, singles


def card_text(question, labels, cols):
    lines = []
    for para in str(question).splitlines() or [""]:
        lines += textwrap.wrap(para, cols) or [""]
    lines.append("")
    for n, label in enumerate(labels, 1):
        lines += textwrap.wrap(f"{n:>2}  {label}", cols)[:1]
    return lines[:24]


SGR = re.compile(r"\x1b\[([0-9;]*)m")
OTHER = re.compile(r"\x1b(?:\[[0-9;?]*[A-Za-z]|[78])")


def parse_line(line):
    runs, color, buf = [], "", []
    pos = 0
    for m in SGR.finditer(line):
        buf.append(OTHER.sub("", line[pos:m.start()]))
        text = "".join(buf)
        if text:
            if runs and runs[-1][1] == color:
                runs[-1][0] += text
            else:
                runs.append([text, color])
        buf = []
        p = [int(x) for x in m.group(1).split(";") if x.isdigit()]
        if not p or p == [0]:
            color = ""
        elif len(p) >= 5 and p[0] == 38 and p[1] == 2:
            color = "#%02x%02x%02x" % tuple(max(0, min(255, v)) for v in p[2:5])
        pos = m.end()
    tail = OTHER.sub("", line[pos:])
    if tail:
        if runs and runs[-1][1] == color:
            runs[-1][0] += tail
        else:
            runs.append([tail, color])
    return runs


def render(lines, out_path, cols):
    if not lines or not enabled():
        return False
    rows = len(lines)
    effect = random.choice(EFFECTS)
    stops, bg = palette()
    args = ["ttfx", "--canvas-width", str(cols), "--canvas-height", str(rows),
            "--ignore-terminal-dimensions", "--frame-rate", "0",
            "--terminal-background-color", bg, effect]
    lists, singles = color_options(effect)
    for opt in lists:
        args += [opt, *stops]
    for opt in singles:
        args += [opt, stops[0]]
    try:
        p = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                             stderr=subprocess.DEVNULL)
    except OSError:
        return False
    try:
        p.stdin.write("\n".join(lines).encode())
        p.stdin.close()
    except OSError:
        pass
    data, deadline = bytearray(), time.time() + MAX_SECONDS
    try:
        while True:
            chunk = p.stdout.read1(1 << 20)
            if not chunk:
                break
            data += chunk
            if len(data) > MAX_OUTPUT or time.time() > deadline:
                p.kill()
                return False
    finally:
        try:
            p.kill()
        except OSError:
            pass
        p.wait()
    text = data.decode("utf-8", "replace")
    chunks = re.split(r"\x1b7\x1b\[\d+A", text)[1:]
    if not chunks:
        return False
    if len(chunks) > PLAY_FRAMES:  # keep evenly spaced frames, always the last
        step = (len(chunks) - 1) / (PLAY_FRAMES - 1)
        chunks = [chunks[round(i * step)] for i in range(PLAY_FRAMES)]
    frames = []
    for c in chunks:
        c = c.replace("\x1b8", "")
        if c.startswith("\n"):
            c = c[1:]
        frames.append([parse_line(l) for l in c.split("\n")[:rows]])
    with open(out_path, "w") as f:
        json.dump({"cols": cols, "rows": rows, "effect": effect, "frames": frames}, f,
                  separators=(",", ":"))
    return True


# The theme colours the desktop shows (bar, menus, text, selection): the only ones
# the card's effect may draw in.
SHOWN = {"accent", "selection", "muted", "background", "dark_background", "darker_background",
         "lighter_background", "foreground", "dark_foreground", "light_foreground", "bright_foreground"}


def card_args():
    if not enabled():
        return None
    effect = random.choice(EFFECTS)
    stops, bg = palette()
    lists, singles = color_options(effect)
    post = []
    for opt in lists:
        post += [opt, *stops]
    for opt in singles:
        post += [opt, stops[0]]
    # Every colour the theme defines: the card snaps each drawn colour to the nearest
    # one, so blends and fades between stops never show a colour outside the theme.
    theme = []
    try:
        for m in re.finditer(r'^\s*([a-z_]+)\s*=\s*"#([0-9a-fA-F]{6})"', open(THEME).read(), re.M):
            if m.group(1) in SHOWN and m.group(2).lower() not in theme:
                theme.append(m.group(2).lower())
    except OSError:
        pass
    return {"pre": ["--terminal-background-color", bg], "effect": effect, "post": post, "theme": theme}
