# Afterburn lock screen (with VJ mode)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: added so the GPD bar can be rebuilt from this repo. -->

**Kind:** clone of Omarchy's `omarchy.lock`, made by the Afterburn theme's `extras/install.sh` (the optional
"animate the lock screen with embers" step), with one local change.

- Afterburn: <https://github.com/silverwulf212/omarchy-afterburn-theme> (installed at commit `f6158b7`).
- Local change (2026-12-11): **VJ mode**. With "Keep on while locked" on in the Display panel
  ([kingof9x.monitor](../kingof9x.monitor/)), external displays keep showing their visuals while the laptop is locked
  (`VjOutput.qml`, `vj-blank.sh`, `Service.qml`), and the screensaver runs on the built-in display only
  ([tools/screensaver-theme-colors](../../tools/screensaver-theme-colors/) patch 0002).

Install: install Afterburn and run its `extras/install.sh`, answer yes to the lock screen. Then copy this folder over
`~/.config/omarchy/plugins/afterburn.lock/` and run `omarchy restart shell`. Not hardware-specific.

After an Omarchy update, the [post-update hook](../../tools/reapply-plugin-customizations/) rebuilds this folder from
Omarchy's lock screen and `customizations/changes.patch` (Afterburn's change and VJ mode). It keeps your `embers.*`.
