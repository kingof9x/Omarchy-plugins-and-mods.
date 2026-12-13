# Claude Terminal Touch switch

<!-- 2026-12-12, Claude Code session, asked by kingof9x: added so the GPD bar can be rebuilt from this repo. -->

**Kind:** own. A service plugin with no bar widget: the on/off switch for
[claude-terminal-touch](../../claude-code/claude-terminal-touch/) (Claude Code's questions and approvals as big
touch cards). Disable the plugin and Claude asks in the terminal again.

Install: copy this folder to `~/.config/omarchy/plugins/`, run `omarchy restart shell`, and add
`{"id": "kingof9x.claude-touch"}` to `plugins` in `~/.config/omarchy/shell.json` (or enable it in the bar settings).
Needs the claude-terminal-touch Claude Code plugin. Not hardware-specific.
