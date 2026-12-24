# My Omarchy menu

<!-- 2026-12-12, Claude Code session, asked by kingof9x: added so the GPD bar can be rebuilt from this repo. -->

**Kind:** clone of Omarchy's `omarchy.menu` (`omarchy plugin clone omarchy.menu`), with touch scrolling: drag a
finger to scroll the menu lists.

Install: copy this folder to `~/.config/omarchy/plugins/`. In `~/.config/omarchy/shell.json`, put `kingof9x.menu`
on the bar, add `omarchy.menu` to `disabledPlugins` and `kingof9x.menu` to `cloneSourceRestores` (as in
[config/shell/shell.json](../../config/shell/shell.json)). Run `omarchy restart shell`. After an Omarchy update that
changes the built-in menu, [tools/reapply-plugin-customizations](../../tools/reapply-plugin-customizations/)
rebuilds it from `customizations/changes.patch`. Not hardware-specific.
