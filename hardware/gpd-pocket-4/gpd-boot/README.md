# GPD Pocket 4: rotated boot screen

**Kind:** own config. Made 2026-12-07.

The GPD Pocket 4 panel is natively portrait. `gpd-pocket4-panel.conf` turns the console, Plymouth and the LUKS
password prompt the right way up:
`video=eDP-1:panel_orientation=right_side_up fbcon=rotate:1`

The desktop itself is turned by Hyprland (`omarchy hyprland monitor rotate 270`, transform 3).

> **Needs root.** These files go in `/etc` and run as system services. Read the scripts before you install them.

## Install (systemd-boot with UKIs)

```bash
sudo install -Dm644 gpd-pocket4-panel.conf /etc/cmdline.d/gpd-pocket4-panel.conf
omarchy-boot-rebuild
```

## Other kernel options on the GPD (added 2026-12-12)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: the full audit looked at every /etc/cmdline.d file. -->

The other files in `/etc/cmdline.d/` on the GPD are made by Omarchy, so they are not in this repo:

| File | Made by | What it does |
|---|---|---|
| `amd-gpu-memory.conf` | the Omarchy installer (AMD machines) | `ttm.pages_limit=…`: how much RAM the AMD iGPU can use, sized to the RAM |
| `rtc-alarm.conf` | `omarchy hibernation setup` | `rtc_cmos.use_acpi_alarm=1`: the wake-up alarm works with hibernation |
| `resume.conf` | `omarchy hibernation setup` | `resume=` and `resume_offset=` (different on every disk) |

The `mkinitcpio.conf.d` files are Omarchy's own (`omarchy-settings` and hibernation setup), except
`zz-nynex-splash.conf` ([tools/nynex-boot-logo](../../../tools/nynex-boot-logo/)). `/etc/fstab` is machine-only.
