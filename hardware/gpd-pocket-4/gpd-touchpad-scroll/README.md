# GPD Pocket 4: touchpad scroll fix

**Kind:** own tool, system service. Made 2026-12-07. Hardware: GPD Pocket 4.

The touchpad is a USB mouse emulator (`HAILUCK CO.,LTD USB KEYBOARD Mouse`) whose scroll wheel runs backwards.
`touchpad-scroll-fix.py` (python-evdev) grabs the device, flips its wheel events and sends them again from a
virtual mouse, `gpd-pocket-4-touchpad`.

Because of this, set the scroll direction **globally** (Hyprland `input.natural_scroll`), never per device.

> **Needs root.** These files go in `/etc` and run as system services. Read the scripts before you install them.

## Install

```bash
sudo install -Dm755 touchpad-scroll-fix.py /etc/gpd-pocket4/touchpad-scroll-fix.py
sudo install -Dm644 gpd-touchpad-scroll.service /etc/systemd/system/gpd-touchpad-scroll.service
sudo systemctl enable --now gpd-touchpad-scroll
```
Needs `python-evdev`.
