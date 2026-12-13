# Touch Tools (was Tomb Stone)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: renamed on the machine on 2026-12-11; folder and text follow. -->

**Kind:** modified copy of [djc's Tomb Stone](https://github.com/coxdylan7/tomb-stone) 0.2.6 (MIT, commit `e389e2f`).
Was `kingof9x.tomb-stone`; renamed to `kingof9x.touch-tools` (Touch Tools 0.3.0) on 2026-12-11, because it is now
kingof9x's own plugin. The changes against Tomb Stone `e389e2f` are in [fork.patch](fork.patch) (kept up to date by
[tools/plugin-mods](../../tools/plugin-mods/)).

A touch dock at the top edge of the screen, for a tablet-style laptop (GPD Pocket 4).

## What changed from upstream

- **Bar button** (`BarWidget.qml`, new) shows and hides the dock. About 111 px wide, same as the
  [Dictate](../kingof9x.dictate/) button.
- **Pin** reserves the dock's space so windows don't go under it; **Hide** puts it away. 6 px gap from the bar.
- **Rotate** buttons (`helpers/rotate.sh`, `helpers/write-rotation.py`): manual Landscape / Portrait, and auto-rotate
  from the accelerometer (mxc4005). It turns the screen (saved by Omarchy) **and** the touchscreen.
  - Landscape = transform 3. Portrait = 2 (hinge on the right, the Portrait button), 0 (hinge on the left, auto only).
  - The touchscreen's turn is written to `~/.local/state/kingof9x.touch-tools/touch-transform` (0-3).

- **Pin also pins the app dock** (`helpers/dock-pin.sh`, 2026-12-11): the Omarchy dock goes to "always" and tiled
  windows get a larger gap on the dock's edge, so they do not go under it. Unpin puts both back.
- **Bigger bar while pinned** (2026-12-11): the bar is about 1.5 times bigger while the touch dock is pinned, so it
  is easier to touch. Only the running shell changes; `shell.toml` is not edited.
- Buttons are chosen in `shell.json` (`buttons`: launcher, workspaces, rotate, layout, tablet, lock, battery).

## Hardware-specific

`output = "eDP-1"` (in `shell.json`) and the rotation numbers are for the GPD's portrait panel, and auto-rotate needs
its mxc4005 accelerometer. On other hardware, set `output` to the built-in panel (`hyprctl monitors`), keep
`autoRotate` off unless the machine has an accelerometer, and check which transform is landscape.

## Works with

The `touch-transform` file is read by two other things. If you change its path or format, change them too:

- [config/hyprland/input.lua](../../config/hyprland/input.lua): keeps the touchscreen turned after a Hyprland reload.
- [gpd-pinch-zoom](../../hardware/gpd-pocket-4/gpd-pinch-zoom/): maps finger positions to the screen.

See [INTERACTIONS.md](../../INTERACTIONS.md#2-screen-rotation-and-touch).

## Install

```bash
cp -r <this folder> ~/.config/omarchy/plugins/
omarchy restart shell        # a plugin reload is not always enough
```
Then put it on the bar from the bar's plugin settings (or `omarchy bar`).
