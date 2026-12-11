# Change History

**Kind:** own plugin (bar widget). Version 1.2.0.

A bar popup that shows the git history of the repos that record changes to this machine, and lets you undo a
change with `git revert`:

- `~/.config` (Hyprland, Omarchy shell, terminals)
- `/etc` (boot and hardware files only; root-owned, so actions ask for a password)
- `~/.agents` (notes for coding agents)
- `~/.claude` and Claude Code's memory folder

It also shows uncommitted changes, and a **Packages** tab (`packages.sh`) lists installed software: repo, AUR,
AppImage, Snap, Flatpak and loose binaries, with the pacman log.

Commit text is shown as plain text only and is cut to a safe size (`Model.js`).

## GitHub tab (keeps this repo up to date)

Added 2026-12-10. It sends new and changed plugins, mods and tools from the machine to this repo:

1. **Check for changes** runs `publish-repo.py check`. In a temporary git worktree (your checkout in
   `~/Work/omarchy-plugins-and-mods` is not touched) it copies every item listed in
   [`sync/sources.tsv`](../../sync/sources.tsv), and looks for new ones: own plugins, changed third-party
   plugins, `/etc/gpd-pocket4` files, Omarchy hooks, scripts in `~/.local/bin`, git repos in `~/Work` with no
   remote, and themes. The tab lists each item that changed; tap one to see its files.
2. **Privacy scan.** Words in `~/.local/share/kingof9x.git-history/private-words.tsv` (on the machine only:
   `<word><TAB><replacement>`, e.g. your email and full name) are replaced. Then every changed file is scanned
   for those words and for things like keys and tokens. If anything is found, the tab shows file and line
   (never the value) and Publish is not offered.
3. **Publish to GitHub** (tap twice) commits to a `sync/` branch and opens a pull request, or adds to the
   sync pull request that is already open. It never pushes to `main` and never force-pushes.
4. Merge the pull request on GitHub. A new item comes with a README that starts with **TODO**: fill it in
   (or ask Claude to), and add the item to the main README and to INTERACTIONS.md.

To stop an item being offered, add an `ignore` line for its path to `sync/sources.tsv`.

Needs: `git`, `gh` (signed in), `rsync`, `python3`, and the repo cloned at `~/Work/omarchy-plugins-and-mods`
(or set `KINGOF9X_PUBLISH_REPO`).

The repo list is in `BarWidget.qml`. Change it to match your own repos.

## Install

```bash
cp -r <this folder> ~/.config/omarchy/plugins/
omarchy restart shell        # a plugin reload is not always enough
```
Then put it on the bar from the bar's plugin settings (or `omarchy bar`).
