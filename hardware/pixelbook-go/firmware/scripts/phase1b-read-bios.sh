#!/bin/bash
# Phase 1b (root, read-only on the chip): release the kernel SPI driver so
# flashrom can use the chipset directly, read only the BIOS region twice,
# compare, then load the driver again. Writes nothing to flash.
set -uo pipefail
OUT=/home/kingof9x/Documents/firmware-backup
OWNER=kingof9x
rm -f "$OUT"/pre-logo-*.rom
chown "$OWNER:$OWNER" "$OUT/wp-status.txt" 2>/dev/null

modprobe -r spi_intel_pci spi_intel || { echo "=== COULD NOT UNLOAD SPI DRIVER - STOP"; exit 1; }
trap 'modprobe spi_intel_pci; echo "=== SPI driver reloaded"' EXIT

echo "=== WP STATUS (chipset)"
flashrom -p internal --wp-status 2>&1 | grep -iE "protection|range|mode" || true

ok=1
flashrom -p internal --ifd -i bios -r "$OUT/pre-logo-2026-12-11.rom" >"$OUT/read1.log" 2>&1 || ok=0
flashrom -p internal --ifd -i bios -r "$OUT/pre-logo-check.rom"     >"$OUT/read2.log" 2>&1 || ok=0
tail -3 "$OUT/read1.log"
if [[ $ok == 1 ]] && cmp "$OUT/pre-logo-2026-12-11.rom" "$OUT/pre-logo-check.rom"; then
  echo "=== READS OK AND IDENTICAL"
else
  echo "=== READ FAILED OR DIFFERS - STOP"
fi
chown "$OWNER:$OWNER" "$OUT"/pre-logo-*.rom "$OUT"/read*.log 2>/dev/null
