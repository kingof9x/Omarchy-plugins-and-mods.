# Claude Pulse: local patch

**Kind:** patch to a third-party plugin. The plugin itself is not in this repo.

- Upstream: <https://github.com/iammhador/omarchy-claude-pulse>
- Patch made against commit `206713b` (Claude Pulse 1.5.0).
- On the machine: `~/.config/omarchy/plugins/io.github.iammhador.claude-pulse/`

## Install

```bash
omarchy plugin add https://github.com/iammhador/omarchy-claude-pulse.git
cd ~/.config/omarchy/plugins/io.github.iammhador.claude-pulse
git checkout 206713b
git apply /path/to/this/folder/local.patch
omarchy restart shell
```

After `omarchy plugin update io.github.iammhador.claude-pulse`, apply the patch again.

## Works with

- [Claude Critter patch](../airtzro.claude-critter/): a click on the critter calls
  `omarchy-shell claude-pulse openAt <x> <width>`, which this patch adds, so the panel opens under the critter.
  Without Pulse, the critter falls back to focusing Claude Code.

## What the patch changes

Adds `openAt(x, width)` to Pulse's IPC target `claude-pulse` (2026-12-09): it opens
the panel under that spot on the bar (bar-window coordinates) instead of under
Pulse's own icon, and goes back to its own icon when the panel closes. Calling it
again while open there closes it. The critter uses it on click.

Right-click on Pulse's icon opens a small menu (2026-12-09) instead of jumping
straight to a waiting session: "Follow system theme" (switches the widget's
`colorScheme` setting between `theme` and `claude` with `omarchy bar set`, so it
lands in shell.json), "Go to waiting session" (only while one waits) and
"Open Claude Pulse".

Theme mode is built from the theme's accent (2026-12-09, `Model.accentPalette`):
gauges run from the accent to the theme's red as a limit fills, and charts,
project and model colours and alert cards use tints and shades of the accent,
instead of the theme's ANSI colours (a bright green or purple on an orange theme).

Session row buttons on the Live tab (2026-12-10, asked by kingof9x):
- "New Claude Code session" (plus icon, first) opens a terminal running `claude`
  in that session's folder. It replaces "New session here", which opened the
  prompt launcher (still on the header's + and the `n` key).
- "End session" (X icon, second) sends SIGTERM to the session's claude process,
  only if `/proc/<pid>/comm` says claude. The first click arms it (red, "Click
  again to end"); a second click within 3 s ends it. A session stays listed
  while its process runs, even after you tell Claude it is done.
- Row button hints show under the button, not above it: on the top row the
  list cut them off under the tabs.
- Background jobs (2026-12-10): "End session" on a job row (kind "bg") runs
  `claude stop <job id>`, because the Claude daemon keeps a job alive after
  SIGTERM. The helper now passes `jobId` with each session.
- "Background jobs" list: on hover, "Resume in new session" (`claude --resume`
  in a new terminal) and "Dismiss job" (two clicks; `claude stop` then
  `claude rm`, which keeps the conversation). If `claude rm` refuses, an
  alert card shows its message.
- Hints are fully opaque, and the row's first line is drawn over the lines
  below it, so text under a hint no longer shows through.
- Job rows too (2026-12-10): the hovered job row and its first line are drawn
  on top, so its hints are not covered. A job's description wraps onto more
  lines instead of being cut off, and the helper passes up to 600 characters
  of it (was 160).

After `omarchy plugin update io.github.iammhador.claude-pulse`, re-apply:

    cd ~/.config/omarchy/plugins/io.github.iammhador.claude-pulse
    git apply ~/.config/omarchy/plugin-patches/io.github.iammhador.claude-pulse.patch

Without it the critter's click shows nothing (Pulse answers "Function not found").
Plugin edits often need `omarchy restart shell` to load.
