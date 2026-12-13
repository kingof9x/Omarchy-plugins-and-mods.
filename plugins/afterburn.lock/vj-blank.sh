#!/bin/bash
# 2026-12-11, Claude Code session, asked by kingof9x: the lock's display-off
# step for VJ mode. With "Keep on while locked" on (Display panel; flag
# ~/.local/state/omarchy/toggles/lock-keep-external), only the built-in panel
# (eDP, LVDS, DSI) goes off, so the visuals on external displays keep running.
# Without the flag it does what the lock did before: every display off.

omarchy-brightness-keyboard off

if [[ ! -f $HOME/.local/state/omarchy/toggles/lock-keep-external ]]; then
  exec omarchy-brightness-display off
fi

omarchy-shell -q battery screen off >/dev/null 2>&1 &
hyprctl monitors -j | jq -r '.[] | select(.name | test("^(eDP|LVDS|DSI)-")) | .name' | while read -r monitor; do
  hyprctl dispatch "hl.dsp.dpms({ action = \"disable\", monitor = \"$monitor\" })" >/dev/null 2>&1
done
