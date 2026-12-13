#!/usr/bin/env python3
"""Which uncommitted changes are Claude's, which are the system's, and which are yours.

2026-12-10: A Claude Code session wrote this file. kingof9x asked for it.
Why: Change History turned red while Claude was still working, and kingof9x then
committed Claude's unfinished work. Git cannot tell who changed a file, so this
script works it out from timing, with Claude Code hooks:

  change-ledger.py hook     Claude Code hook (UserPromptSubmit, PreToolUse, Stop,
                            StopFailure, SessionEnd). Reads the hook JSON on stdin.
  change-ledger.py status   For the bar widget: JSON with every uncommitted file sorted
                            into claude / system / mine / left, plus the unread badge count.
  change-ledger.py seen     The widget was opened: the badge starts from zero again.

How files are sorted:
- When a prompt starts, the session is marked busy and a snapshot is taken: the
  uncommitted files in the five repos, each with its size and change time.
- While a session is busy, a file that is new in the list, or changed since the
  snapshot, is Claude's ("claude"). Files already uncommitted before stay as they were.
- shell.json (the bar rewrites it) and the cursor-fx line in ghostty/config
  (the power watcher flips it) are "system".
- 2026-12-12, asked by kingof9x: ~/.claude/settings.json is "system" too when the change
  is only top-level switches (true/false, numbers, short text), because Claude Code
  writes those itself (/config, theme, push notifications). Nested edits (hooks,
  permissions, plugins) stay "mine".
- When Claude stops and leaves changed files uncommitted, they are "left".
- Everything else is "mine": your own edits. Since 2026-12-12 they no longer turn the
  icon red (only errors do); the widget shows a small dot for them.
- A busy mark whose Claude process is gone does not count (a crash can't hide your edits).

Limits: an edit you make while Claude works counts as Claude's.
State: $XDG_RUNTIME_DIR/claude-change-ledger/<session>.json (gone after a reboot);
the badge time is in ~/.local/state/kingof9x.git-history/seen.
"""
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
REPOS = [
    ("config", HOME / ".config"),
    ("etc", Path("/etc")),
    ("notes", HOME / ".agents"),
    ("claude", HOME / ".claude"),
    ("memory", HOME / ".claude/projects/-home-kingof9x-Work/memory"),
]
STATE = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "claude-change-ledger"
SEEN = HOME / ".local/state/kingof9x.git-history/seen"
TASKS = HOME / ".agents/tasks"
SID_RE = re.compile(r"^[A-Za-z0-9_-]{1,100}$")


# ---------------------------------------------------------------- git
def dirty_files(repo):
    """Uncommitted paths of one repo, as {path: fingerprint}. The fingerprint is size and
    change time (stat works on root-only files in /etc too; reading them would not)."""
    if not (repo / ".git").exists():
        return {}
    r = subprocess.run(["git", "-C", str(repo), "-c", f"safe.directory={repo}", "status",
                        "--porcelain", "-z", "-uall", "--ignore-submodules=dirty"],
                       capture_output=True, text=True)
    out, parts, i = {}, r.stdout.split("\0"), 0
    while i < len(parts):
        e = parts[i]
        i += 1
        if len(e) < 4:
            continue
        path = e[3:]
        if e[0] in "RC":          # a rename has the old name next: skip it
            i += 1
        try:
            st = os.lstat(repo / path)
            out[path] = f"{st.st_size}:{st.st_mtime_ns}"
        except OSError:
            out[path] = "gone"
    return out


def cursor_fx_only(repo):
    """True if ghostty/config differs only in the cursor-fx lines (same rule as the Stop hook)."""
    d = subprocess.run(["git", "-C", str(repo), "-c", f"safe.directory={repo}", "diff", "-U0", "--",
                        "ghostty/config"], capture_output=True, text=True).stdout
    lines = [l for l in d.splitlines() if l[:1] in "+-" and not l.startswith(("+++", "---"))]
    return bool(lines) and all(re.match(r"^[-+](config-file = cursor-effects/|# cursor-fx-last = )", l) for l in lines)


# 2026-12-12, Claude Code session, asked by kingof9x: Claude Code itself added
# "agentPushNotifEnabled": true to settings.json, and the widget showed it as kingof9x's edit.
# A top-level line with a plain value is a switch the app writes; anything nested is a real edit.
SETTINGS_SWITCH = re.compile(r'^[-+]  "[A-Za-z][A-Za-z0-9_]{0,60}": (true|false|null|-?[0-9.]+|"[^"\\]{0,200}"),?$')


def app_settings_only(repo):
    """True if ~/.claude/settings.json differs only in top-level switches that Claude Code writes."""
    d = subprocess.run(["git", "-C", str(repo), "-c", f"safe.directory={repo}", "diff", "-U0", "--",
                        "settings.json"], capture_output=True, text=True).stdout
    lines = [l for l in d.splitlines() if l[:1] in "+-" and not l.startswith(("+++", "---"))]
    return bool(lines) and all(SETTINGS_SWITCH.match(l) for l in lines)


