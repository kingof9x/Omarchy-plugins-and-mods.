# Proposed power profile change (Pixelbook Go)

**Status:** proposed, **not applied**. Measured on the Pixelbook Go (NYNEX) on 2026-12-11.
Related: [thermal/](thermal/) (the live thermald config this proposal changes).

## The question

Is the higher power limit making the CPU run hotter, so that thermal management throttles it and slows the
machine down to protect it from overheating?

## Short answer

**Mostly yes, with a twist.** The problem isn't sustained power. It's short power bursts heating the chip until
the CPU's own emergency protection cuts the clock speed. The thermald config is set to step in only *after*
that protection has already fired.

## What was measured (20 seconds, nearly idle: Chrome using about 6% CPU)

| | Value |
|---|---|
| Power profile | `performance` |
| PL1 (sustained power limit) | **7 W** |
| PL2 (short-burst power limit) | **18 W** |
| CPU temperature | **67–88 °C**, jumping up and down every couple of seconds |
| Clock speed | Mostly **3.4–4.1 GHz** (near maximum), then dropping to **861–1281 MHz** in one sample |
| Hardware throttle events | **35 in 20 seconds**. About **130,000** since boot (24 days) |
| Hardware throttle point (TCC) | 100 °C maximum minus a 10 °C offset = **90 °C** |
| thermald's trip point (`B0D4`) | **92 °C** |

Sources: `powerprofilesctl get`, `/sys/class/powercap/intel-rapl:0/constraint_*_power_limit_uw`,
`/sys/class/thermal/thermal_zone*/`, `/proc/cpuinfo`,
`/sys/devices/system/cpu/cpu*/thermal_throttle/package_throttle_count`, `coretemp` `temp1_crit`, and the
PCI `tcc_offset_degree_celsius` file.

## What's happening

1. The `performance` profile and the 18 W burst limit let the CPU jump to about 4 GHz even for small tasks.
2. This chip (i7-8500Y) is designed for about 5 W in a fanless case, so 18 W bursts heat it to near 90 °C within
   seconds.
3. At 90 °C the CPU's built-in protection (the TCC throttle) cuts the clocks hard. That's the drop to about
   860 MHz that was seen, and it's what you feel as stutter.
4. thermald is set to slow things down gently only at **92 °C**. It almost never gets the chance, because the
   hardware has already throttled at 90 °C. So the gentle software control is effectively switched off, and the
   abrupt hardware throttle does all the work.

So the slowdowns are an on/off cycle (boost, overheat, hard throttle, cool, boost again), not a steady
overload. This matches the earlier finding in [thermal/README.md](thermal/README.md#lessons-learned): limits
around 7 W / 12 W held a steady 2.0–2.8 GHz, while higher limits made the clocks swing between about 400 MHz
and 3.4 GHz.

### Background

- **Two separate layers protect the CPU.** The hardware TCC throttle is a blunt emergency brake that roughly
  halves the clocks at once. thermald is meant to be a gentle brake that trims the power limit before the
  hardware has to act. That only works if thermald's trip point is set **below** the hardware's 90 °C, not
  above it.
- **The burst limit (PL2) heats the chip faster than the sustained limit (PL1).** PL1 is 7 W, but PL2 allows
  18 W in bursts, and in a fanless laptop a few seconds at 18 W is enough to hit the throttle point.
- **The `performance` profile also plays a part.** It tells the CPU to run at top speed for any work, which is
  why it sat near 4 GHz at a load average of 0.75.

### Limits of what was checked

- Actual watts were not measured: reading the CPU's power meter (`energy_uj`) needs root.
- It isn't known what set PL1 to 7 W and PL2 to 18 W. It could be firmware defaults, thermald, or a leftover from
  the old power-sync script (see
  [thermal/README.md](thermal/README.md#removed-pixelbook-power-profile-sync), now deleted) running before it was disabled.

## How to fix it, from least to most invasive

**1. Quick test, nothing permanent.** Switch to the balanced profile and see whether the machine feels smoother:

```bash
powerprofilesctl set balanced
# to go back: powerprofilesctl set performance
```

**2. Let thermald act before the hardware does.** In `/etc/thermald/thermal-conf.xml`, lower the `B0D4` trip
from `92000` to `85000` (85 °C), then:

```bash
sudo systemctl restart thermald
journalctl -u thermald -b | tail -3   # should still say "Using config file /etc/thermald/thermal-conf.xml"
```

If it's applied, update [thermal/thermal-conf.xml](thermal/thermal-conf.xml) in this repo to match.

**3. Cap the burst limit at 12 W.** This is temporary and resets at reboot, so it's a safe test:

```bash
echo 12000000 | sudo tee /sys/class/powercap/intel-rapl:0/constraint_1_power_limit_uw
```

If it helps, it can be made permanent with a small one-shot systemd service that writes the value once at
boot. Don't use a loop like the old power-sync script.

**Recommended order:** start with step 2. It's a one-number change to the config this repo records. Add step 3
if the throttle counter is still climbing after that.

## How to tell whether a change helped

Watch the throttle counter. If it stays almost flat during normal use, the CPU is no longer hitting its
emergency brake:

```bash
watch -n2 cat /sys/devices/system/cpu/cpu0/thermal_throttle/package_throttle_count
```
