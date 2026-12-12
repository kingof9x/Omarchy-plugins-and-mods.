#!/bin/bash
# Read-only on the firmware chip: release the kernel SPI driver, read only the
# BIOS region twice, compare, then load the driver again. Writes nothing to flash.
set -uo pipefail
OUT=/home/kingof9x/Documents/firmware-backup
OWNER=kingof9x
A="$OUT/pre-hwid-2026-12-12.rom"
B=/tmp/claude-1000/s/866859954490/scratchpad/fw2/pre-hwid-check.rom

modprobe -r spi_intel_pci spi_intel || { echo "=== COULD NOT UNLOAD SPI DRIVER - STOP"; exit 1; }
trap 'modprobe spi_intel_pci; echo "=== SPI driver reloaded"; chown '"$OWNER:$OWNER"' "$A" "$B" "$OUT"/hwid-read*.log 2>/dev/null' EXIT

ok=1
flashrom -p internal --ifd -i bios -r "$A" >"$OUT/hwid-read1.log" 2>&1 || ok=0
flashrom -p internal --ifd -i bios -r "$B" >"$OUT/hwid-read2.log" 2>&1 || ok=0
tail -3 "$OUT/hwid-read1.log"
if [[ $ok == 1 ]] && cmp "$A" "$B"; then
  echo "=== READS OK AND IDENTICAL"
else
  echo "=== READ FAILED OR DIFFERS - STOP"
fi
