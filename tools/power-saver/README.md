# Power saver look

**Kind:** own tool. Made 2026-12-07. Works on any laptop.

`power-saver-look.py` runs as you, started by Hyprland (`config/hyprland/autostart.lua`). It watches the power
profile. In power-saver: the built-in panel at 60 Hz, blur and animations off (runtime only). Otherwise:
`hyprctl reload` (back to the panel's normal rate).

The root half that used to be here, `power-profile-tweaks` (PCIe ASPM and AMD panel power saving), is GPD-specific
and moved to [hardware/gpd-pocket-4/gpd-power-profile-tweaks/](../../hardware/gpd-pocket-4/gpd-power-profile-tweaks/)
on 2026-12-14.

## Install

```bash
install -Dm755 power-saver-look.py ~/.config/hypr/power-saver-look.py
# and the o.launch_on_start line from config/hyprland/autostart.lua
```

## Works with

Turning animations off changes how other things behave. See
[INTERACTIONS.md](../../INTERACTIONS.md#4-power-saver).

## On other hardware (added 2026-12-12)
- **`power-saver-look.py` works on any laptop.** It finds the built-in panel by itself (the first `eDP-*`, `LVDS-*`
  or `DSI-*` output; set `POWER_SAVER_PANEL=<output>` to pick another). The 60 Hz switch only happens when the panel
  has a faster mode *and* a 60 Hz mode at the same size (GPD Pocket 4: 144 → 60 Hz). A 60 Hz-only panel, like the
  Pixelbook Go's, keeps its mode; blur and animations still go off in power-saver.
  - It was `PANEL = "eDP-1"` before. **Copy this version to the GPD too** (`~/.config/hypr/power-saver-look.py`):
    the repo sync copies that file from the GPD, so an old copy there would put `eDP-1` back here.
  - `autostart.lua` on the GPD starts it by the path `/home/kingof9x/...`; on other machines use
    `o.launch_on_start(os.getenv("HOME") .. "/.config/hypr/power-saver-look.py")`.
