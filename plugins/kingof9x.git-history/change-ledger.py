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
  change-ledger.py pending  For the Stop hook: repos with files Claude must commit (same rules).
  change-ledger.py seen     The widget was opened: the badge starts from zero again.
  change-ledger.py dismiss|undismiss <repo key> <path>
                            Hide one uncommitted file from the notice, or show it again.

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
- 2026-12-19, asked by kingof9x: a file kingof9x dismissed in the widget is "dismissed" until
  it changes again (size or change time). It blocks nothing and adds to no count.
- 2026-12-19, asked by kingof9x: such a settings switch is no longer left uncommitted. The
  ledger commits it alone ("Claude Code setting: ..."), so it is logged and can be undone,
  unless a busy Claude session wrote it (then Claude commits it with its task).
- 2026-12-19, asked by kingof9x: edits inside a third-party plugin (a git submodule) are
  logged as a patch file by plugin-mods. A plugin whose patch is missing or old shows as
  omarchy/plugins/<id>; "Save" writes its patch and commits that.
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
DISMISSED = HOME / ".local/state/kingof9x.git-history/dismissed.json"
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
    if repo == HOME / ".config":
        out.update(unsaved_patches())
    return out


# 2026-12-19, Claude Code session, asked by kingof9x: git status above skips edits inside
# third-party plugins (git submodules), because ~/.config can store only their commit id.
# Their edits are logged as patch files in omarchy/plugin-patches/ (plugin-mods). A plugin
# whose patch does not match its files has an edit that nothing logged: show it as dirty.
PLUGIN_MODS = HOME / ".config/omarchy/plugin-patches/plugin-mods"


def unsaved_patches():
    """{omarchy/plugins/<id>: fingerprint} for each patch plugin with edits its patch does not hold."""
    try:
        r = subprocess.run([sys.executable, "-I", str(PLUGIN_MODS), "status", "--json"],
                           capture_output=True, text=True, timeout=20)
        mods = json.loads(r.stdout)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return {}
    out = {}
    for m in mods if isinstance(mods, list) else []:
        pid = str(m.get("id", ""))
        if m.get("kind") != "patch" or not m.get("modified") or m.get("current") \
                or not re.match(r"^[A-Za-z0-9._-]{1,100}$", pid):
            continue
        base = HOME / ".config/omarchy/plugins" / pid
        fp = []
        for f in m.get("files") or []:
            try:
                st = os.lstat(base / str(f))
                fp.append(f"{st.st_size}:{st.st_mtime_ns}")
            except OSError:
                fp.append("gone")
        out[f"omarchy/plugins/{pid}"] = "patch:" + ",".join(sorted(fp))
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


# 2026-12-19, Claude Code session, asked by kingof9x: a switch Claude Code writes in
# ~/.claude/settings.json (theme, push notifications) was left uncommitted as "system", so
# nothing logged it and the Stop hook blocked on it. Now it gets its own commit, so it shows
# in the history and can be undone. Not while a busy Claude session changed the file: then
# it is Claude's work, and Claude commits it with its task.
def claude_owned(key, path):
    """True if a busy Claude session changed this file since its prompt started."""
    for f in STATE.glob("*.json") if STATE.is_dir() else []:
        rec = load(f) or {}
        if rec.get("busy") and alive(int(rec.get("pid") or 0)):
            before = rec.get("snapshot", {}).get(key, {}).get(path)
            if before != dirty_files(dict(REPOS)[key]).get(path):
                return True
    return False


def log_switches():
    repo = dict(REPOS)["claude"]
    if not app_settings_only(repo) or claude_owned("claude", "settings.json"):
        return
    d = subprocess.run(["git", "-C", str(repo), "diff", "-U0", "--", "settings.json"],
                       capture_output=True, text=True).stdout
    old, new = {}, {}
    for m in re.finditer(r'^([-+])  "([A-Za-z0-9_]+)": (.*?),?$', d, re.M):
        (new if m.group(1) == "+" else old)[m.group(2)] = m.group(3)
    # Only the keys whose value changed (a line can change just by a new trailing comma).
    names = sorted(k for k in old.keys() | new.keys() if old.get(k) != new.get(k))
    if not names:
        return
    subject = "Claude Code setting: " + ", ".join(
        f"{k} = {new[k]}" if k in new else f"{k} removed" for k in names)[:150]
    body = ("Claude Code wrote this switch itself (for example from /config). "
            "Logged by Change History so it can be undone. Not part of any Claude task.")
    subprocess.run(["git", "-C", str(repo), "commit", "-q", "-m", subject, "-m", body,
                    "--", "settings.json"], capture_output=True)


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
    log_switches()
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

    gone = load(DISMISSED) or {}
    kept = {}
    repos = {}
    for key, repo in REPOS:
        groups = {"claude": [], "system": [], "left": [], "mine": [], "dismissed": []}
        for p in sorted(now.get(key, {})):
            fp = now[key][p]
            if gone.get(key, {}).get(p) == fp:
                kept.setdefault(key, {})[p] = fp
                groups["dismissed"].append(p)
            elif p in claude.get(key, ()):
                groups["claude"].append(p)
            elif is_system(key, repo, p):
                groups["system"].append(p)
            elif p in left.get(key, ()):
                groups["left"].append(p)
            else:
                groups["mine"].append(p)
        repos[key] = groups
    if kept != gone:                    # tidy: a dismissed file that changed or was saved shows again
        write_dismissed(kept)
    print(json.dumps({"busy": busy, "repos": repos, "unseen": unseen_tasks()}))


def pending():
    """For the Stop hook: one line per repo with uncommitted files Claude must deal with,
    `<dir>\t<count>`. Same rules as the widget: system files and dismissed files do not
    count, except a settings switch that a busy Claude session wrote (its own work)."""
    log_switches()
    gone = load(DISMISSED) or {}
    for key, repo in REPOS:
        n = 0
        for p, fp in dirty_files(repo).items():
            if gone.get(key, {}).get(p) == fp:
                continue
            if is_system(key, repo, p) and not (key == "claude" and claude_owned(key, p)):
                continue
            n += 1
        if n:
            print(f"{repo}\t{n}")


def seen():
    SEEN.parent.mkdir(parents=True, exist_ok=True)
    SEEN.write_text(f"{time.time():.0f}\n")


def write_dismissed(data):
    DISMISSED.parent.mkdir(parents=True, exist_ok=True)
    tmp = DISMISSED.with_suffix(".tmp")
    tmp.write_text(json.dumps(data))
    tmp.replace(DISMISSED)


def dismiss(key, path, on):
    """2026-12-19, asked by kingof9x: hide one file from the notice until it changes again."""
    repos = dict(REPOS)
    if key not in repos:
        sys.exit("unknown repo")
    data = load(DISMISSED) or {}
    if on:
        fp = dirty_files(repos[key]).get(path)
        if fp is None:
            sys.exit("that file has no uncommitted change")
        data.setdefault(key, {})[path] = fp
    else:
        data.get(key, {}).pop(path, None)
    write_dismissed(data)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "hook":
        try:
            hook()
        except Exception as e:      # a hook must never stop Claude
            print(f"change-ledger: {e}", file=sys.stderr)
    elif cmd == "status":
        status()
    elif cmd == "pending":
        pending()
    elif cmd == "seen":
        seen()
    elif cmd in ("dismiss", "undismiss") and len(sys.argv) == 4:
        dismiss(sys.argv[2], sys.argv[3], cmd == "dismiss")
    else:
        sys.exit("usage: change-ledger.py hook|status|pending|seen|dismiss|undismiss")
