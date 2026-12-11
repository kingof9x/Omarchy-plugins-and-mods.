# GPD Pocket 4: fan boost

**Kind:** own tool, system service. Made 2026-12-07. Hardware: GPD Pocket 4 (in-kernel `gpd_fan` driver).

`fan-boost.py` leaves the firmware fan curve (~2100-3500 rpm) in charge until the CPU reaches 70 °C, then sets
pwm 192 (~4300 rpm), and 255 (~5350 rpm) from 80 °C. Below 62 °C it gives control back to the firmware.
It puts the firmware curve back when it stops and before sleep; `gpd-fan-boost-resume.service` starts it again after.

hwmon `pwm1_enable`: 2 = firmware curve, 1 = manual, **0 = full speed**. Never use `pwmconfig`.

> **Needs root.** These files go in `/etc` and run as system services. Read the scripts before you install them.

## Install

```bash
sudo install -Dm755 fan-boost.py /etc/gpd-pocket4/fan-boost.py
sudo install -Dm644 gpd-fan-boost.service gpd-fan-boost-resume.service -t /etc/systemd/system/
sudo systemctl enable --now gpd-fan-boost gpd-fan-boost-resume
```
