# GitHub Sync

<!-- 2026-12-12, Claude Code session, asked by kingof9x: added so the GPD bar can be rebuilt from this repo. -->

**Kind:** own. Keeps `~/Work/github` in step with your GitHub repos: checks in the background (fetch only), says
quietly when there is new code, and downloads only when you tap.

Needs `github-cli` (`gh`), signed in (`gh auth login`). No token is kept in the plugin. Install: copy this folder
to `~/.config/omarchy/plugins/`, run `omarchy restart shell`, and put it on the bar (the GPD has it at the end of
`centerEnd`). Not hardware-specific.
