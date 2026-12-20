#!/bin/bash
# Stop hook: Claude may not end a turn while a tracked repo has uncommitted
# changes, so every system change ends up in git and in Change History.
# Changes git can't see (packages, /usr/local, /var/lib, VM disks) still
# have to be logged by hand in ~/.agents/system-changes.md.

input=$(cat)
repos=(
  "$HOME/.config"
  /etc
  "$HOME/.agents"
  "$HOME/.claude"
  "$HOME/.claude/projects/-home-kingof9x-Work/memory"
)

# Expected change: skip it, and do not ask the user about it.
# The cursor-fx line in ~/.config/ghostty/config changes when the power
# source changes. Claude made the power function that runs `cursor-fx toggle`.
# On battery it turns the cursor animation off; on mains power it turns the
# animation on again. So this is Claude's own change, and it changes often.
# The hook skips ghostty/config when the diff changes only that line.
# (Added 2026-12-10 by a Claude Code session, requested by kingof9x.)
cursor_fx_only() {
  local d
  d=$(git -C "$1" -c safe.directory="$1" diff -U0 -- ghostty/config 2>/dev/null |
    grep -E '^[-+]' | grep -vE '^(\+\+\+|---) ')
  [ -n "$d" ] && ! grep -qvE '^[-+](config-file = cursor-effects/|# cursor-fx-last = )' <<<"$d"
}

dirty=()
# 2026-12-19, Claude Code session, asked by kingof9x: the hook and the Change History widget
# used different rules, so the hook blocked on changes the widget did not show (a Claude Code
# settings switch, edits inside a plugin submodule that its patch file already logs). Now the
# hook asks change-ledger.py, so both use the same rules. The ledger also commits a settings
# switch Claude Code wrote by itself, so that change is logged and can be undone.
# The plain git check below stays as a fallback if the ledger is gone or fails.
ledger="$HOME/.config/omarchy/plugins/kingof9x.git-history/change-ledger.py"
if [ -f "$ledger" ] && out=$(python3 -I "$ledger" pending 2>/dev/null); then
  while IFS=$'\t' read -r r n; do
    [ -n "$r" ] && dirty+=("$r ($n file(s))")
  done <<<"$out"
else
  for r in "${repos[@]}"; do
    [ -d "$r/.git" ] || continue
    # Also skip ~/.config/omarchy/shell.json: the Omarchy shell rewrites it when
    # you change a setting from the bar, so it is often dirty without Claude.
    # Claude must still commit its own shell.json changes (rule 1 in CLAUDE.md).
    # (Added 2026-12-10 by a Claude Code session, requested by kingof9x.)
    n=$(git -C "$r" -c safe.directory="$r" status --porcelain 2>/dev/null |
      if [ "$r" = "$HOME/.config" ]; then
        grep -v ' omarchy/shell\.json$' |
          if cursor_fx_only "$r"; then grep -v ' ghostty/config$'; else cat; fi
      else cat; fi |
      wc -l)
    [ "$n" -gt 0 ] && dirty+=("$r ($n file(s))")
  done
fi
[ ${#dirty[@]} -eq 0 ] && exit 0

list=$(printf '%s, ' "${dirty[@]}"); list=${list%, }

# Already sent back once this turn: don't loop, tell the user instead.
if [ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false')" = "true" ]; then
  jq -n --arg l "$list" '{systemMessage: ("Still uncommitted: " + $l)}'
  exit 0
fi

# 2026-12-10, Claude Code session, asked by kingof9x: the message follows the new rule 1
# (one task = one undo): commit only your own files, with the Task line, never `git add -A`.
jq -n --arg l "$list" '{decision: "block", reason: ("Uncommitted changes in: " + $l + ". Commit only the files you changed (git add <paths>, never git add -A; as root for /etc), with a message saying what changed and why, and the last line \"Task: <tag>\" (rule 1). Never commit secrets. Track changes git cannot hold with `tasks track`, and end with `tasks finish <tag>`. If a change is not yours, leave it uncommitted and tell the user.")}'
