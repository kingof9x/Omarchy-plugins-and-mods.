#!/usr/bin/env python3
"""Copy the plugins, mods and tools on this machine to the GitHub repo, as a pull request.

2026-12-10: A Claude Code session wrote this file. kingof9x asked for it.
Why: kingof9x wants one button in Change History that sends new and changed plugins,
mods and tools to github.com/kingof9x/Omarchy-plugins-and-mods. (a public repo).

    publish-repo.py check      show what would change; changes nothing on GitHub
    publish-repo.py publish    commit it on a sync/ branch, push, and open (or update) a pull request

How it works:
- It never touches the checkout in ~/Work. It makes a temporary git worktree, from the open
  sync/ pull request if there is one (with main merged in), else from main.
- sync/sources.tsv in the repo says where each item comes from. Each source is copied again.
- It looks for new items (own plugins, changed third-party plugins, /etc/gpd-pocket4 files,
  hooks, scripts in ~/.local/bin, git repos in ~/Work with no remote, themes). A new item is
  added to sources.tsv and gets a short README that says what to fill in.
- Private words (your email, your full name) are replaced as listed in
  ~/.local/share/kingof9x.git-history/private-words.tsv (never in the repo). Then every changed file is
  scanned. If a private word or something like a key or token is left, nothing is pushed.
- It never pushes to main and never force-pushes. You merge the pull request on GitHub.

Output: one record per line, fields split by TAB, for the bar widget (BarWidget.qml).
Exit 0 = done, 1 = error (ERR line), 2 = blocked by the scan (BLOCK lines).
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HOME = Path.home()
REPO_DIR = Path(os.environ.get("KINGOF9X_PUBLISH_REPO", HOME / "Work/omarchy-plugins-and-mods"))
GH_REPO = "kingof9x/Omarchy-plugins-and-mods."
PRIVATE_WORDS = HOME / ".local/share/kingof9x.git-history/private-words.tsv"
MANIFEST = "sync/sources.tsv"
MAX_FILE = 20 * 1024 * 1024          # GitHub refuses files over 100 MB; keep the repo small.
EXCLUDES = [".git", "__pycache__", "embers.*", "build", "target", "node_modules", "*.orig-*"]

# Things that look like keys or tokens. Only the place is shown, never the value.
SECRET_PATTERNS = [
    ("an Anthropic key", re.compile(r"sk-ant-[A-Za-z0-9_-]{10,}")),
    ("an OpenAI-style key", re.compile(r"\bsk-[A-Za-z0-9]{32,}")),
    ("a GitHub token", re.compile(r"\b(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}")),
    ("an AWS key", re.compile(r"\bAKIA[0-9A-Z]{16}\b")),
    ("a Slack token", re.compile(r"\bxox[abposr]-[A-Za-z0-9-]{10,}")),
    ("a Google API key", re.compile(r"\bAIza[0-9A-Za-z_-]{35}\b")),
    ("a private key", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
    ("a password value", re.compile(r"""(?i)\b(password|passwd|secret|api_?key|token)\s*[:=]\s*["'][^"'\s$]{8,}["']""")),
]


def out(*fields):
    print("\t".join(str(f).replace("\t", " ").replace("\n", " ") for f in fields), flush=True)


def fail(msg):
    out("ERR", msg)
    sys.exit(1)


def run(cmd, cwd=None, check=True, **kw):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, **kw)
    if check and r.returncode != 0:
        last = (r.stderr or r.stdout or "").strip().splitlines()
        raise RuntimeError(f"{' '.join(map(str, cmd[:3]))}: {last[-1] if last else 'failed'}")
    return r


def expand(p):
    return Path(os.path.expanduser(p))


def tilde(p):
    p = str(p)
    return "~" + p[len(str(HOME)):] if p.startswith(str(HOME) + "/") else p


# ---------------------------------------------------------------- manifest
def read_manifest(path):
    entries = []
    for line in path.read_text().splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        f = line.split("\t")
        if len(f) < 3:
            continue
        entries.append({"kind": f[0], "dest": f[1], "src": f[2], "extra": f[3] if len(f) > 3 else ""})
    return entries


def covered(path, entries):
    """True if path is a manifest source or ignore path, lies inside one, or holds one."""
    p = str(path).rstrip("/")
    for e in entries:
        s = str(expand(e["src"])).rstrip("/")
        if p == s or p.startswith(s + "/") or s.startswith(p + "/"):
            return True
    return False


# ---------------------------------------------------------------- copying
def copy_entry(e, tree, entries, warn):
    src, dest = expand(e["src"]), tree / e["dest"]
    kind = e["kind"]
    if kind == "ignore":
        return
    if not src.exists():
        warn(f"source missing, left as it is in the repo: {tilde(src)}")
        return
    try:
        if kind == "dir":
            dest.mkdir(parents=True, exist_ok=True)
            cmd = ["rsync", "-a", "--delete", "--filter", "P /README.md"]
            # Keep files in the repo that other entries put inside this folder.
            for o in entries:
                if o is not e and o["dest"].startswith(e["dest"] + "/"):
                    first = o["dest"][len(e["dest"]) + 1:].split("/")[0]
                    cmd += ["--filter", f"P /{first}"]
            for x in EXCLUDES:
                cmd += ["--exclude", x]
            run(cmd + [f"{src}/", f"{dest}/"])
        elif kind == "file":
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dest)
            shutil.copymode(src, dest)
        elif kind == "gitfiles":
            files = run(["git", "-C", str(src), "ls-files", "-co", "--exclude-standard", "-z"]).stdout
            keep = dest / "README.md" if not (src / "README.md").exists() and (dest / "README.md").exists() else None
            saved = keep.read_bytes() if keep else None
            if dest.exists():
                shutil.rmtree(dest)
            dest.mkdir(parents=True)
            subprocess.run(["rsync", "-a", "--from0", "--files-from=-", f"{src}/", f"{dest}/"],
                           input=files, text=True, check=True, capture_output=True)
            if saved is not None:
                keep.write_bytes(saved)
        elif kind == "gitdiff":
            patch = run(["git", "-C", str(src), "diff"]).stdout
            for f in run(["git", "-C", str(src), "ls-files", "-o", "--exclude-standard", "-z"]).stdout.split("\0"):
                if f:
                    patch += run(["git", "-C", str(src), "diff", "--no-index", "--", "/dev/null", f], check=False).stdout
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_text(patch)
        elif kind == "commits":
            dest.mkdir(parents=True, exist_ok=True)
            for old in dest.glob("*.patch"):
                old.unlink()
            run(["git", "-C", str(src), "format-patch", "-q", "--no-signature", "-o", str(dest), e["extra"]])
    except (OSError, RuntimeError, subprocess.CalledProcessError) as err:
        warn(f"could not copy {tilde(src)}: {str(err)[:200]}")


# ---------------------------------------------------------------- new items
def is_script(p):
    try:
        return p.is_file() and not p.is_symlink() and p.open("rb").read(2) == b"#!"
    except OSError:
        return False


def find_new(entries):
    found = []

    def add(kind, dest, src, extra=""):
        if not covered(src, entries) and not any(f["src"] == tilde(src) for f in found):
            found.append({"kind": kind, "dest": dest, "src": tilde(src), "extra": extra})

    plugins = HOME / ".config/omarchy/plugins"
    for p in sorted(plugins.iterdir()) if plugins.is_dir() else []:
        if not p.is_dir() or p.name.startswith("."):
            continue
        if (p / ".git").exists():
            dirty = run(["git", "-C", str(p), "status", "--porcelain"], check=False).stdout.strip()
            if dirty:
                add("gitdiff", f"plugins/{p.name}/local.patch", p)
        elif (p / "manifest.json").exists():
            add("dir", f"plugins/{p.name}", p)
    # 2026-12-10, Claude Code session, asked by kingof9x: put new GPD Pocket 4 files in
    # hardware/gpd-pocket-4/, not tools/. Why: the repo keeps fixes for one laptop model in hardware/.
    for f in sorted(Path("/etc/gpd-pocket4").glob("*")):
        if f.is_file():
            add("file", f"hardware/gpd-pocket-4/gpd-{f.stem}/{f.name}", f)
    for f in sorted((HOME / ".config/omarchy/hooks").glob("*.d/*")):
        if f.is_file() and not f.name.endswith(".sample"):
            add("file", f"tools/{f.name}/{f.name}", f)
    for f in sorted((HOME / ".local/bin").glob("*")):
        if is_script(f):
            add("file", f"tools/{f.name}/{f.name}", f)
    for d in sorted((HOME / "Work").glob("*")):
        if not d.is_dir() or d.name.startswith("."):
            continue
        if (d / ".git").exists():
            if not run(["git", "-C", str(d), "remote"], check=False).stdout.strip():
                add("gitfiles", f"tools/{d.name}", d)
        else:
            add("dir", f"tools/{d.name}", d)
    for t in sorted((HOME / ".config/omarchy/themes").glob("*")):
        if t.is_dir() and not (t / ".git").exists():
            add("dir", f"themes/{t.name}", t)
    return found


def stub_readme(tree, e):
    folder = tree / e["dest"]
    if not folder.is_dir():
        folder = folder.parent
    readme = folder / "README.md"
    if readme.exists():
        return
    readme.write_text(
        f"# {folder.name}\n\n"
        "**TODO:** say what this is and what kind it is (own, clone of an Omarchy built-in, modified copy, "
        "or patch), how to install it, and what it works with. Then add it to the tables in the main "
        "README.md, and to INTERACTIONS.md if it works with other items.\n\n"
        f"Copied from `{e['src']}` by the Change History sync.\n")


# ---------------------------------------------------------------- privacy scan
def read_private_words():
    words = []
    if PRIVATE_WORDS.is_file():
        for line in PRIVATE_WORDS.read_text().splitlines():
            if line.strip() and not line.startswith("#") and "\t" in line:
                find, repl = line.split("\t", 1)
                if find.strip():
                    words.append((find, repl))
    return words


def scan(tree, paths, words, block):
    for rel in paths:
        f = tree / rel
        if not f.is_file() or f.is_symlink():
            continue
        if f.stat().st_size > MAX_FILE:
            block(rel, f"file is over {MAX_FILE // 1048576} MB")
            continue
        try:
            text = f.read_text()
        except (UnicodeDecodeError, OSError):
            continue          # binary (images, video): no text to scan
        new = text
        for find, repl in words:
            new = new.replace(find, repl)
        if new != text:
            f.write_text(new)
        for n, line in enumerate(new.splitlines(), 1):
            low = line.lower()
            for find, _ in words:
                if find.lower() in low:
                    block(f"{rel}:{n}", "a private word (other spelling) is still there")
            for what, rx in SECRET_PATTERNS:
                if rx.search(line):
                    block(f"{rel}:{n}", f"looks like {what}")


# ---------------------------------------------------------------- main
def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "check"
    if mode not in ("check", "publish"):
        fail("usage: publish-repo.py check|publish")
    if not (REPO_DIR / ".git").exists():
        fail(f"no checkout at {tilde(REPO_DIR)}: clone {GH_REPO} there first")
    git = ["git", "-C", str(REPO_DIR)]
    try:
        run(git + ["fetch", "--quiet", "--prune", "origin"])
    except RuntimeError as err:
        fail(f"could not reach GitHub: {err}")

    pr_url, branch, base = "", "", "origin/main"
    r = run(["gh", "pr", "list", "-R", GH_REPO, "--state", "open", "--json", "url,headRefName",
             "--jq", '.[] | select(.headRefName | startswith("sync/")) | "\\(.url)\\t\\(.headRefName)"'], check=False)
    if r.returncode != 0:
        fail("gh could not list pull requests (run: gh auth status)")
    if r.stdout.strip():
        pr_url, branch = r.stdout.strip().splitlines()[0].split("\t")
        base = f"origin/{branch}"
    else:
        branch = "sync/" + time.strftime("%Y-%m-%d-%H%M")
    # For tests only: start from another branch. publish refuses it, so a test can't push.
    if os.environ.get("KINGOF9X_PUBLISH_BASE"):
        if mode == "publish":
            fail("KINGOF9X_PUBLISH_BASE is for check only")
        base, pr_url = "origin/" + os.environ["KINGOF9X_PUBLISH_BASE"], ""
    out("BASE", pr_url or "main", branch)
    last = run(git + ["log", "-1", "--format=%ct", "origin/main"], check=False).stdout.strip()
    if last:
        out("LAST", last)

    tmp = Path(tempfile.mkdtemp(prefix="repo-sync-", dir=os.environ.get("XDG_RUNTIME_DIR")))
    tree = tmp / "tree"
    try:
        run(git + ["worktree", "add", "--quiet", "--detach", str(tree), base])
        if pr_url:
            m = run(["git", "-C", str(tree), "merge", "--quiet", "--no-edit", "origin/main"], check=False)
            if m.returncode != 0:
                run(["git", "-C", str(tree), "merge", "--abort"], check=False)
                fail(f"the open sync pull request conflicts with main: fix it on GitHub first ({pr_url})")
        manifest = tree / MANIFEST
        if not manifest.is_file():
            fail(f"{MANIFEST} is not on main yet: merge the first pull request on GitHub")

        warns = []
        entries = read_manifest(manifest)
        for e in entries:
            copy_entry(e, tree, entries, warns.append)
        new = find_new(entries)
        if new:
            with manifest.open("a") as m:
                m.write(f"\n# Found by the Change History sync on {time.strftime('%Y-%m-%d')}\n")
                for e in new:
                    m.write("\t".join([e["kind"], e["dest"], e["src"]] + ([e["extra"]] if e["extra"] else [])) + "\n")
            for e in new:
                copy_entry(e, tree, entries + new, warns.append)
                stub_readme(tree, e)
        for w in warns:
            out("WARN", w)

        def staged():
            run(["git", "-C", str(tree), "add", "-A"])
            st = run(["git", "-C", str(tree), "diff", "--cached", "--name-status", "--no-renames", "-z"]).stdout.split("\0")
            return [(st[i], st[i + 1]) for i in range(0, len(st) - 1, 2) if st[i]]

        blocks = []
        scan(tree, [p for s, p in staged() if s != "D"], read_private_words(),
             lambda where, why: blocks.append((where, why)))
        changes = staged()          # again: a file that only differed by a private word is no change

        # One line per item: the manifest entry whose folder holds the file.
        all_entries = entries + new
        new_dests = {e["dest"] for e in new}
        items = {}
        for s, p in changes:
            owner = max((e["dest"] for e in all_entries if e["kind"] != "ignore"
                         and (p == e["dest"] or p.startswith(e["dest"] + "/"))), key=len, default=None)
            if owner is None:
                owner = p if p == MANIFEST else p.rsplit("/", 1)[0] if "/" in p else p
                if "/" in p and p.split("/")[0] in ("plugins", "tools", "themes", "claude-code", "config"):
                    owner = "/".join(p.split("/")[:2])
            items.setdefault(owner, []).append((s, p))
        for owner, files in sorted(items.items()):
            out("ITEM", "new" if owner in new_dests else "changed", owner, len(files))
            for s, p in files[:40]:
                out("FILE", s, p)
        for where, why in blocks:
            out("BLOCK", where, why)
        out("SUMMARY", len(items), len(changes), len(new))

        if blocks:
            sys.exit(2)
        if mode == "check" or not changes:
            if not changes:
                out("NOTHING", "The repo already matches this machine.")
            return

        names = [o for o in sorted(items) if o != MANIFEST]
        subject = f"Sync from the GPD Pocket 4: {len(names)} item(s)" + (f", {len(new)} new" if new else "")
        body = "Changed:\n" + "\n".join(f"- {o}" + (" (new)" if o in new_dests else "") for o in names)
        body += "\n\nMade by the GitHub tab of the Change History bar widget."
        run(["git", "-C", str(tree), "commit", "--quiet", "-m", subject, "-m", body])
        run(["git", "-C", str(tree), "push", "--quiet", "origin", f"HEAD:refs/heads/{branch}"])
        if not pr_url:
            pr_body = (
                "## What changed\n" + "\n".join(f"- `{o}`" + (" **(new)**" if o in new_dests else "") for o in names)
                + "\n\n## How to check\n1. Look at **Files changed** and make sure nothing private is in it.\n"
                + "2. Merge when it looks right.\n"
                + ("\n## New items need a README\nEach new folder has a README that starts with **TODO**. "
                   "Fill it in (or ask Claude to), and add the item to `README.md` and `INTERACTIONS.md`.\n" if new else "")
                + "\nMade by the GitHub tab of the Change History bar widget. The privacy scan passed.\n")
            r = run(["gh", "pr", "create", "-R", GH_REPO, "--base", "main", "--head", branch,
                     "--title", subject, "--body", pr_body])
            pr_url = r.stdout.strip().splitlines()[-1]
        out("PR", pr_url)
    except RuntimeError as err:
        fail(str(err)[:300])
    finally:
        subprocess.run(["git", "-C", str(REPO_DIR), "worktree", "remove", "--force", str(tree)], capture_output=True)
        shutil.rmtree(tmp, ignore_errors=True)
        subprocess.run(["git", "-C", str(REPO_DIR), "worktree", "prune"], capture_output=True)


if __name__ == "__main__":
    main()
