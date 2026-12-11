# Config files

Copies of the user config files that hold changes. Most of each file is Omarchy's stock comments; the table lists
the parts that were added. **Don't copy a whole file over your own**: copy the parts you want.

| File | Goes in | What was added | Used by |
|---|---|---|---|
| `hyprland/hyprland.lua` | `~/.config/hypr/` | PATH block at the end: `~/.cargo/bin` first | [screensaver-theme-colors](../tools/screensaver-theme-colors/) |
| `hyprland/input.lua` | `~/.config/hypr/` | Touchscreen turned with the panel (transform 3); reads the touch dock's `touch-transform`; Caps Lock = Super | [kingof9x.tomb-stone](../plugins/kingof9x.tomb-stone/), GPD Pocket 4 |
| `hyprland/monitors.lua` | `~/.config/hypr/` | 2 px reserved above the bar on eDP-1 | bar sizing |
| `hyprland/bindings.lua` | `~/.config/hypr/` | Super+Esc: leave HDMI Capture full screen, else System menu | [hdmi-capture](../tools/hdmi-capture/) |
| `hyprland/looknfeel.lua` | `~/.config/hypr/` | HDMI Capture floats; `cursor.no_warps` (pointer stays put on focus change) | [hdmi-capture](../tools/hdmi-capture/) |
| `hyprland/autostart.lua` | `~/.config/hypr/` | Starts `power-saver-look.py` (fix the `/home/kingof9x` path for your user) | [power-saver](../tools/power-saver/) |
| `shell/shell.toml` | `~/.config/omarchy/` | Touch-sized bar (`[bar]` sizes), font base size, 1.3x spacing | all bar plugins |
| `shell/omarchy-menu.jsonc` | `~/.config/omarchy/extensions/` | System menu rows: screensaver on/off, lock screen on/off, snapshot/undo/redo task | [screensaver-theme-colors](../tools/screensaver-theme-colors/), [lock-screen-toggle](../tools/lock-screen-toggle/) |
| `fonts/60-opendyslexic.conf` | `~/.config/fontconfig/conf.d/` | OpenDyslexic for sans-serif, serif and system-ui (needs `otf-opendyslexic-nerd`) | everything |

The **Take Snapshot / Undo a Task / Redo a Task** menu rows call `snapshot-note`, `undo-task` and `redo-task`
from a task tool that is still being built. It is not in this repo yet; remove those rows if you don't have it.

After an edit: `hyprctl configerrors` should be empty, and `omarchy restart shell` for the bar.
