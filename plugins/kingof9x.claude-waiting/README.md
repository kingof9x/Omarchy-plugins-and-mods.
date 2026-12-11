# Claude Waiting

**Kind:** own plugin (bar widget). Made 2026-12-09.

Shows a red question icon on the bar while a [claude-terminal-touch](../../claude-code/claude-terminal-touch/)
question card is hidden. Tap it to bring the card back. It has no width when nothing waits.

IPC: `omarchy-shell claude-waiting show <card shell.qml>|hide|ping`.

## Status: turned off, kept as a fallback

The [Claude Critter patch](../airtzro.claude-critter/) now answers the same `claude-waiting` IPC target, with a
waving critter and a speech bubble. **Turn on only one of the two**, or both answer the same calls.
Use this widget if you don't use Claude Critter.

## Install

```bash
cp -r <this folder> ~/.config/omarchy/plugins/
omarchy restart shell        # a plugin reload is not always enough
```
Then put it on the bar from the bar's plugin settings (or `omarchy bar`).
