# Pixelbook Go thermald config

**Kind:** own. Copied from the Pixelbook Go (NYNEX) as it is live on 2026-12-11. **Root needed.**

Omarchy runs `thermald --adaptive`. On the Pixelbook Go it reads the firmware trip points wrong (the kernel
shows the TSR passive trips as -274 °C), writes `*` trip temperatures into
`/var/run/thermald/thermal-conf.xml.auto` and throttles all the time: RAPL PL1 pushed to about 3 W, CPU stuck
near 400–700 MHz. The graphics driver was suspected first; it was fine.

| File | Goes to | What it does |
|---|---|---|
| `thermal-conf.xml` | `/etc/thermald/thermal-conf.xml` | Hand-written config: `PERFORMANCE` preference, PPCC PL1 **9–12 W**, one passive trip on `B0D4` (CPU) at **92 °C** using `rapl_controller` |
| `thermald-override.conf` | `/etc/systemd/system/thermald.service.d/override.conf` | Drops `--adaptive` and adds `--config-file /etc/thermald/thermal-conf.xml` |

`--config-file` is required: without it thermald still prefers the generated `.auto` file.

## Install

```bash
sudo install -Dm644 thermal-conf.xml /etc/thermald/thermal-conf.xml
sudo install -Dm644 thermald-override.conf /etc/systemd/system/thermald.service.d/override.conf
sudo systemctl daemon-reload
sudo systemctl restart thermald
journalctl -u thermald -b | grep -i 'config file'   # should name /etc/thermald/thermal-conf.xml
```

Undo: `sudo rm /etc/systemd/system/thermald.service.d/override.conf && sudo systemctl daemon-reload && sudo systemctl restart thermald`.

## Lessons learned

- The machine is fanless. Short bursts reach 1.5–2.1 GHz on all cores; long all-core load drops back once the
  skin sensors reach their trips. That is a physical limit, not a config problem.
- Very high PL1/PL2 limits (12 W / 18 W, forced every 2 s by the loop below) made the CPU **cycle between
  400 MHz and 3.4 GHz** under load: the platform hard-clamps. Lower limits held a steady 2.0–2.8 GHz in the
  same test. If you change the PPCC numbers, watch `turbostat` or `/proc/cpuinfo` MHz under a sustained load.
- After a thermald update, check the journal line above and that PL1 is not stuck low:
  `cat /sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw`.

## Removed: `pixelbook-power-profile-sync`

`pixelbook-power-profile-sync` (+ its service) was added by another AI agent (Antigravity) on 2026-11-07. It rewrote RAPL
PL1/PL2, HWP boost, the TCC offset and GPU clocks every 2 seconds to match the power profile. It caused the
400 MHz ↔ 3.4 GHz cycling above and was disabled, then **deleted from the machine on 2026-12-11**
(`/usr/local/bin/pixelbook-power-profile-sync` and `/etc/systemd/system/pixelbook-power-profile-sync.service`).
The copy that used to live in this folder was removed too. To read the old script, see it in git history at commit
`a3d9c80` (`hardware/pixelbook-go/thermal/power-profile-sync-disabled/`). Don't reinstall it.
