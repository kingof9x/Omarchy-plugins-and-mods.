# DA7219 headset codec is dead after suspend/resume (Pixelbook Go / Atlas)

Draft bug report for the kernel audio maintainers, plus the evidence behind it.
Investigated on 2026-11-16.

## Summary

On a Google Pixelbook Go (Atlas) running the `snd_soc_avs` driver, the DA7219
headset codec stops working at some point after boot: no sound from the
headphone jack and no jack-insertion detection. The PCM still opens and the
stream runs, so nothing reports an error.

Reading the chip directly over I2C shows it sitting in its power-on-reset state
(`SYSTEM_ACTIVE = 0`, accessory detect disabled) while the driver's regmap cache
still holds the programmed configuration. The machine had been through six S3
(`deep`) suspend cycles since boot. Unbinding and rebinding the `da7219` I2C
driver restores both playback and jack detection immediately.

The working theory is that the codec loses power (or is otherwise reset) across
S3, and `da7219_resume()` does not re-initialise it: it never rewrites
`SYSTEM_ACTIVE` and never syncs the register cache.

## System

| | |
|---|---|
| Machine | Google Pixelbook Go, board `Atlas` (Amber Lake / Kaby Lake family) |
| Firmware | coreboot, MrChromebox-2609.3 (10/28/2026), UEFI full ROM |
| Distro | Omarchy (Arch Linux) |
| Kernel | `linux-lts` 6.18.57-2 |
| Audio driver | `snd_soc_avs` (`CONFIG_SND_SOC_INTEL_AVS_MACH_DA7219=m`) |
| Machine driver | `avs_da7219`, card "AVS I2S DA7219", topology `intel/avs/da7219-tplg.bin` |
| Codec | Dialog DA7219, ACPI `DLGS7219:00` (`\_SB_.PCI0.I2C4.DLG7`), I2C bus 3, address 0x1a, on SSP1 |
| Codec IRQ | 58, `IR-IO-APIC`, fasteoi, level (`da7219-aad`) |
| Other audio | MAX98373 speaker amps (`avs_max98373`, SSP0), DMIC, HDMI |
| Packages | linux-firmware 20260916-1, alsa-ucm-conf 1.2.16.1-1, alsa-lib 1.2.16.1-1, pipewire 1.6.9, wireplumber 0.5.18 |
| Suspend mode | `/sys/power/mem_sleep`: `s2idle [deep]` (S3) |

## Symptoms

Observed about 6.5 days after boot, with 6 `PM: suspend entry (deep)` cycles in
the journal for that boot:

- Headphones plugged in, 440 Hz tone played to `hw:1,0` (S16_LE, 48 kHz, stereo):
  no sound. `aplay`/`speaker-test` return no error and the PCM status shows
  `RUNNING` with `hw_ptr` advancing.
- `Headphone Jack`, `Headset Mic Jack` and `Line Out Jack` controls all read `off`.
- `/proc/interrupts` shows 0 interrupts for `da7219-aad` on all CPUs since boot.
- Kernel log on every stream start: `da7219 i2c-DLGS7219:00: SRM failed to lock`.
- Mixer state is fine: `Headphone Switch` on/on, `Headphone Volume` 50/63,
  `Headphone Jack Switch` on, DAC to mixer routing enabled.

## Evidence

### 1. regmap debugfs (cache view) while playing

`/sys/kernel/debug/regmap/i2c-DLGS7219:00/registers`, 2.5 s into playback.
Non-volatile registers come from the cache and look correctly programmed:

| Reg | Name | Idle | Playing | Meaning while playing |
|---|---|---|---|---|
| 0x20 | PLL_CTRL | 0x0c | 0x8c | PLL in SRM mode |
| 0x2c | DAI_CTRL | 0x28 | 0xa8 | DAI enabled |
| 0x47 | CP_CTRL | 0x20 | 0xa0 | charge pump enabled |
| 0x69/0x6a | DAC_L/R_CTRL | 0x20 | 0xa0 | DACs enabled |
| 0x6b/0x6c | HP_L/R_CTRL | 0x24 | 0xa0 | headphone amps enabled |
| 0x6e/0x6f | MIXOUT_L/R_CTRL | 0x10 | 0x90 | output mixers enabled |
| 0xc6 | ACCDET_CONFIG_1 | 0xc1 | 0xc1 | accessory detect enabled |

Volatile registers are read from the chip and say otherwise:

