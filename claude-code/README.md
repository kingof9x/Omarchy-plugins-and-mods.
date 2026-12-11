# Claude Code plugins

- [claude-terminal-touch](claude-terminal-touch/): answer Claude Code's questions and approvals by tapping, on an
  Omarchy touchscreen. Own Claude Code plugin (version 0.28.0). Install steps are in its README.

It works closely with the Claude Critter and Claude Pulse patches. See
[INTERACTIONS.md](../INTERACTIONS.md#1-claude-code-on-the-touchscreen).

Note: `scripts/question-card/Commons` is a link to `/usr/share/omarchy/shell/Commons`, so the card uses Omarchy's
own sizes and colours. If an Omarchy update renames those values, the card may not load; the Omarchy menu still
works as a fallback.
