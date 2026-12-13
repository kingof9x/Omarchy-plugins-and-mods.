# Plugin Manager: local patch

<!-- 2026-12-12, Claude Code session, asked by kingof9x: added so the GPD bar can be rebuilt from this repo. -->

**Kind:** patch to a third-party plugin. The plugin itself is not in this repo.

- Upstream: <https://github.com/juancasanueva/omarchy-plugin-manager.git> (Juan Casanueva)
- Patch made against commit `3123f7c55931c5aa9be8c044ffc53f74d32d96ab` (Plugin Manager 1.11.6).
- On the machine: `~/.config/omarchy/plugins/io.github.juancasanueva.plugin-manager/`; the patch is kept up to date
  in `~/.config/omarchy/plugin-patches/` by [tools/plugin-mods](../../tools/plugin-mods/).
- Changes: shows local changes from [plugin-mods](../../tools/plugin-mods/) (new `LocalMods.qml`). A modified
  plugin wears a "modified" tag, and its update button runs "Update, keep my changes" instead of the normal update
  (`Expanded.qml`, `InstalledDetails.qml`, `InstalledListRow.qml`, `Panel.qml`, `PluginRow.qml`). Needs
  `plugin-mods` on the PATH. Read [local.patch](local.patch) for the details.

## Install

```bash
omarchy plugin add https://github.com/juancasanueva/omarchy-plugin-manager.git
cd ~/.config/omarchy/plugins/io.github.juancasanueva.plugin-manager
git checkout 3123f7c55931c5aa9be8c044ffc53f74d32d96ab
git apply /path/to/this/folder/local.patch
omarchy restart shell
```

Update it later with `plugin-mods update io.github.juancasanueva.plugin-manager`, not `omarchy plugin update`
(that refuses a plugin with local changes).
