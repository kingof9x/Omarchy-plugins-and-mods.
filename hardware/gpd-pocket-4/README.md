# GPD Pocket 4

Fixes for the GPD Pocket 4 (AMD). Its panel is natively portrait (1600x2560) and is turned 270° (Hyprland
transform 3). Each folder has its own README. All of them need root.

| Folder | What it does |
|---|---|
| [gpd-pinch-zoom](gpd-pinch-zoom/) | Touchscreen: pinch zooms terminals; swipe and tap for Claude Code |
| [gpd-touchpad-scroll](gpd-touchpad-scroll/) | Fixes the touchpad's backwards scroll |
| [gpd-fan-boost](gpd-fan-boost/) | Faster fan when the CPU is hot |
| [gpd-fingerprint](gpd-fingerprint/) | FocalTech reader: driver, no autosuspend, fix after hibernation |
| [gpd-boot](gpd-boot/) | Boot screen and LUKS prompt the right way up |

Also made for this machine, but kept with the general items:

- [config/hyprland/input.lua](../../config/hyprland/input.lua) and [monitors.lua](../../config/hyprland/monitors.lua):
  touchscreen rotation and a 2 px gap above the bar.
- [tools/power-saver](../../tools/power-saver/): uses `eDP-1` at 144/60 Hz and `amdgpu` settings.

How they work together: [INTERACTIONS.md](../../INTERACTIONS.md#2-screen-rotation-and-touch).
