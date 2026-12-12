# Pixelbook Go firmware: NYNEX boot logo (flashed 2026-12-11, hwid fix 2026-12-12)

This is a record of the firmware changes made to the Pixelbook Go (board `ATLAS`):

- **2026-12-11:** the stock MrChromebox boot logo was replaced with the NYNEX logo.
- **2026-12-12:** the `hwid` entry that the 2026-12-11 image left out was put back. See
  [2026-12-12: hwid entry restored](#2026-12-12-hwid-entry-restored).

Nothing else in the firmware was changed.

If the laptop ever fails to boot after a firmware flash, use
[coreboot-logo-recover-instructions.md](../coreboot-logo-recover-instructions.md).

## Result

| | |
|---|---|
| Firmware before | `MrChromebox-2609.3` (UEFI Full ROM) |
| Firmware now | `MrChromebox-2609.3-dirty`. `-dirty` means the build has an uncommitted change, which here is only the logo. |
| Check it | `cat /sys/class/dmi/id/bios_version` |
| Flash result | Both flashes: flashrom reported `VERIFIED`, and the BIOS region read back from the chip matched the image byte for byte. |
| Boot | 2026-12-11 flash: rebooted fine and shows the NYNEX logo. |
| Image on the chip now | `nynex-logo-hwid.rom` (sha256 `3348485301d7710a48713800bc3220845e480dac5f246a907f500e4a9249e19f`) |

## What was built

| | |
|---|---|
| Source | [mrchromebox/coreboot](https://github.com/mrchromebox/coreboot), commit `b2b0e1669c` ("SL: Use fixed edk2 hash for 2609.3 release") |
| UEFI payload | [mrchromebox/edk2](https://github.com/mrchromebox/edk2), revision `6c14abf865e093452edc775651df61775bf99c9f` |
| Board | `CONFIG_BOARD_GOOGLE_ATLAS=y` (google/poppy, Atlas) |
| Logo setting | `CONFIG_EDK2_BOOTSPLASH_FILE="Documentation/coreboot_logo.bmp"` |
| Only source change | `Documentation/coreboot_logo.bmp` replaced with [coreboot_logo.bmp](coreboot_logo.bmp) |
| Build date | 2026-11-16, in `~/Work/coreboot-nynex` (log in `~/Work/coreboot-nynex-build.log`) |
| Full build settings | [coreboot.config](coreboot.config), a copy of `~/Work/coreboot-nynex/.config` |

The logo is `coreboot_logo.bmp`: a 250 × 200, 24-bit Windows BMP (sha256 `b5ad1736e118f6c4fbbf3791e6d5b2b249228896338681b7f2e8e5cdf6c586a8`).
[coreboot_logo-preview.png](coreboot_logo-preview.png) shows the same image as a PNG. It was made from the theme art in
`~/Work/hack-the-planet-build/nynex-logo/`. The edk2 bootsplash needs an uncompressed BMP; other formats are not shown.

### Rebuilding the same image

```bash
git clone https://github.com/mrchromebox/coreboot.git coreboot-nynex
cd coreboot-nynex
git checkout b2b0e1669c
git submodule update --init --checkout
cp /path/to/this/folder/coreboot_logo.bmp Documentation/coreboot_logo.bmp
cp /path/to/this/folder/coreboot.config .config
make olddefconfig
make crossgcc-i386 CPUS=$(nproc)   # once, builds the toolchain (slow)
make
```

The result is `build/coreboot.rom` (16 MB). MrChromebox's [compiling guide](https://docs.mrchromebox.tech/docs/support/compiling.html)
has the full instructions.

A fresh build has no `hwid` entry. MrChromebox's installer normally adds it; when flashing by hand you add it yourself
(see [How the image was prepared](#how-the-image-was-prepared)).

## How the image was prepared

A fresh build does not contain this laptop's own data. Before flashing, two regions were copied into the new image from a
read of the chip taken the same day (`pre-logo-2026-12-11.rom`):

- `RO_VPD`: the laptop's serial number, hardware ID and other factory data.
- `SMMSTORE`: the UEFI settings (boot entries and similar).

```bash
T=~/Work/coreboot-nynex/build/cbfstool
cp ~/Work/coreboot-nynex/build/coreboot.rom nynex-logo.rom
for r in RO_VPD SMMSTORE; do
  $T pre-logo-2026-12-11.rom read -r $r -f fresh.$r
  $T nynex-logo.rom write -r $r -f fresh.$r
done
# checks done: both regions read back the same, and the layout matches the running firmware
diff <($T nynex-logo.rom layout -w) <($T pre-logo-2026-12-11.rom layout -w)
```

Final image: `nynex-logo.rom`, sha256 `02af817a5cf2a926982694d8d74f4b79590e0d26c5e98c43ab79071fe506d6ee`.

**Missed step:** the stock firmware also has a 26-byte `hwid` file in the `COREBOOT` region holding the board ID
(`ATLAS G8B-A3W-E4L-52H-47V`, the same text as `~/Documents/firmware-backup/hwid.txt`). It wasn't copied into
`nynex-logo.rom`, so the 2026-12-11 firmware ran without it until it was fixed on 2026-12-12. Add it with:

```bash
$T nynex-logo.rom add -r COREBOOT -f ~/Documents/firmware-backup/hwid.txt -n hwid -t raw
```

## How it was flashed

Only the BIOS region (`0x200000`–`0xffffff`) was written. The flash descriptor and the Intel ME region are locked on this
laptop and were not touched. Write protection was already off (`Protection mode: disabled`).

**The step that matters on this laptop:** flashrom 1.8 normally goes through the kernel's `spi_intel` driver (the
"Linux MTD interface"). That path can't see the flash regions and fails on the locked ME region. Unload the driver first,
flash, then load it again:

```bash
sudo modprobe -r spi_intel_pci spi_intel
sudo flashrom -p internal --ifd -i bios -r pre-flash-backup.rom   # backup first, twice, and compare
sudo flashrom -p internal --ifd -i bios -N -w nynex-logo.rom
sudo flashrom -p internal --ifd -i bios -r after-flash.rom        # read back and compare the BIOS region
sudo modprobe spi_intel_pci
```

The scripts that were actually run (as root through `pkexec`) are in [scripts/](scripts/):

| Script | What it does |
|---|---|
| [phase1b-read-bios.sh](scripts/phase1b-read-bios.sh) | Unloads the SPI driver, reads the BIOS region twice and checks the reads match. Writes nothing. |
| [phase2-flash.sh](scripts/phase2-flash.sh) | Checks the image's sha256, writes the BIOS region, reads it back and compares. If the write fails, it puts the backup back straight away. |
| [read-bios.sh](scripts/read-bios.sh) | 2026-12-12 version of the read script, used before the hwid fix. |
| [flash-hwid.sh](scripts/flash-hwid.sh) | 2026-12-12 flash of `nynex-logo-hwid.rom`. It checks both the new image and the backup against their checksums before writing. |

A first read attempt, without unloading the driver, failed on the locked ME region, which is how the driver problem was
found. That script isn't kept.

Other details:

- flashrom: `1.8.0-1` from the Arch `extra` repo (`pacman -S flashrom`). It was installed for this flash.
- Flash chip: flashrom reports GigaDevice `GD25B128B/GD25Q128B` (16 MB) on an "Intel Kaby Lake Y" chipset. flashrom lists the chipset as "untested", but read, write and verify all
  worked.
- `iomem=relaxed` was on the kernel command line for the 2026-12-11 flash. The 2026-12-12 flash worked without it, so it
  isn't needed. See [iomem=relaxed](#iomemrelaxed-removed-2026-12-11) below.

## Backups (on the laptop, not in this repo)

All in `~/Documents/firmware-backup/`. They aren't in the repo because each is 16 MB and holds this laptop's serial number
and hardware ID. Copy them somewhere off the laptop as well.

| File | sha256 | What it is |
|---|---|---|
| `pre-logo-2026-12-11.rom` | `119473981e8d64eafd7789c8c636e0b8e460c19259c4df19af2fd541e99b5a47` | **Rollback to the stock logo.** BIOS region read just before the 2026-12-11 flash (stock MrChromebox-2609.3, has `hwid`). |
| `nynex-logo.rom` | `02af817a5cf2a926982694d8d74f4b79590e0d26c5e98c43ab79071fe506d6ee` | The image flashed on 2026-12-11 (no `hwid`). |
| `after-flash.rom` | `4bd4b633866601d1d6c4a93b38939bd1191aed0aa54d22f9fbb2d89b1d69f37b` | Read back after the 2026-12-11 flash. Its BIOS region matches `nynex-logo.rom`. (The whole file differs because the locked regions read back differently.) |
| `pre-hwid-2026-12-12.rom` | `1be900a23ffe9e24467f2487518a83a6df5fb6a7862103d5af14efd0dcdef78c` | BIOS region read just before the 2026-12-12 flash (NYNEX logo, no `hwid`). Read twice and the reads matched. |
| `nynex-logo-hwid.rom` | `3348485301d7710a48713800bc3220845e480dac5f246a907f500e4a9249e19f` | **The image on the chip now.** Use it to put the current firmware back. |
| `after-hwid-flash.rom` | `3348485301d7710a48713800bc3220845e480dac5f246a907f500e4a9249e19f` | Read back after the 2026-12-12 flash. Identical to `nynex-logo-hwid.rom`. |
| `backup.rom` | `239e1ce2c3ec096d6bf98b14064bb646dafc0f4025287629a3a8176fa7b4396b` | Older full backup from 2026-11-16. |
| `vpd.bin`, `hwid.txt` | | Factory data and hardware ID, saved 2026-11-16. |
| `flash.log`, `read1.log`, `read2.log`, `readback.log`, `wp-status.txt` | | flashrom output from the 2026-12-11 flash. |
| `hwid-read1.log`, `hwid-read2.log`, `hwid-flash.log`, `hwid-readback.log` | | flashrom output from the 2026-12-12 flash. |

`pre-logo-check.rom`, a second read identical to `pre-logo-2026-12-11.rom`, was deleted on 2026-12-12 as a duplicate.

### Rolling back

To put the current NYNEX firmware back, flash `nynex-logo-hwid.rom` the same way. To go back to the stock logo:

While the laptop still boots, use the same steps as above with the backup:

```bash
sudo modprobe -r spi_intel_pci spi_intel
sudo flashrom -p internal --ifd -i bios -N -w ~/Documents/firmware-backup/pre-logo-2026-12-11.rom
sudo modprobe spi_intel_pci
```

If it doesn't boot, follow [coreboot-logo-recover-instructions.md](../coreboot-logo-recover-instructions.md).

## 2026-12-12: hwid entry restored

A check on 2026-12-12 found that the `hwid` file was in both older firmware backups but not on the chip. As far as is
known it's used by MrChromebox's firmware utility to identify the laptop, not by Linux or the boot itself. It was put
back like this:

1. Read the BIOS region twice ([read-bios.sh](scripts/read-bios.sh)) into `pre-hwid-2026-12-12.rom`. The reads matched.
2. Built the new image from that read, so the current UEFI settings (`SMMSTORE`) and memory-training cache
   (`RW_MRC_CACHE`) stayed exactly as they were, and added only the `hwid` file:
   ```bash
   cp pre-hwid-2026-12-12.rom nynex-logo-hwid.rom
   cbfstool nynex-logo-hwid.rom add -r COREBOOT -f hwid.txt -n hwid -t raw
   ```
   Checked: the new image differs from the chip by 65 bytes, all in the new `hwid` entry at `0xcbe00` (the same spot as
   in the Nov 16 image `~/Work/roms/nynex-atlas-ready.rom`). Every other region and the layout were unchanged.
3. Flashed it with [flash-hwid.sh](scripts/flash-hwid.sh): checksum check, write, flashrom `VERIFIED`, read-back matched.
   `cbfstool after-hwid-flash.rom extract -r COREBOOT -n hwid` gives `ATLAS G8B-A3W-E4L-52H-47V`.

The firmware version string is unchanged (`MrChromebox-2609.3-dirty`).

## `iomem=relaxed` (removed 2026-12-11)

`/etc/limine-entry-tool.d/zz-nynex-iomem-TEMPORARY.conf` was created on 2026-11-16 so flashrom could reach the chip:

```
# TEMPORARY: lets flashrom read/write the firmware chip. Remove after flashing, then run limine-mkinitcpio.
KERNEL_CMDLINE[default]+=" iomem=relaxed"
```

It was removed on 2026-12-11 at 12:24, after the logo flash and just before the system update, and `limine-mkinitcpio`
was run to rebuild the boot image. That step is needed because Omarchy boots a unified kernel image (`ENABLE_UKI=yes`):
the kernel command line is built into the image, and the files in `/etc/limine-entry-tool.d/` are only read when it's
rebuilt. Checked on 2026-12-12: `/proc/cmdline` no longer has `iomem=relaxed`.

It isn't needed for flashing. The kernel has `CONFIG_IO_STRICT_DEVMEM=y`, which only blocks memory a driver has claimed,
and unloading `spi_intel_pci` / `spi_intel` releases it. The 2026-12-12 read and flash both worked without it.

## After an OS reinstall or update

The firmware is on the chip, so reinstalling or updating the OS doesn't change it. Only flashing changes it. Check it with
`cat /sys/class/dmi/id/bios_version`, which should print `MrChromebox-2609.3-dirty`.
