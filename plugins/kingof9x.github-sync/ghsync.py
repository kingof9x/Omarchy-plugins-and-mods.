#!/usr/bin/env python3
"""ghsync: keep ~/Work/github in step with your GitHub repos, without losing local work.

2026-12-11, Claude Code session, asked by kingof9x: the GitHub Sync bar plugin runs this script.
It downloads new code only when that cannot lose work on this computer. A repo with work that
GitHub does not have (uncommitted edits, unpushed commits) is skipped, and you choose what to do:
push it, save it to a backup branch on GitHub, or update and keep your work on top.

Commands (each prints one JSON object on stdout):
  status            read every repo (no network)
  check [--quiet]   fetch every repo and list GitHub's repos, then status; sends one low-urgency
                    notification when there is new code that was not notified before (--quiet: none)
  sync [NAME...]    download into the safe repos only (clean, nothing unpushed): fast-forward, or
                    clone a repo that is on GitHub but not here. All repos if no name is given.
  push NAME         commit uncommitted work (if any) and push the current branch. Refused if GitHub
                    also has new commits (then use backup or rebase).
  backup NAME       commit all local work to a new branch local/<host>-<date>, push that branch,
                    then move the current branch to GitHub's version. Nothing is deleted: your
                    work is on the backup branch, here and on GitHub.
  rebase NAME       download GitHub's commits and put your unpushed commits and edits back on top
                    (git pull --rebase --autostash). On a conflict it puts everything back as it was.
  interval VALUE    15m, 30m, 1h or 1d: how often the bar checks by itself
Never runs a force push, a hard reset or a clean. Never commits a file that looks like a secret.
"""
import concurrent.futures
import datetime
import fcntl
import json
import os
import re
import socket
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
ROOT = os.environ.get("GHSYNC_ROOT", os.path.join(HOME, "Work", "github"))
STATE_DIR = os.path.join(os.environ.get("XDG_STATE_HOME", os.path.join(HOME, ".local", "state")), "kingof9x.github-sync")
SETTINGS = os.path.join(STATE_DIR, "settings.json")
LOCK = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "kingof9x.github-sync.lock")
INTERVALS = {"15m": 900, "30m": 1800, "1h": 3600, "1d": 86400}
NAME_RE = re.compile(r"^[A-Za-z0-9._-]{1,100}$")
ENV = dict(os.environ, GIT_TERMINAL_PROMPT="0", GIT_ASKPASS="/bin/false", LC_ALL="C")
# Files never committed by push/backup: names and contents that look like secrets.
SECRET_NAMES = re.compile(r"(^|/)(\.env(\..*)?|.*\.pem|.*\.key|id_(rsa|dsa|ecdsa|ed25519)(\.pub)?|"
                          r"credentials(\.json)?|.*secret.*|.*\.p12|.*\.pfx|\.netrc|\.npmrc|\.pypirc)$", re.I)
SECRET_TEXT = re.compile(rb"(gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|sk-[A-Za-z0-9_-]{20,}|"
                         rb"AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----)")


def out(obj):
    print(json.dumps(obj))
    sys.exit(0)


def git(path, *args, timeout=120, check=False):
    r = subprocess.run(["git", "-C", path, *args], capture_output=True, text=True, env=ENV,
                       stdin=subprocess.DEVNULL, timeout=timeout)
    if check and r.returncode != 0:
        lines = (r.stderr or r.stdout or "").strip().splitlines()
        raise RuntimeError(lines[-1] if lines else "git " + args[0] + " failed")
    return r


def load_settings():
    try:
        with open(SETTINGS) as f:
            s = json.load(f)
        return s if isinstance(s, dict) else {}
    except (OSError, ValueError):
        return {}


def save_settings(s):
    os.makedirs(STATE_DIR, exist_ok=True)
    tmp = SETTINGS + ".tmp"
    with open(tmp, "w") as f:
        json.dump(s, f, indent=1)
    os.replace(tmp, SETTINGS)


def short(text, n=300):
    text = (text or "").strip()
    return text if len(text) <= n else text[: n - 1] + "…"


