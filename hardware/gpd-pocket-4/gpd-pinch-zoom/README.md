# GPD Pocket 4: touchscreen gestures (pinch zoom, Claude Code scroll)

**Kind:** own tool, system service. Made 2026-12-08, much changed 2026-12-10. Hardware: GPD Pocket 4 touchscreen.

`pinch-zoom.py` (python-evdev) **grabs** the touchscreen:

- **Two-finger pinch** sends the zoom keys (through a virtual keyboard) when a terminal has focus
  (foot, Alacritty, Ghostty, kitty).
- On a window that runs `claude` (Claude Code) with nothing on top: a **one-finger swipe** sends mouse wheel steps
  (virtual mouse `gpd-pocket-4-touch-scroll`), a **short tap** is a left click. Ghostty never sees those touches,
  so there is no accidental text selection.
- All other touches go on through a virtual copy of the touchscreen, `gpd-pocket-4-touchscreen`.

Scroll speed: `~/.config/gpd-touch-scroll.conf`, `step = <n>` (bigger = slower). Read when all fingers lift.

If touch stops working: `sudo systemctl stop gpd-pinch-zoom` gives the plain touchscreen back.

> **Needs root.** These files go in `/etc` and run as system services. Read the scripts before you install them.

## Install

`install.sh` copies the script and unit, restarts the service and commits in `/etc` git:
```bash
pkexec bash install.sh "<commit message>"
```

## Works with

- Reads the touchscreen's turn from [kingof9x.touch-tools](../../../plugins/kingof9x.touch-tools/) at the start of
  each touch: `~/.local/state/kingof9x.touch-tools/touch-transform`. (Fixed 2026-12-13: after the rename from
  Tomb Stone, the service read the old `kingof9x.tomb-stone` path and always used rotation 3, so touch in Claude
  Code windows was wrong in portrait.)
- [claude-terminal-touch](../../../claude-code/claude-terminal-touch/) also zooms the terminal (Ctrl+=). Both send the
  same keys, so they add up.

See [INTERACTIONS.md](../../../INTERACTIONS.md#2-screen-rotation-and-touch).

**Other hardware:** a hardware-neutral version (finds the touchscreen and panel by itself) is in
[tools/touch-gestures](../../../tools/touch-gestures/) (2026-12-12, running on the Pixelbook Go).
