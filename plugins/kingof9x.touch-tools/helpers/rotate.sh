#!/bin/bash
# Touch Tools (GPD; was Tomb Stone): turn the screen and the touchscreen together.
#   rotate.sh OUTPUT TRANSFORM      TRANSFORM is Hyprland's 0-3 (quarter turns)
#
# The screen goes through Omarchy's own `omarchy hyprland monitor rotate`, which
# also saves it for the next login. The touchscreen is set live, and its value is
# saved in ~/.local/state/kingof9x.touch-tools/touch-transform, which
# ~/.config/hypr/input.lua reads so a Hyprland reload keeps it.
set -euo pipefail

output=${1:-}
transform=${2:-}
[[ $output =~ ^[A-Za-z0-9._-]+$ ]] || { echo "bad output" >&2; exit 2; }
[[ $transform =~ ^[0-3]$ ]] || { echo "bad transform" >&2; exit 2; }

omarchy-hyprland-monitor-rotate --monitor "$output" $((transform * 90)) >/dev/null
hyprctl eval "hl.config({ input = { touchdevice = { transform = $transform } } })" >/dev/null

state="${XDG_STATE_HOME:-$HOME/.local/state}/kingof9x.touch-tools"
mkdir -p "$state"
tmp=$(mktemp "$state/.touch-transform.XXXXXX")
printf '%s\n' "$transform" >"$tmp"
mv -f "$tmp" "$state/touch-transform"