def repo_info(name):
    """The state of one local repo, without network."""
    path = os.path.join(ROOT, name)
    info = {"name": name, "path": path, "branch": "", "upstream": "", "ahead": 0, "behind": 0,
            "edits": 0, "newFiles": 0, "state": "uptodate", "remoteHead": "", "note": ""}
    try:
        if not git(path, "rev-parse", "--verify", "-q", "HEAD").stdout.strip():
            info["state"] = "empty"
            info["note"] = "no commits yet"
            return info
        st = git(path, "status", "--porcelain=v2", "--branch", "--untracked-files=normal").stdout
        for line in st.splitlines():
            if line.startswith("# branch.head "):
                info["branch"] = line.split(" ", 2)[2]
            elif line.startswith("# branch.upstream "):
                info["upstream"] = line.split(" ", 2)[2]
            elif line.startswith("# branch.ab "):
                a, b = line.split(" ")[2:4]
                info["ahead"], info["behind"] = int(a), -int(b)
            elif line.startswith("? "):
                info["newFiles"] += 1
            elif line and line[0] in "12u":
                info["edits"] += 1
        if git(path, "rev-parse", "-q", "--verify", "REBASE_HEAD").returncode == 0 or \
           os.path.isdir(os.path.join(path, ".git", "rebase-merge")) or os.path.isdir(os.path.join(path, ".git", "rebase-apply")):
            info["state"], info["note"] = "busy", "a rebase is not finished"
            return info
        if os.path.exists(os.path.join(path, ".git", "MERGE_HEAD")):
            info["state"], info["note"] = "busy", "a merge is not finished"
            return info
        if info["branch"] == "(detached)" or not info["upstream"]:
            info["state"] = "nobranch"
            info["note"] = "detached HEAD" if info["branch"] == "(detached)" else "branch has no GitHub branch to follow"
            return info
        info["remoteHead"] = git(path, "rev-parse", "-q", "--verify", "@{u}").stdout.strip()
        local = info["ahead"] > 0 or info["edits"] > 0 or info["newFiles"] > 0
        if info["behind"] > 0 and local:
            info["state"] = "both"       # new code on GitHub and work here: you choose
        elif info["behind"] > 0:
            info["state"] = "behind"     # safe to download
        elif local:
            info["state"] = "local"      # work here that GitHub doesn't have
    except Exception as e:  # noqa: BLE001 - report, never crash the bar
        info["state"], info["note"] = "error", short(str(e))
    return info


def local_names():
    try:
        return sorted(n for n in os.listdir(ROOT)
                      if NAME_RE.match(n) and os.path.isdir(os.path.join(ROOT, n, ".git")))
    except OSError:
        return []


def remote_repos():
    """kingof9x's repos on GitHub: {name: {private, archived}}; None if GitHub can't be reached."""
    try:
        r = subprocess.run(["gh", "repo", "list", "--limit", "1000", "--json", "name,isPrivate,isArchived"],
                           capture_output=True, text=True, timeout=60, stdin=subprocess.DEVNULL)
        if r.returncode != 0:
            return None
        data = json.loads(r.stdout or "[]")
        return {d["name"]: {"private": bool(d.get("isPrivate")), "archived": bool(d.get("isArchived"))}
                for d in data if isinstance(d, dict) and NAME_RE.match(str(d.get("name", "")))}
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None


def collect(remote=None):
    s = load_settings()
    if remote is not None:
        s["remote"] = remote
        save_settings(s)
    remote = s.get("remote") or {}
    names = local_names()
    repos = [repo_info(n) for n in names]
    for r in repos:
        meta = remote.get(r["name"], {})
        r["private"] = meta.get("private", True)
    for n in sorted(set(remote) - set(names)):
        repos.append({"name": n, "path": os.path.join(ROOT, n), "state": "missing", "private": remote[n]["private"],
                      "ahead": 0, "behind": 0, "edits": 0, "newFiles": 0, "branch": "", "upstream": "",
                      "remoteHead": "missing", "note": "on GitHub, not on this computer yet"})
    return {"root": ROOT, "checked": s.get("lastCheck", 0), "interval": s.get("interval", "30m"),
            "errors": s.get("lastErrors", []), "repos": repos}


def fetch_one(name):
    r = git(os.path.join(ROOT, name), "fetch", "--prune", "--quiet", "origin", timeout=600)
    return name, (short(r.stderr) if r.returncode != 0 else "")


