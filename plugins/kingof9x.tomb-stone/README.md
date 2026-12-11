# Tomb Stone (GPD)

**Kind:** modified copy of [djc's Tomb Stone](https://github.com/coxdylan7/tomb-stone) 0.2.6 (MIT, commit `e389e2f`).
Renamed to `kingof9x.tomb-stone` so upstream updates can't overwrite it.

A touch dock at the top edge of the screen, for a tablet-style laptop (GPD Pocket 4).

## What changed from upstream

- **Bar button** (`BarWidget.qml`, new) shows and hides the dock. About 111 px wide, same as the
  [Dictate](../kingof9x.dictate/) button.
- **Pin** reserves the dock's space so windows don't go under it; **Hide** puts it away. 6 px gap from the bar.
- **Rotate** buttons (`helpers/rotate.sh`, `helpers/write-rotation.py`): manual Landscape / Portrait, and auto-rotate
  from the accelerometer (mxc4005). It turns the screen (saved by Omarchy) **and** the touchscreen.
  - Landscape = transform 3. Portrait = 2 (hinge on the right, the Portrait button), 0 (hinge on the left, auto only).
  - The touchscreen's turn is written to `~/.local/state/kingof9x.tomb-stone/touch-transform` (0-3).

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
