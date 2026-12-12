#!/bin/bash
# Write ONLY the BIOS region with nynex-logo-hwid.rom (current firmware + CBFS
# hwid entry), verify by reading it back. On a failed write, restore the backup.
set -uo pipefail
D=/home/kingof9x/Documents/firmware-backup
NEW="$D/nynex-logo-hwid.rom"
OLD="$D/pre-hwid-2026-12-12.rom"
EXPECT=3348485301d7710a48713800bc3220845e480dac5f246a907f500e4a9249e19f
EXPECT_OLD=1be900a23ffe9e24467f2487518a83a6df5fb6a7862103d5af14efd0dcdef78c
OWNER=kingof9x

[[ $(sha256sum "$NEW" | cut -d' ' -f1) == "$EXPECT" ]] || { echo "=== IMAGE CHECKSUM MISMATCH - STOP"; exit 1; }
[[ $(sha256sum "$OLD" | cut -d' ' -f1) == "$EXPECT_OLD" ]] || { echo "=== BACKUP CHECKSUM MISMATCH - STOP"; exit 1; }

modprobe -r spi_intel_pci spi_intel || { echo "=== COULD NOT UNLOAD SPI DRIVER - STOP"; exit 1; }
trap 'modprobe spi_intel_pci; echo "=== SPI driver reloaded"; chown '"$OWNER:$OWNER"' "$D"/hwid-*.log "$D"/after-hwid-flash.rom 2>/dev/null' EXIT

echo "=== WRITING BIOS REGION"
if flashrom -p internal --ifd -i bios -N -w "$NEW" >"$D/hwid-flash.log" 2>&1; then
  echo "=== WRITE OK (flashrom verified)"
else
  echo "=== WRITE FAILED - RESTORING BACKUP"; tail -5 "$D/hwid-flash.log"
  flashrom -p internal --ifd -i bios -N -w "$OLD" >"$D/hwid-restore.log" 2>&1 \
    && echo "=== BACKUP RESTORED" || { echo "=== RESTORE FAILED - DO NOT REBOOT OR POWER OFF"; tail -5 "$D/hwid-restore.log"; }
  exit 1
fi

echo "=== READ-BACK CHECK"
flashrom -p internal --ifd -i bios -r "$D/after-hwid-flash.rom" >"$D/hwid-readback.log" 2>&1
if cmp <(tail -c +$((0x200000 + 1)) "$D/after-hwid-flash.rom") <(tail -c +$((0x200000 + 1)) "$NEW"); then
  echo "=== BIOS REGION ON CHIP == nynex-logo-hwid.rom"
else
  echo "=== READ-BACK DIFFERS - DO NOT REBOOT"
fi
