#!/bin/bash
# Phase 2 (root): write ONLY the BIOS region with nynex-logo.rom, verify by
# reading it back. On a failed write, restore the fresh backup at once.
set -uo pipefail
D=/home/kingof9x/Documents/firmware-backup
NEW="$D/nynex-logo.rom"
OLD="$D/pre-logo-2026-12-11.rom"
EXPECT=02af817a5cf2a926982694d8d74f4b79590e0d26c5e98c43ab79071fe506d6ee
OWNER=kingof9x

[[ $(sha256sum "$NEW" | cut -d' ' -f1) == "$EXPECT" ]] || { echo "=== IMAGE CHECKSUM MISMATCH - STOP"; exit 1; }
[[ -s $OLD ]] || { echo "=== NO BACKUP - STOP"; exit 1; }

modprobe -r spi_intel_pci spi_intel || { echo "=== COULD NOT UNLOAD SPI DRIVER - STOP"; exit 1; }
trap 'modprobe spi_intel_pci; echo "=== SPI driver reloaded"; chown '"$OWNER:$OWNER"' "$D"/*.log "$D"/after-flash.rom 2>/dev/null' EXIT

echo "=== WRITING BIOS REGION"
if flashrom -p internal --ifd -i bios -N -w "$NEW" >"$D/flash.log" 2>&1; then
  echo "=== WRITE OK (flashrom verified)"
else
  echo "=== WRITE FAILED - RESTORING BACKUP"; tail -5 "$D/flash.log"
  flashrom -p internal --ifd -i bios -N -w "$OLD" >"$D/restore.log" 2>&1 \
    && echo "=== BACKUP RESTORED" || { echo "=== RESTORE FAILED - DO NOT REBOOT OR POWER OFF"; tail -5 "$D/restore.log"; }
  exit 1
fi

echo "=== READ-BACK CHECK"
flashrom -p internal --ifd -i bios -r "$D/after-flash.rom" >"$D/readback.log" 2>&1
if cmp <(tail -c +$((0x200000 + 1)) "$D/after-flash.rom") <(tail -c +$((0x200000 + 1)) "$NEW"); then
  echo "=== BIOS REGION ON CHIP == nynex-logo.rom"
else
  echo "=== READ-BACK DIFFERS - DO NOT REBOOT"
fi
