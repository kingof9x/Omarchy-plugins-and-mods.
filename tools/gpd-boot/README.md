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
