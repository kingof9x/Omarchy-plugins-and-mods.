# Touch gestures (any touchscreen laptop)

**Kind:** own tool, system service. Hardware-neutral port of
[gpd-pinch-zoom](../../hardware/gpd-pocket-4/gpd-pinch-zoom/), made 2026-12-12 on the Pixelbook Go.

Same behaviour as gpd-pinch-zoom: it **grabs** the touchscreen, then

- **two-finger pinch** sends the zoom keys when a terminal has focus (foot, Alacritty, Ghostty, kitty),
- on a window that runs `claude` (Claude Code) with nothing on top: a **one-finger swipe** scrolls (virtual mouse
  `Touch Gestures Scroll`) and a **short tap** clicks, so the terminal never selects text by accident,
- every other touch goes on through a virtual copy of the touchscreen, `Touch Gestures Touchscreen`.

## What it finds by itself (the parts that were GPD-only)

| Was (gpd-pinch-zoom) | Now | Override in the service (`Environment=`) |
|---|---|---|
| Touchscreen named `NVTK0603:00 0603:F001` | First input device with direct touch and multitouch slots | `TOUCH_DEVICE=<evdev name>` (see `/proc/bus/input/devices`) |
| Panel `eDP-1` | First `eDP-*`, `LVDS-*` or `DSI-*` output | `TOUCH_MONITOR=<output>` |
| Rotation 3 when the touch dock's file is missing | The panel's own Hyprland transform (3 on the GPD's portrait panel, 0 on landscape panels) | write 0-3 into `~/.local/state/kingof9x.tomb-stone/touch-transform` (old path: Touch Tools now writes `~/.local/state/kingof9x.touch-tools/touch-transform`, so change `TRANSFORM_FILE` if you use Touch Tools) |
| `/home/kingof9x/...` for the scroll-speed and rotation files | The home of the user who owns the Hyprland socket | — |
| Virtual devices named "GPD Pocket 4 …" | "Touch Gestures …" (Hyprland: `touch-gestures-touchscreen`, `-scroll`, `-pinch-zoom`) | — |

Scroll speed: `~/.config/touch-scroll.conf`, `step = <n>` (bigger = slower; default 0.15). Read when all fingers lift.

Tested on the Pixelbook Go (touchscreen `ACPI0C50:00 0483:1058`, landscape, transform 0) on 2026-12-12.
Not yet run on the GPD Pocket 4; it keeps running gpd-pinch-zoom until then.

> **Needs root.** It reads `/dev/input`, writes `/dev/uinput` and runs as a system service. Read it first.

## Install

```bash
sudo pacman -S --needed python-evdev
sudo install -Dm755 touch-gestures.py /etc/touch-gestures/touch-gestures.py
sudo install -Dm644 touch-gestures.service /etc/systemd/system/touch-gestures.service
sudo systemctl daemon-reload && sudo systemctl enable --now touch-gestures
journalctl -u touch-gestures -n 3   # "running on <touchscreen> (...); grabbed=True"
python3 -I touch-gestures.py --test # gesture logic self-test, prints ok
```

If touch stops working: `sudo systemctl stop touch-gestures` gives the plain touchscreen back.
On the GPD, stop and disable `gpd-pinch-zoom` first: only one may grab the touchscreen.

## Works with

- [kingof9x.touch-tools](../../plugins/kingof9x.touch-tools/): reads its `touch-transform` file at the start of each touch.
- [claude-terminal-touch](../../claude-code/claude-terminal-touch/): also zooms the terminal; both send the same keys.
- Any Hyprland `input:touchdevice` setting now acts on the virtual `touch-gestures-touchscreen`.
