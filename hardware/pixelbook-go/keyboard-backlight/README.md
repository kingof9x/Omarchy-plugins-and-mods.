# Keyboard backlight follows screen brightness

**Kind:** own. Copied from the Pixelbook Go (NYNEX) on 2026-12-11.

The Pixelbook Go has no keyboard-backlight keys. These make the keyboard backlight
(`/sys/class/leds/chromeos::kbd_backlight`) follow the internal screen's brightness, as a percentage.

| File | Goes to | What it does |
|---|---|---|
| `brightness-with-keyboard` | `~/.local/bin/` | Runs `omarchy-brightness-display` with its arguments, then sets the keyboard backlight to the same %. `brightness-with-keyboard sync` only does the second part. Ignores external monitors |
| `kbd-backlight-resume-watch` | `~/.local/bin/` | Watches logind's `PrepareForSleep` signal and runs `sync` 1, 3 and 6 s after wake (the Chromebook EC turns the backlight off across sleep) |

The brightness keys are rebound to the script in
[`../config/hyprland/bindings.lua`](../config/hyprland/bindings.lua) (the block under
"Keyboard backlight follows screen brightness").

The resume watcher is started from [`../config/hyprland/autostart.lua`](../config/hyprland/autostart.lua).
**Note:** that autostart line was added in this repo on 2026-12-11. On the machine the script existed but
nothing started it, so the backlight stayed off after resume until the next brightness key press.

## Install

```bash
install -Dm755 brightness-with-keyboard kbd-backlight-resume-watch -t ~/.local/bin/
# then add the bindings block and the autostart line from ../config/hyprland/ to your own files
hyprctl reload && hyprctl configerrors
```

Needs `brightnessctl` and `gdbus` (glib2), both present on Omarchy.
