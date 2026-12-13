# Dictate

**Kind:** own plugin (bar widget). Made 2026-12-08.

A microphone button on the bar for [Superwhisper](https://superwhisper.com).
Tap to start or stop a dictation (`superwhisper record`). The bar never takes keyboard focus, so the text pastes
into the window you were in, for example a Claude Code prompt.

- Red while recording, hourglass while transcribing. Right-click cancels.
- Width (~111 px) and glyph size follow the bar's icon size. It is the same width as the touch dock button
  ([kingof9x.touch-tools](../kingof9x.touch-tools/)), so both are easy to hit with a finger.

Needs: the `superwhisper` command.

## Install

```bash
cp -r <this folder> ~/.config/omarchy/plugins/
omarchy restart shell        # a plugin reload is not always enough
```
Then put it on the bar from the bar's plugin settings (or `omarchy bar`).
