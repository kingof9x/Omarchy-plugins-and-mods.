"""Google Drive status for the kingof9x.google-drive bar plugin.

2026-12-11, Claude Code session, asked by kingof9x: a copy of the Omarchy Dropbox
plugin for their Google Drive subscription, with google-drive-ocamlfuse.

Usage: status.py <mount path> [limit] [--status-only]

It prints one JSON object. It never prints tokens: to check the sign-in it only
tests that the refresh token in ~/.gdfuse/default/state is not empty.
- Mounted: /proc/mounts has a google-drive-ocamlfuse file system at the mount path.
- Storage: `stat -f` on the mount (google-drive-ocamlfuse reports the Drive quota
  there). A timeout keeps a slow network from blocking the bar.
- Recent files: the tool's own metadata cache (SQLite, read only), so the plugin
  does not walk the Drive folder over the network.
"""
import json
import os
import shutil
import sqlite3
import subprocess
import sys
from pathlib import Path

CONFIG = Path.home() / ".gdfuse" / "default"
PAUSED = Path.home() / ".local" / "state" / "kingof9x.google-drive" / "paused"


def signed_in():
    try:
        for line in (CONFIG / "state").read_text(errors="ignore").splitlines():
            key, _, value = line.partition("=")
            if key.strip() == "refresh_token":
                return value.strip() != ""
    except OSError:
        pass
    return False


def mounted(path):
    try:
        for line in Path("/proc/mounts").read_text().splitlines():
            parts = line.split()
            if len(parts) > 2 and parts[1].replace("\\040", " ") == path and "ocamlfuse" in (parts[0] + parts[2]):
                return True
    except OSError:
        pass
    return False


def storage(path):
    try:
        done = subprocess.run(["stat", "-f", "-c", "%S %b %f", path], capture_output=True, text=True, timeout=5)
        size, blocks, free = (int(v) for v in done.stdout.split())
        return (blocks - free) * size, blocks * size
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return 0, 0


def recent_files(mount, limit):
    db = CONFIG / "cache" / "cache.db"
    if not db.exists():
        return []
    try:
        con = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=1)
        cols = {row[1] for row in con.execute("pragma table_info(resource)")}
        if not {"path", "modified_time"} <= cols:
            return []
        where = ["path is not null", "path not like '/.Trash%'"]
        if "trashed" in cols:
            where.append("coalesce(trashed, 0) = 0")
        if "mime_type" in cols:
            where.append("coalesce(mime_type, '') <> 'application/vnd.google-apps.folder'")
        size_col = "size" if "size" in cols else "0"
        rows = con.execute(
            f"select path, modified_time, {size_col} from resource where {' and '.join(where)} "
            "order by modified_time desc limit ?", (limit,)).fetchall()
        con.close()
    except sqlite3.Error:
        return []
    files = []
    for rel, modified, size in rows:
        rel = str(rel).lstrip("/")
        folder = os.path.dirname(rel)
        try:
            ts = int(float(modified))
        except (TypeError, ValueError):
            ts = 0
        files.append({
            "name": os.path.basename(rel),
            "path": os.path.join(mount, rel),
            "folder": "/" if folder in ("", ".") else folder,
            "modifiedTs": ts,
            "sizeBytes": int(size or 0),
        })
    return files


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    mount = os.path.expanduser(args[0] if args else "~/GoogleDrive").rstrip("/")
    try:
        limit = max(1, min(100, int(args[1]))) if len(args) > 1 else 25
    except ValueError:
        limit = 25
    status_only = "--status-only" in sys.argv

    installed = shutil.which("google-drive-ocamlfuse") is not None
    authenticated = installed and signed_in()
    running = authenticated and mounted(mount)
    paused = PAUSED.exists()

    if not installed:
        status_text = "Not installed"
    elif not authenticated:
        status_text = "Not signed in"
    elif running:
        status_text = "Mounted at " + mount.replace(str(Path.home()), "~", 1)
    else:
        status_text = "Paused" if paused else "Not mounted"

    used, quota = storage(mount) if running and not status_only else (0, 0)
    print(json.dumps({
        "ok": True,
        "statusOnly": status_only,
        "installed": installed,
        "running": running,
        "paused": paused,
        "authenticated": authenticated,
        "statusText": status_text,
        "accountPath": mount,
        "plan": "",
        "usedBytes": used,
        "quotaBytes": quota,
        "usagePercent": (used / quota * 100) if quota > 0 else 0,
        "quotaKnown": quota > 0,
        "files": recent_files(mount, limit) if authenticated and not status_only else [],
    }))


if __name__ == "__main__":
    main()