| Reg | Name | Value | Meaning |
|---|---|---|---|
| 0x25 | PLL_SRM_STS | 0x00 | no MCLK detected, SRM not locked |
| 0xc0 | ACCDET_STATUS_A | 0x04 | no jack inserted (headphones were plugged in) |

### 2. Direct I2C reads (bypassing regmap)

`i2cget -f -y 3 0x1a <reg>`, idle, before touching anything:

| Reg | Name | Chip | Cache | Chip reset default |
|---|---|---|---|---|
| 0x81 | CHIP_ID1 | 0x23 | 0x23 | |
| 0xfd | SYSTEM_ACTIVE | **0x00** | 0x00 (never updated, see below) | 0x00 |
| 0xc6 | ACCDET_CONFIG_1 | **0xd6** | 0xc1 | 0xd6 |
| 0x20 | PLL_CTRL | **0x10** | 0x0c | 0x10 |
| 0x6b | HP_L_CTRL | **0x40** | 0x24 | 0x40 |
| 0x2c | DAI_CTRL | 0x28 | 0x28 | 0x28 |
| 0x32 | REFERENCES | 0x08 | 0x08 | 0x08 |
| 0x25 | PLL_SRM_STS | 0x00 | volatile | |
| 0xc0 | ACCDET_STATUS_A | 0x04 | volatile | |

So the chip answers on I2C, but `SYSTEM_ACTIVE` is 0 and several registers hold
their reset defaults (`da7219_reg_defaults[]`) instead of what the driver wrote.
Every register read from the chip matched its reset default; the ones that also
match the cache (`DAI_CTRL`, `REFERENCES`) are those where the idle cached value
equals the default.

### 3. Setting SYSTEM_ACTIVE by hand restores the clock path

`i2cset -f -y 3 0x1a 0xfd 0x01`, then the same tone:

| Reg | Before | 3 s into playback |
|---|---|---|
| 0xfd SYSTEM_ACTIVE | 0x00 | 0x01 |
| 0x25 PLL_SRM_STS | 0x00 | **0xf7** (MCLK present, SRM locked) |
| 0x20 PLL_CTRL | 0x10 | 0x8c |
| 0x2c DAI_CTRL | 0x28 | 0xa8 |
| 0x6b HP_L_CTRL | 0x40 | 0xa0 |
| 0xc0 ACCDET_STATUS_A | 0x04 | 0x04 (accessory detect still disabled on the chip) |

With the chip active, register writes take effect and the PLL locks. Jack
detection stays dead because `ACCDET_EN` and the rest of the AAD setup are
still at reset values.

### 4. Rebinding the codec driver fixes everything

```
echo i2c-DLGS7219:00 > /sys/bus/i2c/drivers/da7219/unbind
echo i2c-DLGS7219:00 > /sys/bus/i2c/drivers/da7219/bind
```

The `avs_da7219` card re-registered by itself. Three seconds later:

- `SYSTEM_ACTIVE` = 0x01, `ACCDET_CONFIG_1` = 0xc9, `ACCDET_STATUS_A` = 0x0b
  (jack inserted).
- `da7219-aad` interrupt count went from 0 to 2.
- `Headphone Jack` control reads `on`.
- The 440 Hz tone was audible in the headphones.

Mixer controls return to driver defaults on rebind, so they were saved with
`alsactl store` before and restored after.

`SRM failed to lock` is still logged at stream start in this healthy state, so
that message on its own does not indicate the fault. In the broken state the
PLL never locks at all; in the healthy state it locks shortly after the
driver's wait gives up.

## Analysis (from `sound/soc/codecs/da7219.c`, v6.18)

- `DA7219_SYSTEM_ACTIVE` is only written in `da7219_probe()`, during the soft
  reset sequence, with the cache bypassed. The cache is then re-initialised, so
  it holds the default 0x00 for this register permanently.
- `da7219_resume()` does only this:
  ```c
  snd_soc_component_force_bias_level(component, SND_SOC_BIAS_STANDBY);
  if (!da7219->wakeup_source)
          da7219_aad_resume(component);
  ```
  There is no `regcache_mark_dirty()` / `regcache_sync()` and no rewrite of
  `SYSTEM_ACTIVE`. The STANDBY transition writes only `REFERENCES.BIAS_EN`.
- `da7219_suspend()` likewise does not put the regmap into cache-only mode or
  mark it dirty.
- If the codec loses its supply or is reset while the system is in S3, it comes
  back with `SYSTEM_ACTIVE = 0` and default registers, and nothing in the
  resume path recovers it. Even a plain `regcache_sync()` would not be enough,
  because the cached value of `SYSTEM_ACTIVE` is 0.