def notify(new):
    if not new:
        return
    names = sorted(new)
    shown = ", ".join(names[:3]) + (f" and {len(names) - 3} more" if len(names) > 3 else "")
    body = f"New code to download: {shown}. Open GitHub Sync on the bar."
    subprocess.run(["notify-send", "-u", "low", "-a", "GitHub Sync", "-i", "github", "GitHub", body],
                   stdin=subprocess.DEVNULL, capture_output=True, timeout=10)


def cmd_check(quiet):
    names = local_names()
    errors = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        for name, err in pool.map(fetch_one, names):
            if err:
                errors.append({"name": name, "error": err})
    remote = remote_repos()
    if remote is None:
        errors.append({"name": "", "error": "could not list your repos on GitHub (offline or signed out?)"})
    s = load_settings()
    s["lastCheck"] = int(time.time())
    s["lastErrors"] = errors
    save_settings(s)
    data = collect(remote)
    # Notify once per new GitHub commit (or new repo): the key is name + GitHub's head.
    want = {f'{r["name"]}:{r["remoteHead"]}' for r in data["repos"] if r["state"] in ("behind", "both", "missing")}
    s = load_settings()
    seen = set(s.get("notified", []))
    new = {k.split(":")[0] for k in want - seen}
    s["notified"] = sorted(want)   # forget what is no longer waiting
    save_settings(s)
    if not quiet and len(errors) < len(names) + 1:
        notify(new)
    data["newlyNotified"] = sorted(new)
    return data


def cmd_sync(names):
    data = collect()
    pick = set(names) if names else None
    results = []
    for r in data["repos"]:
        if pick is not None and r["name"] not in pick:
            continue
        n = r["name"]
        if r["state"] == "behind":
            p = git(r["path"], "merge", "--ff-only", "@{u}")
            results.append({"name": n, "ok": p.returncode == 0,
                            "msg": f'downloaded {r["behind"]} commit(s)' if p.returncode == 0 else short(p.stderr)})
        elif r["state"] == "missing":
            os.makedirs(ROOT, exist_ok=True)
            p = subprocess.run(["gh", "repo", "clone", n, r["path"], "--", "--quiet"], capture_output=True,
                               text=True, timeout=3600, stdin=subprocess.DEVNULL)
            results.append({"name": n, "ok": p.returncode == 0, "msg": "downloaded" if p.returncode == 0 else short(p.stderr)})
        elif r["state"] in ("both", "local"):
            if pick is not None:
                results.append({"name": n, "ok": False, "msg": "skipped: it has work GitHub doesn't have; choose what to do"})
    data = collect()
    data["results"] = results
    return data


def secret_files(path):
    """Changed or new files that look like secrets (by name, or by content up to 1 MB)."""
    found = []
    st = git(path, "status", "--porcelain", "--untracked-files=all", "-z").stdout
    for entry in st.split("\0"):
        if len(entry) < 4:
            continue
        rel = entry[3:]
        full = os.path.join(path, rel)
        if SECRET_NAMES.search(rel):
            found.append(rel)
            continue
        try:
            if os.path.isfile(full) and os.path.getsize(full) <= 1_000_000:
                with open(full, "rb") as f:
                    if SECRET_TEXT.search(f.read()):
                        found.append(rel)
        except OSError:
            pass
    return found


def commit_all(path, message):
    if not git(path, "status", "--porcelain").stdout.strip():
        return False
    bad = secret_files(path)
    if bad:
        raise RuntimeError("not saved: these look like secrets, handle them by hand first: " + ", ".join(bad[:5]))
    git(path, "add", "-A", check=True)
    git(path, "commit", "-q", "-m", message, check=True)
    return True


def host_stamp():
    host = re.sub(r"[^A-Za-z0-9-]", "-", socket.gethostname())[:30] or "this-computer"
    return host, datetime.datetime.now().strftime("%Y%m%d-%H%M")


def one(name):
    if not NAME_RE.match(name or ""):
        raise RuntimeError("bad repo name")
    r = repo_info(name)
    if not os.path.isdir(os.path.join(r["path"], ".git")):
        raise RuntimeError("not on this computer")
    return r


