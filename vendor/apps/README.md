# Third-party apps: copies kept here

Pinned, unchanged copies of third-party tools the setup needs, so a restore or a future ISO does not depend on an
upstream repo that can disappear. [SOURCES.tsv](SOURCES.tsv) has the URL, commit and license of each.

| Folder | What it is | Who uses it |
|---|---|---|
| [ghostty-cursor-fx](ghostty-cursor-fx/) | cursor-fx: animated Ghostty cursors, by Avarce (MIT). Same commit Afterburn's `extras/install.sh` pins | Claude Critter's right-click "cursor FX" switch (hidden when `cursor-fx` is missing), Afterburn's power watcher, [config/ghostty](../../config/ghostty/) |

`./restore` installs cursor-fx when it is missing: it copies the folder to `~/.local/share/afterburn/ghostty-cursor-fx`
(where Afterburn would put it) and runs its `install.sh`, which writes `~/.local/bin/cursor-fx` and adds the effects
to `~/.config/ghostty/`. By hand: `cp -r vendor/apps/ghostty-cursor-fx /tmp/cfx && (cd /tmp/cfx && ./install.sh)`.
