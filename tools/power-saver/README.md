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
