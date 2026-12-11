# Change History

**Kind:** own plugin (bar widget). Version 1.1.0.

A bar popup that shows the git history of the repos that record changes to this machine, and lets you undo a
change with `git revert`:

- `~/.config` (Hyprland, Omarchy shell, terminals)
- `/etc` (boot and hardware files only; root-owned, so actions ask for a password)
- `~/.agents` (notes for coding agents)
- `~/.claude` and Claude Code's memory folder

It also shows uncommitted changes, and a **Packages** tab (`packages.sh`) lists installed software: repo, AUR,
AppImage, Snap, Flatpak and loose binaries, with the pacman log.

Commit text is shown as plain text only and is cut to a safe size (`Model.js`).

The repo list is in `BarWidget.qml`. Change it to match your own repos.

## Install

```bash
cp -r <this folder> ~/.config/omarchy/plugins/
omarchy restart shell        # a plugin reload is not always enough
```
Then put it on the bar from the bar's plugin settings (or `omarchy bar`).
