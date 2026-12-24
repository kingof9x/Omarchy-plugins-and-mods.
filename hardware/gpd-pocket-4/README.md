# GPD Pocket 4

Fixes for the GPD Pocket 4 (AMD). Its panel is natively portrait (1600x2560) and is turned 270° (Hyprland
transform 3). Each folder has its own README. All of them need root.

| Folder | What it does |
|---|---|
| [gpd-pinch-zoom](gpd-pinch-zoom/) | Touchscreen: pinch zooms terminals; swipe and tap for Claude Code |
| [gpd-touchpad-scroll](gpd-touchpad-scroll/) | Fixes the touchpad's backwards scroll |
| [gpd-fan-boost](gpd-fan-boost/) | Faster fan when the CPU is hot |
| [gpd-fingerprint](gpd-fingerprint/) | FocalTech reader: driver, no autosuspend, fix after hibernation |
| [gpd-hibernate-swap](gpd-hibernate-swap/) | Hibernate to the swapfile before zram (Omarchy 4.6.2 and later) |
| [gpd-boot](gpd-boot/) | Boot screen and LUKS prompt the right way up (and which other kernel options Omarchy makes) |

Also in this folder (added 2026-12-12):

- [PACKAGES.md](PACKAGES.md) and [packages/](packages/): every package installed after Omarchy, with what is GPD-only.
- [notes/gpd-pocket-4.md](notes/gpd-pocket-4.md): quirks, fixes and sources for this laptop (from `~/.agents/`).
- [notes/system-changes.md](notes/system-changes.md): the log of every change from stock Omarchy on the GPD, how to
  redo it and what to check after an update (from `~/.agents/`).
- [gpd-pinch-zoom/gpd-touch-scroll.conf](gpd-pinch-zoom/gpd-touch-scroll.conf) → `~/.config/`: touch scroll speed for
  Claude Code windows (`step = 0.04`, no root, applies after you lift your fingers).

Also made for this machine, but kept with the general items:

- [config/hyprland/input.lua](../../config/hyprland/input.lua) and [monitors.lua](../../config/hyprland/monitors.lua):
  touchscreen rotation and a 2 px gap above the bar.
- [tools/power-saver](../../tools/power-saver/): uses `eDP-1` at 144/60 Hz and `amdgpu` settings.
- [config/shell/shell.json](../../config/shell/shell.json): Touch Tools `output = "eDP-1"`; see
  [config/README.md](../../config/README.md#hardware-specific-parts-added-2026-12-12).
- [plugins/kingof9x.touch-tools](../../plugins/kingof9x.touch-tools/): rotation numbers and the accelerometer.
- [tools/winplug](../../tools/winplug/): `usb_bus = xhci.0`.
- [claude-code/config/CLAUDE.md](../../claude-code/config/CLAUDE.md): describes this machine.

How they work together: [INTERACTIONS.md](../../INTERACTIONS.md#2-screen-rotation-and-touch).
