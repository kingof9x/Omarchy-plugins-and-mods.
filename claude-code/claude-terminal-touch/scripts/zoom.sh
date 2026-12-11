#!/usr/bin/env bash
# claude-terminal-touch: zoom the terminal running Claude Code in or out.
#   zoom.sh in   - called when Claude shows a question or approval
#   zoom.sh out  - called once you've answered (no-op if not zoomed)
# Never prints to stdout and always exits 0, so it can't affect Claude.
exec >/dev/null 2>&1
cat >/dev/null            # drain the hook's JSON input
MODE="${1:-}"
STEPS="${CLAUDE_TOUCH_STEPS:-4}"              # zoom steps (Hyprland / keyboard-shortcut method)
KITTY_PT="${CLAUDE_TOUCH_KITTY_POINTS:-8}"    # points added in kitty
STATE_DIR="${XDG_RUNTIME_DIR:-/tmp}/claude-terminal-touch"
mkdir -p "$STATE_DIR"
[ "${CLAUDE_TOUCH:-1}" = "0" ] && exit 0

# --- which terminal window is this? ---------------------------------------
method="" key=""
if [ -n "${KITTY_WINDOW_ID:-}" ] && command -v kitty >/dev/null && kitty @ ls >/dev/null 2>&1; then
  method=kitty; key="kitty-${KITTY_WINDOW_ID}"
elif [ -n "${ALACRITTY_WINDOW_ID:-}" ] && command -v alacritty >/dev/null; then
  method=alacritty; key="alacritty-${ALACRITTY_WINDOW_ID}"
elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null; then
  # Find the Hyprland window that owns this process (walk up the parent PIDs).
  pids=" " p=$$
  while [ -n "$p" ] && [ "$p" -gt 1 ]; do
    pids+="$p "
    p=$(awk '{print $4}' "/proc/$p/stat" 2>/dev/null)
  done
  addr=$(hyprctl clients -j | tr -d '\n' | grep -o '"address": *"0x[0-9a-f]*"[^}]*"pid": *[0-9]*' |
         sed -E 's/.*"address": *"(0x[0-9a-f]+)".*"pid": *([0-9]+)/\2 \1/' |
         while read -r pid a; do case "$pids" in *" $pid "*) echo "$a"; break;; esac; done)
  [ -n "$addr" ] && { method=hypr; key="hypr-${addr}"; }
fi
[ -z "$method" ] && exit 0
flag="$STATE_DIR/$key"

# Kitty's zoom shortcut is Ctrl+Shift+= ; most others use Ctrl+=.
hypr_keys() {
  local cls; cls=$(hyprctl clients -j | tr -d '\n' | grep -o "\"address\": *\"$addr\"[^}]*\"class\": *\"[^\"]*\"" | sed -E 's/.*"class": *"([^"]*)"/\1/')
  if [[ "$cls" == *kitty* ]]; then ZIN="CTRL SHIFT, equal"; ZOUT="CTRL SHIFT, BackSpace"; else ZIN="CTRL, equal"; ZOUT="CTRL, 0"; fi
}

case "$MODE" in
  in)
    [ -e "$flag" ] && exit 0
    case "$method" in
      kitty) kitty @ set-font-size -- "+$KITTY_PT" ;;
      alacritty)
        base=$(grep -A5 '^\[font\]' "${XDG_CONFIG_HOME:-$HOME/.config}/alacritty/alacritty.toml" 2>/dev/null |
               grep -m1 -E '^size *=' | grep -oE '[0-9]+(\.[0-9]+)?')
        size="${CLAUDE_TOUCH_ALACRITTY_SIZE:-$(awk -v b="${base:-11}" 'BEGIN{printf "%d", b*2}')}"
        alacritty msg config -w "$ALACRITTY_WINDOW_ID" "font.size=$size" ;;
      hypr) hypr_keys; for _ in $(seq "$STEPS"); do hyprctl dispatch sendshortcut "$ZIN, address:$addr"; done ;;
    esac
    touch "$flag" ;;
  out)
    [ -e "$flag" ] || exit 0
    case "$method" in
      kitty) kitty @ set-font-size -- "-$KITTY_PT" ;;
      alacritty) alacritty msg config -w "$ALACRITTY_WINDOW_ID" --reset ;;
      hypr) hypr_keys; hyprctl dispatch sendshortcut "$ZOUT, address:$addr" ;;
    esac
    rm -f "$flag" ;;
esac
exit 0
