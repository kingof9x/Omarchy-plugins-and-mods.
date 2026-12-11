# Pixelbook Go: desktop config

Copied from the Pixelbook Go (NYNEX) on 2026-12-11. These are the **Pixelbook's** files; the GPD Pocket 4's are
in the repo's top-level [`config/`](../../../config/). Don't copy them over each other: merge the blocks you want.

| File | Goes to | Pixelbook-specific parts |
|---|---|---|
| `hyprland/hyprland.lua` | `~/.config/hypr/` | Loads `hypr.led-software` at the end (Wine LED apps) |
| `hyprland/monitors.lua` | `~/.config/hypr/` | 4K panel `eDP-1` at 3840x2160@60, scale 2, `GDK_SCALE=2` |
| `hyprland/input.lua` | `~/.config/hypr/` | `repeat_delay` 500 / `repeat_rate` 30, touchpad `scroll_factor` 0.2, terminals 0.75, 3-finger workspace swipe |
| `hyprland/looknfeel.lua` | `~/.config/hypr/` | No cursor warping on focus or workspace change |
| `hyprland/bindings.lua` | `~/.config/hypr/` | Brightness keys → `brightness-with-keyboard`; Overview key (`XF86LaunchA`) and F4 → Birdseye; 3-finger up/down → Birdseye; flea file manager |
| `hyprland/autostart.lua` | `~/.config/hypr/` | `screensaver-hide-bar` (the line is in twice on the machine), and `kbd-backlight-resume-watch` (**added in this repo 2026-12-11**, not yet on the machine) |
| `hyprland/led-software.lua` | `~/.config/hypr/` | Window rules for the Wine LED apps, see [tools/wine-led-software](../../../tools/wine-led-software/) |
| `chromium/chrome-flags.conf`, `chromium-flags.conf` | `~/.config/` | VA-API hardware video decode/encode features for the UHD 615, and loads the `disable-av1` extension (see [`../browser-extensions/`](../browser-extensions/)). **The extension path contains the home folder: change it for another user** |
| `nautilus/forward_key.py` | `~/.local/share/nautilus-python/extensions/` | The 2nd top-row key (refresh icon, `XF86Reload`) and F2 = Forward in Files |
| `bin/screensaver-hide-bar` | `~/.local/bin/` | Hides the bar while the screensaver shows (Omarchy 4.5 opens it on a special workspace, so the bar stayed on top). Needs `socat` and `jq`. Remove once Omarchy fixes it |

After editing Hyprland files: `hyprctl reload && hyprctl configerrors` (must print nothing).

Also set on this machine during the performance work (2026-11-06): window/bar opacity to opaque and
animations off, because blur at 4K on the UHD 615 cost a lot of GPU time.
