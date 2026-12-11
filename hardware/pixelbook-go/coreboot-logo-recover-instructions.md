# Recovering the Pixelbook Go after a bad coreboot logo flash

How to get a Pixelbook Go (board `ATLAS`) booting again if a self-built coreboot image, such as one with a custom boot logo, fails to boot.

These steps are collected from the MrChromebox documentation (links at the bottom). They have **not** been tried on this machine. Read them before flashing, not after.

> **2026-12-11:** the NYNEX logo was flashed and booted fine, so these steps weren't needed. What was built, how it was
> flashed and where the backups are (`~/Documents/firmware-backup/`) is in [firmware/README.md](firmware/README.md).

## Why this is needed

Changing the coreboot boot logo means building your own MrChromebox UEFI Full ROM and writing it to the flash chip. There is no trial boot and no second firmware slot. If the new image does not boot, the laptop cannot repair itself, and the old firmware has to be written back from a second computer.

## Before you flash

Do all of this while the laptop still boots.

1. **Take a backup of the working firmware.** With MrChromebox's `flashrom` build:

   ```
   sudo ./flashrom -p internal -r backup.rom --ifd -i bios
   ```

   The file should be 16 MB. On a kernel built with strict `/dev/mem` protection this fails with `/dev/mem mmap failed: Operation not permitted` until the machine is booted with `iomem=relaxed`. Remove that option again once you are finished.

2. **Copy `backup.rom` off the laptop** to a USB stick or cloud storage. A backup stored only on the bricked machine is no use.

3. **Get a recovery tool**: a SuzyQable (USB-C debug cable) or a CH341A programmer. See the two routes below for what each needs.

4. **Have a second computer that can run Linux.** The MrChromebox guides use an Ubuntu live USB because its `flashrom` supports the SuzyQable.

5. **If a flash reports an error, do not reboot.** While the machine is still running, the backup can usually be written straight back:

   ```
   sudo ./flashrom -p internal --ifd -i bios -w backup.rom -N
   ```

## Route 1: SuzyQable

The Pixelbook Go has a CR50 security chip, so it supports closed-case debugging (CCD) over a SuzyQable. This is the route to try first because it normally needs no disassembly.

1. On the second computer, boot Linux and install flashrom:

   ```
   sudo apt update
   sudo apt install flashrom
   ```

2. Plug the USB-C end of the SuzyQable into the laptop's debug port (usually the left USB-C port) and the USB-A end into the second computer.

3. Check that the cable is seen:

   ```
   ls /dev/ttyUSB*
   ```

   You should get `ttyUSB0`, `ttyUSB1` and `ttyUSB2`. If not, the cable is in the wrong port or upside down; flip it or change port.

4. Open CCD:

   ```
   echo "ccd open" | sudo tee -a /dev/ttyUSB0 > /dev/null
   ```

5. Copy `backup.rom` to the second computer and write it back:

   ```
   sudo flashrom -p raiden_debug_spi:target=AP -w backup.rom --ifd -i bios -N
   ```

   This usually takes 3 to 5 minutes. The first minute can show no progress.

6. Unplug the cable and power the laptop on. The first boot can take up to 90 seconds.

### If CCD will not open

Step 4 works cleanly only if CCD was "factory reset" (`ccd reset factory`) at some point before the brick. If it was not, the docs say that on CR50 devices disconnecting the battery "often" lets it proceed:

1. Unplug external power.
2. Remove the bottom cover and disconnect the internal battery.
3. Repeat steps 2 to 5 above.
4. Reconnect the battery afterwards.

### If the flash still fails

The docs give an extra sequence for boards where the normal flash does not work:

1. Open the EC console: `sudo minicom -D /dev/ttyUSB2`
2. Run `apshutdown`, wait 5 seconds, then `gpioset en_S5_rails 1`. The exact name may differ; `gpioget` lists them.
3. Flash with:

   ```
   sudo flashrom -p raiden_debug_spi:target=AP,custom_rst=True -w backup.rom --ifd -i bios -N
   ```

## Route 2: CH341A programmer

Use this if the SuzyQable route is not possible. It means opening the laptop and connecting to the flash chip directly.

What you need:

- A CH341A programmer.
- A way to connect to the chip. Most Kaby Lake boards use a WSON-8 chip, which cannot be clipped and needs a WSON-8 probe.
- Possibly a 1.8 V adapter. flashrom identifies the chip in this machine as a GigaDevice `GD25Q128`, which should be a 3.3 V part, but the docs do not confirm the voltage for Atlas. Check the part number printed on the chip before applying power.

Steps:

1. Unplug external power, remove the bottom cover and disconnect the internal battery.
2. Find the SPI flash chip. On many devices it is on the top side of the mainboard, which means removing the board. Do not touch the EC chip (marked `W25X40`).
3. Attach the probe with pin 1 lined up with the dot on the chip.
4. Check that the chip is detected:

   ```
   sudo flashrom -p ch341a_spi
   ```

5. Write the backup:

   ```
   sudo flashrom -p ch341a_spi -w backup.rom --ifd -i bios -N
   ```

6. Verify it:

   ```
   sudo flashrom -p ch341a_spi -v backup.rom --ifd -i bios
   ```

7. Reconnect the battery, reassemble and power on.

## If you have no backup

MrChromebox's `download-fullrom.sh atlas` fetches a stock UEFI Full ROM for the board. It does not contain this machine's serial data (VPD) or hardware ID, so those have to be injected with `cbfstool` before flashing. The unbricking pages describe how. A backup avoids all of this.

## Lowering the risk in the first place

- Keep the working firmware's hardware-initialisation stages and swap only the UEFI payload, which is the stage that holds the logo. A self-built ROM differs from the official one in every compiled stage, not only the logo.
- The UEFI payload is not board-specific, so it can be booted in QEMU to confirm it starts and shows the new logo before anything is flashed. This does not prove it behaves the same on the real hardware.
- Flash on AC power.
- Do not resume from hibernation across a firmware flash. Do a full reboot.

## Sources

- [Unbricking with a SuzyQable](https://docs.mrchromebox.tech/docs/support/unbricking/unbrick-suzyq.html)
- [Unbricking with a CH341A](https://docs.mrchromebox.tech/docs/support/unbricking/unbrick-ch341a.html)
- [Disabling firmware write protect](https://docs.mrchromebox.tech/docs/firmware/wp/disabling.html)
- [Manual flashing](https://docs.mrchromebox.tech/docs/firmware/manual-flashing.html)
- [Compiling custom firmware](https://docs.mrchromebox.tech/docs/support/compiling.html)
- [Supported devices](https://docs.mrchromebox.tech/docs/supported-devices.html)