def cmd_push(name):
    r = one(name)
    if r["state"] not in ("local",):
        raise RuntimeError("GitHub has new commits too: use 'Back up and update' or 'Update, keep mine on top'"
                           if r["state"] == "both" else f'nothing to push ({r["state"]})')
    host, stamp = host_stamp()
    committed = commit_all(r["path"], f"Work from {host}, {stamp}")
    p = git(r["path"], "push", "--quiet", "origin", "HEAD", timeout=600)
    if p.returncode != 0:
        raise RuntimeError(("committed here, but the push failed: " if committed else "push failed: ") + short(p.stderr))
    return f'pushed {r["branch"]}' + (" (your edits were committed first)" if committed else "")


def cmd_backup(name):
    r = one(name)
    if r["state"] not in ("local", "both"):
        raise RuntimeError(f'nothing to back up ({r["state"]})')
    path, branch = r["path"], r["branch"]
    host, stamp = host_stamp()
    backup = f"local/{host}-{stamp}"
    bad = secret_files(path)
    if bad:
        raise RuntimeError("not saved: these look like secrets, handle them by hand first: " + ", ".join(bad[:5]))
    git(path, "switch", "-q", "-c", backup, check=True)
    try:
        commit_all(path, f"Backup of work on {branch} from {host}, {stamp}")
        p = git(path, "push", "--quiet", "-u", "origin", backup, timeout=600)
        if p.returncode != 0:
            raise RuntimeError("the backup branch was made here but not pushed: " + short(p.stderr))
        mine = git(path, "rev-parse", "HEAD").stdout.strip()
        theirs = git(path, "rev-parse", f"origin/{backup}").stdout.strip()
        if not mine or mine != theirs:
            raise RuntimeError("the backup on GitHub does not match; nothing else was changed")
    except Exception:
        git(path, "switch", "-q", branch)   # back where you were; the backup branch stays
        raise
    git(path, "switch", "-q", branch, check=True)
    # The work is safe on the backup branch (here and on GitHub): move this branch to GitHub's version.
    git(path, "reset", "--keep", "-q", "@{u}", check=True)
    return f"your work is on branch {backup} (here and on GitHub); {branch} now matches GitHub"


def cmd_rebase(name):
    r = one(name)
    if r["state"] not in ("both", "behind"):
        raise RuntimeError(f'nothing to download ({r["state"]})')
    p = git(r["path"], "-c", "rebase.autoStash=true", "pull", "--rebase", "--quiet", timeout=600)
    text = (p.stdout or "") + (p.stderr or "")
    if p.returncode != 0:
        git(r["path"], "rebase", "--abort")
        raise RuntimeError("your work and GitHub's change the same lines; put back as it was. Open a terminal to merge by hand")
    if "autostash" in text.lower() and "conflict" in text.lower():
        return "downloaded, but your edits clashed: they are safe in `git stash list`; open a terminal"
    after = repo_info(name)
    return "downloaded; your work is on top" + (f' ({after["ahead"]} commit(s) still to push)' if after["ahead"] else "")


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "status"
    lock = open(LOCK, "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | (fcntl.LOCK_NB if cmd in ("check",) else 0))
    except BlockingIOError:
        out({"busy": True})
    try:
        if cmd == "status":
            out(collect())
        if cmd == "check":
            out(cmd_check("--quiet" in args))
        if cmd == "sync":
            names = [a for a in args[1:] if NAME_RE.match(a)]
            out(cmd_sync(names))
        if cmd in ("push", "backup", "rebase") and len(args) == 2:
            fn = {"push": cmd_push, "backup": cmd_backup, "rebase": cmd_rebase}[cmd]
            try:
                msg = fn(args[1])
                ok = True
            except (RuntimeError, subprocess.TimeoutExpired) as e:
                msg, ok = short(str(e)), False
            data = collect()
            data["results"] = [{"name": args[1], "ok": ok, "msg": msg}]
            out(data)
        if cmd == "interval" and len(args) == 2 and args[1] in INTERVALS:
            s = load_settings()
            s["interval"] = args[1]
            save_settings(s)
            out(collect())
        out({"error": "usage: ghsync.py status|check|sync|push|backup|rebase|interval"})
    finally:
        fcntl.flock(lock, fcntl.LOCK_UN)


if __name__ == "__main__":
    main()
