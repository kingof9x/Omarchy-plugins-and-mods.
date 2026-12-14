# GPD power-profile tweaks

<!-- 2026-12-14, Claude Code session, asked by kingof9x: moved here from tools/power-saver/; it is GPD-specific. -->

**Kind:** own, made 2026-12-07 on the GPD Pocket 4. **GPD only. Needs root.**

A system service that watches the power profile and changes two kernel settings:

| | In power-saver | Otherwise |
|---|---|---|
| PCIe ASPM (`/sys/module/pcie_aspm/parameters/policy`) | `powersupersave` | `default` |
| AMD panel backlight saving (`amdgpu/panel_power_savings`, ABM) | 3 | 0 |

Why GPD only: the ABM half exists only on AMD graphics with an eDP panel, and the ASPM setting was tested only with
the GPD's Wi-Fi card and NVMe drive (some misbehave with `powersupersave`). It is not installed on the Pixelbook Go.

The user-level half, `power-saver-look.py` (60 Hz, no blur or animations in power-saver), works on any laptop and
stays in [tools/power-saver/](../../../tools/power-saver/).

## Install (GPD)

```bash
sudo install -Dm755 power-profile-tweaks.sh /etc/gpd-pocket4/power-profile-tweaks.sh
sudo install -Dm644 power-profile-tweaks.service /etc/systemd/system/
sudo systemctl enable --now power-profile-tweaks
```

The service has `WantedBy=graphical.target`. With `multi-user.target` it made an ordering cycle with
`power-profiles-daemon` and did not start. Undo: `sudo systemctl disable --now power-profile-tweaks`.
