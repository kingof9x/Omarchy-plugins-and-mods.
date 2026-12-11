# Screensaver in theme colours

**Kind:** change to Omarchy's screensaver (`omacom/omarchy-screensaver`), kept as a local build.
Made 2026-12-09/10. Not sent upstream: several open PRs there cover the same idea.

Each effect's colours are mapped to the nearest colours of the active theme
(`~/.local/state/omarchy/current/theme/colors.toml`): accent, backgrounds, foregrounds, selection, border gradient,
and ANSI colours near the accent's hue. Hue is weighted down, colourful mid-tones are lifted and pulled toward the
accent, so effects don't turn grey or purple. `blackhole` ignores colours, so it is left out of the random pick.

Turn it off or on: `omarchy-toggle screensaver-theme-colors-off`. One run: `--no-theme-colors` / `--theme-colors`.

## Install

```bash
git clone https://github.com/omacom/omarchy-screensaver && cd omarchy-screensaver
git checkout b3026b6                     # the commit the patch was made against
git am /path/to/0001-Colour-effects-from-the-active-Omarchy-theme.patch
cargo install --locked --path .         # to ~/.cargo/bin/omarchy-launch-screensaver
```

The bar and idle timer get `/usr/share/omarchy/bin` first in PATH, so the stock copy would still win. The PATH
block at the end of [config/hyprland/hyprland.lua](../../config/hyprland/hyprland.lua) puts `~/.cargo/bin` first.

Undo: `cargo uninstall omarchy-launch-screensaver` and remove that PATH block.

## Works with

- [kingof9x.monitor](../../plugins/kingof9x.monitor/): On/Off, Colours and Preview in the display panel.
- [config/shell/omarchy-menu.jsonc](../../config/shell/omarchy-menu.jsonc): System > Disable / Enable Screensaver.
- Any theme, e.g. [afterburn-cyber-orange](../../themes/afterburn-cyber-orange/).
