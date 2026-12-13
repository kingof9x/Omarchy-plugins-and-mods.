# plugin-mods

<!-- 2026-12-12, Claude Code session, asked by kingof9x: found on the GPD by the full audit; not in the repo before. -->

**Kind:** own (2026-12-11). Keeps local changes to Omarchy shell plugins across plugin updates.
`omarchy plugin update` and the Plugin Manager refuse to update a plugin with local changes, and a forced update
loses them. `plugin-mods` saves each change as a patch, updates, and applies the patch again. If the patch no
longer applies, it rolls back to the old version with the changes. Nothing is lost.

- `plugin-mods` (Python) → `~/.config/omarchy/plugin-patches/plugin-mods`, linked as `~/.local/bin/plugin-mods`.
- `mods.json` → `~/.config/omarchy/plugin-patches/mods.json`: the forks and their bases (Touch Tools =
  `djc.tomb-stone` at `e389e2f`).
- The patches it writes are in this repo next to each plugin: Claude Critter, Claude Pulse, Plugin Manager
  `local.patch`, and Touch Tools `fork.patch` (see [plugins/README.md](../../plugins/README.md)).

## Use

```bash
plugin-mods status              # every plugin with local changes
plugin-mods save --all          # write the patches from the current files
plugin-mods update <id>         # update and re-apply the changes
plugin-mods apply <id>          # re-apply a saved patch to a clean plugin
```

## Install

```bash
mkdir -p ~/.config/omarchy/plugin-patches
cp plugin-mods mods.json ~/.config/omarchy/plugin-patches/
ln -sf ~/.config/omarchy/plugin-patches/plugin-mods ~/.local/bin/plugin-mods
```

Works with the [Plugin Manager patch](../../plugins/io.github.juancasanueva.plugin-manager/) ("Update, keep my
changes"). **Hardware-specific:** no.
