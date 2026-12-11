# Pixelbook Go firmware: NYNEX boot logo (flashed 2026-12-11)

This is a record of the firmware change made to the Pixelbook Go (board `ATLAS`) on 2026-12-11. The stock MrChromebox
boot logo was replaced with the NYNEX logo. Nothing else in the firmware was changed.

If the laptop ever fails to boot after a firmware flash, use
[coreboot-logo-recover-instructions.md](../coreboot-logo-recover-instructions.md).

## Result

| | |
|---|---|
| Firmware before | `MrChromebox-2609.3` (UEFI Full ROM) |
| Firmware now | `MrChromebox-2609.3-dirty`. `-dirty` means the build has an uncommitted change, which here is only the logo. |
| Check it | `cat /sys/class/dmi/id/bios_version` |
| Flash result | flashrom reported `VERIFIED`. The BIOS region read back from the chip matched `nynex-logo.rom` byte for byte. |
| Boot | Rebooted fine and shows the NYNEX logo. |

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

A first read attempt, without unloading the driver, failed on the locked ME region, which is how the driver problem was
found. That script isn't kept.

Other details:

- flashrom: `1.8.0-1` from the Arch `extra` repo (`pacman -S flashrom`). It was installed for this flash.
- Flash chip: flashrom reports GigaDevice `GD25B128B/GD25Q128B` (16 MB) on an "Intel Kaby Lake Y" chipset. flashrom lists the chipset as "untested", but read, write and verify all
  worked.
- `iomem=relaxed` was added to the kernel command line on 2026-11-16 so flashrom could reach the chip. See
  [Leftover](#leftover-iomemrelaxed) below.

## Backups (on the laptop, not in this repo)

All in `~/Documents/firmware-backup/`. They aren't in the repo because each is 16 MB and holds this laptop's serial number
and hardware ID. Copy them somewhere off the laptop as well.

| File | sha256 | What it is |
|---|---|---|
| `pre-logo-2026-12-11.rom` | `119473981e8d64eafd7789c8c636e0b8e460c19259c4df19af2fd541e99b5a47` | **Rollback image.** BIOS region read just before the flash (stock MrChromebox-2609.3). |
| `pre-logo-check.rom` | same as above | Second read, used to confirm the first. |
| `nynex-logo.rom` | `02af817a5cf2a926982694d8d74f4b79590e0d26c5e98c43ab79071fe506d6ee` | The image that was flashed. |
| `after-flash.rom` | `4bd4b633866601d1d6c4a93b38939bd1191aed0aa54d22f9fbb2d89b1d69f37b` | Read back after flashing. Its BIOS region matches `nynex-logo.rom`. (The whole file differs because the locked regions read back differently.) |
| `backup.rom` | `239e1ce2c3ec096d6bf98b14064bb646dafc0f4025287629a3a8176fa7b4396b` | Older full backup from 2026-11-16. |
| `vpd.bin`, `hwid.txt` | | Factory data and hardware ID, saved 2026-11-16. |
| `flash.log`, `read1.log`, `read2.log`, `readback.log`, `wp-status.txt` | | flashrom output from the flash. |

### Rolling back to the stock logo

While the laptop still boots, use the same steps as above with the backup:

```bash
sudo modprobe -r spi_intel_pci spi_intel
sudo flashrom -p internal --ifd -i bios -N -w ~/Documents/firmware-backup/pre-logo-2026-12-11.rom
sudo modprobe spi_intel_pci
```

If it doesn't boot, follow [coreboot-logo-recover-instructions.md](../coreboot-logo-recover-instructions.md).

## Leftover: `iomem=relaxed`

`/etc/limine-entry-tool.d/zz-nynex-iomem-TEMPORARY.conf` was created on 2026-11-16 so flashrom could reach the chip:

```
# TEMPORARY: lets flashrom read/write the firmware chip. Remove after flashing, then run limine-mkinitcpio.
KERNEL_CMDLINE[default]+=" iomem=relaxed"
```

On 2026-12-11, after the flash, it was **still there** and `iomem=relaxed` was still on the kernel command line. It loosens
the kernel's protection of hardware memory and is only needed for flashing. To remove it:

```bash
sudo rm /etc/limine-entry-tool.d/zz-nynex-iomem-TEMPORARY.conf
sudo limine-mkinitcpio
# after a reboot, this should print nothing:
grep -o iomem=relaxed /proc/cmdline
```

Put the file back before any future flash.

## After an OS reinstall or update

The firmware is on the chip, so reinstalling or updating the OS doesn't change it. Only flashing changes it. Check it with
`cat /sys/class/dmi/id/bios_version`, which should print `MrChromebox-2609.3-dirty`.
