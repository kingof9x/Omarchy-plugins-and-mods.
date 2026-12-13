#!/bin/bash
# Claude Code hook -> mood file for the claude-critter bar widget.
#
# Called as `claude-hook.sh <HookEvent>` with the hook's JSON on stdin. Each
# session gets one file in $XDG_RUNTIME_DIR/claude-critter/ holding a single
# word: idle, thinking, typing, reading, running, working, waiting or done.
# The bar widget reads them all and shows the busiest one.
#
# Each running subagent gets its own file, <session>.sub.<agent_id>, holding
# one line: `sub <agent_id> <colour> <mood>`. The widget shows one small
# critter per line, in that colour. The colour is the one Claude Code itself
# gives the agent (the `color:` of its agent definition), so the critter on
# the bar matches the agent in the terminal. Agents Claude Code leaves
# uncoloured (general-purpose, and built-ins such as Explore and Plan) get a
# colour no other running subagent has.

event="${1:-}"
dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/claude-critter"
# Parse the hook JSON once, straight from stdin, keeping only the few small
# fields used below. PostToolUse payloads carry the whole tool output, so the
# raw JSON is never held in a shell variable, and input past 8 MiB is dropped
# (jq then fails to parse it and the event is skipped: harmless, the next
# event sets the mood again). One field per line, newlines flattened.
mapfile -t f < <({ head -c 8388608; cat >/dev/null; } | jq -r '
  [.session_id, .agent_id, .agent_type, .tool_name, .cwd,
   .notification_type, ((.message // "") | tostring | test("[Pp]ermission")),
   .transcript_path]
  | map((. // "") | tostring | gsub("[\r\n]"; " ")) | .[]' 2>/dev/null)
sid=${f[0]-} aid=${f[1]-} atype=${f[2]-} tool=${f[3]-} cwd=${f[4]-}
ntype=${f[5]-} asks_permission=${f[6]-} transcript=${f[7]-}

[[ $sid =~ ^[A-Za-z0-9_-]{1,128}$ ]] || exit 0

mkdir -p "$dir" && chmod 700 "$dir" || exit 0
file="$dir/$sid"

# The Claude Code process running this session (the nearest `claude`
# ancestor). The widget is awake only while one of these is alive: Claude
# Code's always-on daemon and spare processes are also called `claude`, so
# a plain pgrep would keep the critter awake forever.
if [[ $event != SessionEnd ]]; then
  p=$PPID
  while [[ $p =~ ^[0-9]+$ && $p -gt 1 ]]; do
    if [[ $(cat /proc/$p/comm 2>/dev/null) == claude ]]; then
      [[ $(cat "$file.pid" 2>/dev/null) == "$p" ]] || printf '%s\n' "$p" >"$file.pid"
      break
    fi
    # PPid from status: in stat the name may contain spaces ("tmux: server").
    p=$(awk '/^PPid:/ { print $2; exit }' /proc/$p/status 2>/dev/null)
  done
fi

# Set when the event comes from inside a subagent.
[[ $aid =~ ^[A-Za-z0-9_-]{1,128}$ ]] || aid=""

colours=(red blue green yellow purple orange pink cyan)
# For uncoloured agents. No orange: that is the main critter's own colour.
spare=(blue green purple pink cyan yellow red)

# The `color:` from the agent's definition: project agents (from the cwd up),
# then user agents, then plugin agents (type `plugin:name`).
agent_colour() {
  local type=$1 cwd=$2 name d f c
  [[ $type =~ ^[A-Za-z0-9_.:-]{1,128}$ ]] || return
  name=${type##*:}
  local dirs=()
  if [[ $type == *:* ]]; then
    local plugin=${type%%:*}
    dirs+=("$HOME"/.claude/plugins/marketplaces/*/plugins/"$plugin"/agents
           "$HOME"/.claude/plugins/marketplaces/*/"$plugin"/agents)
  else
    d=$cwd
    while [[ -n $d && $d != / && $d != "$HOME" ]]; do
      dirs+=("$d/.claude/agents")
      d=$(dirname "$d")
    done
    dirs+=("$HOME/.claude/agents")
  fi
  for d in "${dirs[@]}"; do
    [[ -d $d ]] || continue
    f=$(grep -rlsE -m1 --include='*.md' "^name:[[:space:]]*[\"']?${name//./\\.}[\"']?[[:space:]]*$" "$d" | head -n1)
    [[ -z $f && -f $d/$name.md ]] && f=$d/$name.md
    [[ -n $f ]] || continue
    c=$(awk 'NR==1 && $0 != "---" { exit } NR>1 && $0 == "---" { exit }
             /^color:/ { sub(/^color:[ \t]*/, ""); gsub(/["'\'' \t\r]/, ""); print; exit }' "$f")
    [[ " ${colours[*]} " == *" $c "* ]] && echo "$c"
    return
  done
}

# A colour for a new subagent: its own, else one no sibling is wearing.
pick_colour() {
  local c used
  c=$(agent_colour "$atype" "$cwd")
  [[ -n $c ]] && { echo "$c"; return; }
  used=$(cat "$file".sub.* 2>/dev/null | awk '{ print $3 }')
  for c in "${spare[@]}"; do
    grep -qx "$c" <<<"$used" || { echo "$c"; return; }
  done
  echo "${spare[$(( $(cksum <<<"$aid" | cut -d' ' -f1) % ${#spare[@]} ))]}"
}

# Write a subagent's line, keeping the colour it already has.
sub_mood() {
  local sub="$file.sub.$aid" colour="" _a _b _c
  exec 9>"$dir/.lock"; flock -w 2 9
  [[ -f $sub ]] && read -r _a _b colour _c <"$sub"
  [[ -n $colour && " ${colours[*]} " == *" $colour "* ]] || colour=$(pick_colour)
  printf 'sub %s %s %s\n' "$aid" "$colour" "$1" >"$sub.tmp" && mv -f "$sub.tmp" "$sub"
}

if [[ -n $aid ]]; then
  case "$event" in
    SubagentStart | UserPromptSubmit | PostToolUse | PostToolUseFailure) sub_mood thinking ;;
    PreToolUse)
      case "$tool" in
        Read | Grep | Glob | WebFetch | WebSearch | ToolSearch) sub_mood reading ;;
        Bash | Monitor) sub_mood running ;;
        SubagentHandback) ;;
        *) sub_mood working ;;   # writing code too: subagents never write on the bar
      esac
      ;;
    SubagentStop) rm -f "$file.sub.$aid" ;;
    Notification) aid="" ;;      # a permission prompt still wakes the main critter
  esac
  [[ -n $aid ]] && exit 0
fi

case "$event" in
  SessionStart)
    find "$dir" -maxdepth 1 -type f -mmin +720 -delete 2>/dev/null
    state=idle
    ;;
  UserPromptSubmit | PostToolUse | PostToolUseFailure)
    state=thinking
    ;;
  PreToolUse)
    case "$tool" in
      Edit | Write | MultiEdit | NotebookEdit)
        state=typing
        # Writing code lasts longer than the tool call: Claude composes the
        # next edit while "thinking". The widget keeps coding for a while
        # after this stamp.
        printf 'wrote %s\n' "$(date +%s)" >"$file.wrote"
        ;;
      Read | Grep | Glob | WebFetch | WebSearch | ToolSearch) state=reading ;;
      Bash | Monitor) state=running ;;
      AskUserQuestion | ExitPlanMode) state=waiting ;;
      *) state=working ;;
    esac
    ;;
  Notification)
    # Only a prompt that needs the user; the "waiting for your input" nudge
    # after a quiet minute is just idling.
    if [[ $ntype == permission_prompt || $ntype == elicitation_dialog || $asks_permission == true ]]; then
      state=waiting
    else
      exit 0
    fi
    ;;
  Stop) state=done ;;
  StopFailure) state=idle ;;
  SubagentStart | SubagentStop) exit 0 ;;
  SessionEnd)
    rm -f "$file" "$file.pid" "$file.wrote" "$file".sub.*
    exit 0
    ;;
  *) exit 0 ;;
