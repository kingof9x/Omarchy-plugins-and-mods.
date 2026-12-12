# Power saver: look and kernel settings

**Kind:** own tool, two parts. Made 2026-12-07. Both watch the power profile.

| File | Runs as | In power-saver | Otherwise |
|---|---|---|---|
| `power-saver-look.py` | user, started by Hyprland (`config/hyprland/autostart.lua`) | eDP-1 at 60 Hz, blur and animations off (runtime only) | `hyprctl reload` (144 Hz) |
| `power-profile-tweaks.sh` + `.service` | root | PCIe ASPM `powersupersave`, `amdgpu/panel_power_savings` 3 | `default` / 0 |

The service has `WantedBy=graphical.target`. With `multi-user.target` it made an ordering cycle with
`power-profiles-daemon` and did not start.

> **Needs root.** These files go in `/etc` and run as system services. Read the scripts before you install them. (Only the kernel part. The look script runs as you.)

## Install

```bash
install -Dm755 power-saver-look.py ~/.config/hypr/power-saver-look.py
# and the o.launch_on_start line from config/hyprland/autostart.lua
sudo install -Dm755 power-profile-tweaks.sh /etc/gpd-pocket4/power-profile-tweaks.sh
sudo install -Dm644 power-profile-tweaks.service /etc/systemd/system/
sudo systemctl enable --now power-profile-tweaks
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
- **`power-profile-tweaks` is still GPD-tuned. Check it before installing elsewhere:**
  - `amdgpu/panel_power_savings` (ABM) exists only on AMD graphics with an eDP panel. On Intel or NVIDIA the loop
    finds no file and skips it, so that half does nothing.
  - PCIe ASPM `powersupersave` works on most machines, but some Wi-Fi cards and NVMe drives misbehave with it. Watch
    `journalctl -k` for PCIe or AER errors after switching to power-saver.
  - It is installed at `/etc/gpd-pocket4/`. That path is only a name: on another machine pick a neutral one (for
    example `/etc/power-profile-tweaks/`) and change `ExecStart=` in the `.service` to match.
  - Not installed on the Pixelbook Go (2026-12-12): its thermald and power-limit tuning was still in progress.
