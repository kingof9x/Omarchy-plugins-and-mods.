#!/bin/sh
# FocalTech 2808:0752 gets stuck after hibernation resume ("invalid context
# state"); a fresh fprintd can't recover it. Reconnecting it in software makes the
# kernel set it up from scratch. Called by fingerprint-sleep-hook after resume;
# run by hand (as root) if the reader is stuck: stop fprintd first.
for d in /sys/bus/usb/devices/*; do
  [ "$(cat "$d/idVendor" 2>/dev/null)" = 2808 ] || continue
  [ "$(cat "$d/idProduct" 2>/dev/null)" = 0752 ] || continue
  echo 0 > "$d/authorized"; sleep 0.5; echo 1 > "$d/authorized"
  # Wait (up to 5 s) until the kernel has configured it again.
  i=0
  while [ $i -lt 50 ] && [ -z "$(cat "$d/bConfigurationValue" 2>/dev/null)" ]; do
    sleep 0.1; i=$((i+1))
  done
  sleep 0.3
done
exit 0