esac

printf '%s\n' "$state" >"$file.tmp" && mv -f "$file.tmp" "$file"

# kingof9x (2026-12-10, a Claude Code session, requested by kingof9x):
# another Stop hook can send Claude back to work (uncommitted changes, or an
# answer from a claude-terminal-touch card). No hook event tells us that, so
# the critter stayed "done" while Claude worked. Claude Code writes a
# "Stop hook feedback:" entry to the transcript at once when that happens.
# A detached watcher looks for it and sets "thinking". It stops when any
# other event replaces this "done" (each write makes a new inode), when the
# session ends, or after a day.
if [[ $event == Stop && -f $transcript ]]; then
  off=$(stat -c %s "$transcript" 2>/dev/null) ino=$(stat -c %i "$file" 2>/dev/null)
  [[ $off =~ ^[0-9]+$ && $ino =~ ^[0-9]+$ ]] && setsid -f bash -c '
    t=$1 off=$2 f=$3 ino=$4
    for ((i = 0; i < 43200; i++)); do
      sleep 2
      [[ $(stat -c %i "$f" 2>/dev/null) == "$ino" ]] || exit 0
      (( $(stat -c %s "$t" 2>/dev/null || echo 0) > off )) || continue
      if tail -c +$((off + 1)) "$t" | grep -q "\"content\":\"Stop hook feedback:"; then
        printf "thinking\n" >"$f.tmp" && mv -f "$f.tmp" "$f"
        exit 0
      fi
    done' _ "$transcript" "$off" "$file" "$ino" </dev/null >/dev/null 2>&1
fi
exit 0