def is_system(key, repo, path):
    if key == "claude":
        return path == "settings.json" and app_settings_only(repo)
    if key != "config":
        return False
    if path == "omarchy/shell.json":
        return True
    return path == "ghostty/config" and cursor_fx_only(repo)


def snapshot():
    return {key: dirty_files(repo) for key, repo in REPOS}


# ---------------------------------------------------------------- sessions
def claude_pid():
    """The nearest parent process called "claude": the session that runs this hook."""
    pid = os.getppid()
    for _ in range(12):
        try:
            if Path(f"/proc/{pid}/comm").read_text().strip() == "claude":
                return pid
            pid = int(Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[1])
        except (OSError, ValueError, IndexError):
            break
        if pid <= 1:
            break
    return 0


def alive(pid):
    try:
        return pid > 0 and Path(f"/proc/{pid}/comm").read_text().strip() == "claude"
    except OSError:
        return False


def load(path):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return None


def save(path, data):
    STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data))
    tmp.replace(path)


def changed_since(snap, now):
    """Files dirty now that are new or changed since the snapshot, without system files."""
    out = {}
    for key, repo in REPOS:
        before = snap.get(key, {})
        files = [p for p, fp in now.get(key, {}).items()
                 if before.get(p) != fp and not is_system(key, repo, p)]
        if files:
            out[key] = sorted(files)
    return out


def hook():
    try:
        ev = json.load(sys.stdin)
    except ValueError:
        return
    sid, name = str(ev.get("session_id", "")), ev.get("hook_event_name", "")
    if not SID_RE.match(sid):
        return
    path = STATE / f"{sid}.json"
    rec = load(path) or {}

    if name == "UserPromptSubmit":
        save(path, {"session": sid, "pid": claude_pid(), "busy": True, "since": time.time(),
                    "snapshot": snapshot(), "left": {}})
    elif name == "PreToolUse":
        # Claude went back to work without a new prompt (another Stop hook sent it back,
        # or a touch-card answer came in): mark it busy again, keep the old snapshot.
        if not rec.get("busy"):
            rec.update({"session": sid, "pid": claude_pid() or rec.get("pid", 0), "busy": True})
            rec.setdefault("since", time.time())
            rec.setdefault("snapshot", snapshot())
            save(path, rec)
    elif name in ("Stop", "StopFailure", "SessionEnd"):
        if not rec:
            return
        left = changed_since(rec.get("snapshot", {}), snapshot())
        if left and name == "Stop" and not ev.get("stop_hook_active"):
            return        # the uncommitted-changes Stop hook sends Claude back to commit: still busy
        rec.update({"busy": False, "left": left, "stopped": time.time()})
        if name == "SessionEnd" and not left:
            path.unlink(missing_ok=True)
        else:
            save(path, rec)


# ---------------------------------------------------------------- widget
def unseen_tasks():
    try:
        seen = float(SEEN.read_text().strip())
    except (OSError, ValueError):
        seen = 0.0
    n = 0
    for f in TASKS.glob("*/task.json"):
        d = load(f) or {}
        fin = d.get("finished")
        if not fin:
            continue
        try:
            t = time.mktime(time.strptime(str(fin)[:19], "%Y-%m-%dT%H:%M:%S"))
        except ValueError:
            continue
        if t > seen:
            n += 1
    return n


def status():
    now = snapshot()
    busy, left = [], {}
    claude = {}
    for f in STATE.glob("*.json") if STATE.is_dir() else []:
        rec = load(f)
        if not rec:
            continue
        if rec.get("busy") and alive(int(rec.get("pid") or 0)):
            busy.append({"session": rec.get("session", "")[:8], "since": int(rec.get("since", 0))})
            for k, files in changed_since(rec.get("snapshot", {}), now).items():
                claude.setdefault(k, set()).update(files)
        else:
            for k, files in (rec.get("left") or {}).items():
                still = [p for p in files if p in now.get(k, {})]
                if still:
                    left.setdefault(k, set()).update(still)
            if not rec.get("busy") and not any((rec.get("left") or {}).values()) \
                    and time.time() - rec.get("stopped", time.time()) > 86400:
                f.unlink(missing_ok=True)       # tidy: a stopped session with nothing left, a day old

    repos = {}
    for key, repo in REPOS:
        groups = {"claude": [], "system": [], "left": [], "mine": []}
        for p in sorted(now.get(key, {})):
            if p in claude.get(key, ()):
                groups["claude"].append(p)
            elif is_system(key, repo, p):
                groups["system"].append(p)
            elif p in left.get(key, ()):
                groups["left"].append(p)
            else:
                groups["mine"].append(p)
        repos[key] = groups
    print(json.dumps({"busy": busy, "repos": repos, "unseen": unseen_tasks()}))


def seen():
    SEEN.parent.mkdir(parents=True, exist_ok=True)
    SEEN.write_text(f"{time.time():.0f}\n")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "hook":
        try:
            hook()
        except Exception as e:      # a hook must never stop Claude
            print(f"change-ledger: {e}", file=sys.stderr)
    elif cmd == "status":
        status()
    elif cmd == "seen":
        seen()
    else:
        sys.exit("usage: change-ledger.py hook|status|seen")