- On ACPI systems the driver has no real regulators ("supply VDD not found,
  using dummy regulator"), so it cannot know the rail was cut.

A fix probably needs `da7219_resume()` to detect a reset chip (for example by
reading `SYSTEM_ACTIVE` with the cache bypassed), set `SYSTEM_ACTIVE`, mark the
cache dirty and sync it, and then re-run the AAD setup.

One detail not explained: `da7219_aad_resume()` does write `ACCDET_EN` through
regmap, yet the chip held the reset value 0xd6 in `ACCDET_CONFIG_1`. Either that
write was ignored because the chip was inactive, or it happened before the chip
was reset. This was not investigated further.

## Not yet verified

- That S3 is the trigger. The fault was found on a system that had already
  suspended six times; the state right after a cold boot was not captured.
  `SRM failed to lock` was also logged 3 s after boot, which, as noted above,
  does not prove anything either way.
- Whether `s2idle` avoids the problem.
- Whether hibernate has the same effect.
- Whether the codec rail is really switched off in S3 on this board, or the
  chip is reset some other way (firmware, GPIO).

Suggested check, each step followed by
`sudo i2cget -f -y 3 0x1a 0xfd` and `sudo i2cget -f -y 3 0x1a 0xc6`:

1. Cold boot. Expect 0x01 and 0xc1 or 0xc9.
2. `systemctl suspend`, wake. If the theory holds: 0x00 and 0xd6.
3. Rebind the driver. Expect the values from step 1 again.

## Workaround

Re-probe the codec after every resume, keeping mixer state. As a
`/etc/systemd/system-sleep/` hook:

```bash
#!/bin/bash
[ "$1" = "post" ] || exit 0
DEV=i2c-DLGS7219:00
DRV=/sys/bus/i2c/drivers/da7219
ST=/run/da7219-mixer.state
[ -e "$DRV/$DEV" ] || exit 0
alsactl -f "$ST" store DA7219 2>/dev/null
echo "$DEV" > "$DRV/unbind"
sleep 1
echo "$DEV" > "$DRV/bind"
for i in $(seq 50); do grep -q DA7219 /proc/asound/cards && break; sleep 0.2; done
sleep 1
[ -s "$ST" ] && alsactl -f "$ST" restore DA7219 2>/dev/null
exit 0
```

The unbind/bind/restore sequence was run by hand once and worked. It has not
yet been installed or tested as a sleep hook.

## Other things seen in the log

These may be unrelated, but the maintainers may want them:

- At codec probe: `da7219 i2c-DLGS7219:00: Invalid jack detect rate` and
  `Invalid VDDIO voltage` (dummy regulators, so the IO level falls back to the
  2.5 V to 3.6 V range).
- `snd_soc_avs 0000:00:1f.3: Endpoint format configuration not found.` logged
  24 times at boot and in bursts later, apparently when PipeWire probes PCM
  formats that have no NHLT blob. The headset PCM only offers S16_LE.
- The ALSA UCM `HiFi` profiles for these AVS cards did not work on this kernel,
  so the cards run in PipeWire "Pro Audio" profiles. Those have no jack-aware
  ports, so the default output does not switch automatically on plug-in even
  when jack detection works.

## Where to report

- Mailing list: `linux-sound@vger.kernel.org` (ALSA/ASoC). Run
  `scripts/get_maintainer.pl -f sound/soc/codecs/da7219.c` in a kernel tree for
  the current codec maintainers, and add the Intel AVS maintainers from
  `sound/soc/intel/avs/` since the board is an AVS platform.
- Or `bugzilla.kernel.org`, product "Drivers", component "Sound(ALSA)".
- Useful attachment: output of `alsa-info.sh --no-upload`.
- Related projects that carry Chromebook audio fixes: the chrultrabook
  `chromebook-linux-audio` project and MrChromebox firmware, in case the codec
  rail behaviour in S3 is a firmware decision.

## How the dumps were taken

```bash
# cache view
sudo cat /sys/kernel/debug/regmap/i2c-DLGS7219:00/registers
# chip view
sudo i2cget -f -y 3 0x1a 0xfd
# jack state and interrupt count
amixer -c DA7219 cget iface=CARD,name='Headphone Jack'
grep da7219 /proc/interrupts
# test tone
speaker-test -D hw:DA7219,0 -c 2 -r 48000 -F S16_LE -t sine -f 440 -l 1
```
