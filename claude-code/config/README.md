# Claude Code settings (`~/.claude/`)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: Claude Code's own settings were not in the repo. -->

Claude Code's hand-made settings on the GPD Pocket 4, copied by the sync from `~/.claude/` (and `~/.agents/` for the
rules). These are the same files that `~/.claude/.gitignore` lets into the local `~/.claude` git repo.

**This repo is public.** On 2026-12-12 the files were checked for tokens, API keys, passwords, email addresses and
secret env values: there were none (`settings.json` has no `env` block, and no status-line command with a key). The
sync scans every changed file again and stops if one turns up. Never add `.credentials.json`, `history.jsonl`,
`projects/`, `sessions/`, `settings.local.json`, `plugins/` caches or `security/` here.

| File | Goes in | What it is |
|---|---|---|
| `settings.json` | `~/.claude/settings.json` | Hooks (below), `enabledPlugins`, `extraKnownMarketplaces`, `theme = auto`, push notifications on. No permissions, status line, output style or env are set |
| `hooks/herdr-agent-state.sh` | `~/.claude/hooks/` | Written by **herdr** (`herdr` integration, version 11): tells herdr's panes what Claude is doing. Reinstalled by herdr, so you can also let herdr write it |
| `hooks/uncommitted-changes.sh` | `~/.claude/hooks/` | Own (Stop hook): Claude may not end a turn while `~/.config`, `/etc`, `~/.agents`, `~/.claude` or the memory repo has uncommitted changes |
| `CLAUDE.md` | `~/.agents/AGENTS.md`, linked as `~/.claude/CLAUDE.md` | The rules every coding agent reads on this machine: what the computer is, and the task / undo, root and secrets rules |
| `claude-code.md` | `~/.claude/claude-code.md` | Rules for Claude Code only (imported by `CLAUDE.md` with an `@` line): Simplified Technical English, and every question through the question tool so the touchscreen shows it as buttons. **Touch-friendly** |

## Hooks in `settings.json`

| Event | Command | Needs |
|---|---|---|
| SessionStart | `herdr-agent-state.sh session` | herdr |
| every event (SessionStart, UserPromptSubmit, Pre/PostToolUse, Notification, Stop, Subagent…, SessionEnd) | `~/.config/omarchy/plugins/airtzro.claude-critter/claude-hook.sh <event>` | [Claude Critter](../../plugins/airtzro.claude-critter/) (its `install-hooks.sh` adds these lines) |
| Stop | `uncommitted-changes.sh` | the git repos above |
| UserPromptSubmit, PreToolUse (Edit/Write/Bash), Stop, StopFailure, SessionEnd | `python3 -I ~/.config/omarchy/plugins/kingof9x.git-history/change-ledger.py hook` | [Change History](../../plugins/kingof9x.git-history/) (tells Claude's changes from yours) |

Paths are written as `/home/kingof9x/…`. On another machine with another user name, change them to your home folder.

## Plugins and marketplaces

`enabledPlugins`: claude-terminal-touch (this repo, marketplace `kingof9x-claude-terminal-touch` = the local folder
`~/Work/claude-terminal-touch`), and from Anthropic's plugin directory: frontend-design, superpowers,
code-review-anthropics, code-simplifier, github, claude-md-management, security-guidance. `files-touched` comes from
the GitHub marketplace `Plagemes/claude-mods`. Claude Code installs enabled plugins by itself at the next start; the
github plugin then needs a GitHub sign-in.

## Not copied, and why

- `~/.claude/themes/omarchy.json`: written by Omarchy (`omarchy-theme-set-claude`) on every theme change.
- `~/.claude/skills/`: only links: the Omarchy skills (`/usr/share/omarchy/default/agents/skills/`), Superwhisper's
  (`/opt/superwhisper/…`), cua-driver's (`~/.cua-driver/…`), and `synced/` from claude.ai. They come back with their
  packages. There are no own skills, agents, commands, output styles, `keybindings.json`, status-line script or
  dev-mods on this machine.
- The `tasks` tool that `CLAUDE.md` rule 1 uses (`~/.agents/bin/tasks`): in use on the GPD Pocket 4, not copied
  into this repo yet. On other machines, remove or ignore rule 1 until it is.

## Install

```bash
mkdir -p ~/.claude/hooks ~/.agents
cp claude-code/config/settings.json claude-code/config/claude-code.md ~/.claude/
cp claude-code/config/hooks/*.sh ~/.claude/hooks/ && chmod +x ~/.claude/hooks/*.sh
cp claude-code/config/CLAUDE.md ~/.agents/AGENTS.md && ln -sf ~/.agents/AGENTS.md ~/.claude/CLAUDE.md
```

Merge `settings.json` by hand if you already have one. `CLAUDE.md` describes the GPD Pocket 4: on other hardware,
rewrite its "This computer" and "Hardware" parts.

## Hardware-specific

`CLAUDE.md` (the GPD's hardware, services and paths): yes. Everything else: no.
