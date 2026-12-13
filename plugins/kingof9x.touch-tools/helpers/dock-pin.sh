#!/usr/bin/env bash
# Pin or unpin the Omarchy app dock together with the Touch Tools touch dock.
#
# 2026-12-11, Claude Code session, asked by kingof9x: when the touch dock is
# pinned, the app dock must stay out and windows must not go under it.
#
# The stock dock never reserves screen space (its exclusiveZone is 0), and a
# reserved zone or monitor reserved_area pushes the dock in too. So this script
# makes the window gap (general:gaps_out) larger on the dock's edge, live with
# "hyprctl eval". Tiled windows move; the dock stays at the edge.
#
# Usage: dock-pin.sh on <side> <band>   pin: dock "always", gap + band on <side>
#        dock-pin.sh reapply <side> <band>  after a Hyprland reload reset the gap
#        dock-pin.sh off                restore the saved visibility and gap
#
# The saved values are in $XDG_STATE_HOME/touch-tools/, so "off" also cleans up
# after a shell restart that happened while pinned.

set -u
PATH=/usr/bin:/bin:/usr/share/omarchy/bin:$PATH

state="${XDG_STATE_HOME:-$HOME/.local/state}/touch-tools"
vis_file="$state/dock-visibility"
gap_file="$state/gaps-out"
shell_json="$HOME/.config/omarchy/shell.json"

current_gaps() {
  hyprctl getoption -j general:gaps_out | jq -r '.css'
}

set_gaps() { # top right bottom left
  hyprctl eval "hl.config({ general = { gaps_out = { top = $1, right = $2, bottom = $3, left = $4 } } })" >/dev/null
}

apply_gaps() { # side band, from the saved gap
  local side=$1 band=$2 t r b l
  read -r t r b l < "$gap_file" || return 1
  r=${r:-$t}; b=${b:-$t}; l=${l:-$r}
  case $side in
    top) t=$((t + band)) ;;
    right) r=$((r + band)) ;;
    left) l=$((l + band)) ;;
    *) b=$((b + band)) ;;
  esac
  set_gaps "$t" "$r" "$b" "$l"
}

valid_args() {
  [[ ${1:-} =~ ^(top|bottom|left|right)$ && ${2:-} =~ ^[0-9]+$ ]]
}

case ${1:-} in
  on)
    valid_args "${2:-}" "${3:-}" || exit 2
    mkdir -p "$state"
    if [[ ! -f $vis_file ]]; then
      vis=$(omarchy-dock visibility) || exit 1
      # A dock that is turned off stays off: nothing to pin.
      [[ $vis == off ]] && exit 0
      current_gaps > "$gap_file" || exit 1
      # Save the value as written in shell.json: "" when it has none (the default).
      jq -r '.dock.visibility // ""' "$shell_json" > "$vis_file" || exit 1
    fi
    [[ $(omarchy-dock visibility) == always ]] || omarchy-dock visibility always >/dev/null
    apply_gaps "$2" "$3"
    ;;
  reapply)
    valid_args "${2:-}" "${3:-}" || exit 2
    [[ -f $vis_file ]] || exit 0
    # A reload put the configured gap back: save it as the new base.
    current_gaps > "$gap_file"
    apply_gaps "$2" "$3"
    ;;
  off)
    [[ -f $vis_file ]] || exit 0
    if [[ -f $gap_file ]]; then
      read -r t r b l < "$gap_file"
      r=${r:-$t}; b=${b:-$t}; l=${l:-$r}
      set_gaps "$t" "$r" "$b" "$l"
    fi
    vis=$(cat "$vis_file")
    if [[ $vis =~ ^(always|first-app|hidden)$ ]]; then
      omarchy-dock visibility "$vis" >/dev/null
    elif [[ -z $vis ]]; then
      # shell.json had no visibility: remove the key again, so the file is as before.
      omarchy-dock visibility first-app >/dev/null
      tmp=$(mktemp "$shell_json.XXXXXX") &&
        jq -S 'del(.dock.visibility)' "$shell_json" > "$tmp" &&
        mv -f "$tmp" "$shell_json" || rm -f "$tmp"
    fi
    rm -f "$vis_file" "$gap_file"
    ;;
  *)
    echo "usage: dock-pin.sh on|reapply <side> <band> | off" >&2
    exit 2
    ;;
esac
