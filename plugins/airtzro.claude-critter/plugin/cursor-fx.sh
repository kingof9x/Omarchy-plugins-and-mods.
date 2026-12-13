#!/bin/sh
# kingof9x: Ghostty cursor effects for the critter's right-click menu.
#   cursor-fx.sh state   prints the active effect, "off", or "missing" (no cursor-fx)
#   cursor-fx.sh on      back to the last effect used (else Afterburn's CURSOR_FX, else embers)
#   cursor-fx.sh off     plain cursor
# Afterburn's watcher turns the effect off when the power-saver profile starts and back
# on when it ends; it only acts on a change, so a choice made here lasts until then.
command -v cursor-fx >/dev/null 2>&1 || { echo missing; exit 0; }

conf=${XDG_CONFIG_HOME:-$HOME/.config}/ghostty/config
[ -e "$conf" ] || conf=$conf.ghostty

case $1 in
  state)
    v=$(sed -nE 's/^[[:space:]]*config-file[[:space:]]*=[[:space:]]*\??"?\??cursor-effects\/([^."/]+)\.conf.*$/\1/p' \
        "$conf" 2>/dev/null | tail -n1)
    echo "${v:-off}" ;;
  on)
    [ "$("$0" state)" = off ] || exit 0
    # Back to the last effect you used; Afterburn's CURSOR_FX (else embers) if there is none.
    cursor-fx toggle >/dev/null 2>&1 && [ "$("$0" state)" != off ] && exit 0
    fx=$(afterburn get CURSOR_FX 2>/dev/null)
    case $fx in ''|off|*[!a-z]*) fx=embers ;; esac
    exec cursor-fx "$fx" >/dev/null 2>&1 ;;
  off)
    exec cursor-fx off >/dev/null 2>&1 ;;
  *) echo "usage: cursor-fx.sh state|on|off" >&2; exit 2 ;;
esac
