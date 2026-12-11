#!/bin/bash
# Install or update the pinch-to-zoom service. Run as root: pkexec bash ~/Work/gpd-pinch-zoom/install.sh ["commit message"]
# 2026-12-10, Claude Code session, for kingof9x: it now restarts a running service (so an update
# takes effect) and takes the commit message as the first argument.
set -euo pipefail
MSG="${1:-Add gpd-pinch-zoom: pinch the touchscreen to zoom terminal text

Watches the touchscreen without grabbing it; on a two-finger pinch, if the
focused window is a terminal (foot, Alacritty, Ghostty, kitty), presses its
zoom shortcut through a virtual keyboard.}"
SRC="$(cd "$(dirname "$0")" && pwd)"
# 2026-12-10, Claude Code session: root has no git identity under pkexec. Use the owner's
# identity from the git config of the user who owns this folder.
OWNER_HOME="$(getent passwd "$(stat -c %U "$SRC")" | cut -d: -f6)"
export GIT_AUTHOR_NAME="$(git config --file "$OWNER_HOME/.config/git/config" user.name)"
export GIT_AUTHOR_EMAIL="$(git config --file "$OWNER_HOME/.config/git/config" user.email)"
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME" GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
cd /etc
# Commit before: snapshot whatever is pending in the tracked boot/hardware files.
if [ -n "$(git status --porcelain)" ]; then
  git add -A && git commit -q -m "Snapshot before installing gpd-pinch-zoom"
fi
install -m 755 "$SRC/pinch-zoom.py" /etc/gpd-pocket4/pinch-zoom.py
install -m 644 "$SRC/gpd-pinch-zoom.service" /etc/systemd/system/gpd-pinch-zoom.service
grep -qx '!/systemd/system/gpd-pinch-zoom.service' .gitignore ||
  printf '# Touchscreen pinch to zoom terminal text.\n!/systemd/system/gpd-pinch-zoom.service\n' >> .gitignore
systemctl daemon-reload
systemctl enable gpd-pinch-zoom.service
systemctl restart gpd-pinch-zoom.service
git add -A
git commit -q -m "$MSG

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" || echo "nothing changed in /etc"
git log --oneline -2
sleep 2
systemctl is-active gpd-pinch-zoom.service
journalctl -u gpd-pinch-zoom.service -n 5 --no-pager
