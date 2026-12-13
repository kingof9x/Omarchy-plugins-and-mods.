# Claude Critter (patched copy)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: upstream was deleted, so the patch alone could not be
applied. The whole patched folder is kept in plugin/. -->

**Kind:** full copy of a third-party plugin, with local changes. Upstream
(<https://github.com/airtzro/claude-critter>) **was deleted** in December 2026, so this repo keeps the whole plugin.

- Author: airtzro. Licence: GPL-3.0, see [plugin/LICENSE](plugin/LICENSE). Every change is published here under
  the same licence.
- Base: upstream commit `05355fac8daa689b4676488fb9edfb001c864f0d` (Claude Critter 3.2.0).
- [plugin/](plugin/): the patched plugin as it is on the GPD, without `.git`. Includes `install-hooks.sh`, which
  adds the critter's hooks to `~/.claude/settings.json`.
- [local.patch](local.patch): only the changes from `05355fa`, to read what is different.
- On the machine: `~/.config/omarchy/plugins/airtzro.claude-critter/`

## Install

```bash
cp -r plugins/airtzro.claude-critter/plugin ~/.config/omarchy/plugins/airtzro.claude-critter
~/.config/omarchy/plugins/airtzro.claude-critter/install-hooks.sh   # adds the Claude Code hooks
omarchy restart shell
```

Then put `airtzro.claude-critter` on the bar (the GPD has it at the end of the left side). Check that the patch is
in: `omarchy-shell claude-waiting ping` prints `ok`.

Do not run `omarchy plugin update airtzro.claude-critter`: there is no upstream any more.
The GPD's copy still has a `.git` folder from the old clone; [tools/plugin-mods](../../tools/plugin-mods/) keeps the
patch up to date from it.

## Works with

The critter is the centre of the Claude Code touch tools. See
[INTERACTIONS.md](../../INTERACTIONS.md#1-claude-code-on-the-touchscreen).

- [claude-terminal-touch](../../claude-code/claude-terminal-touch/) sends hidden question cards to it.
- [Claude Pulse patch](../io.github.iammhador.claude-pulse/): a click opens the Pulse panel under the critter.
- [kingof9x.claude-waiting](../kingof9x.claude-waiting/) answers the same IPC target. **Turn on only one of the two.**
- `cursor-fx.sh` (in the patch) uses `cursor-fx` from the Afterburn theme extras.

## What the patch changes

Help mode for claude-terminal-touch (2026-12-09). When a question card is hidden
it calls `omarchy-shell claude-waiting show <card shell.qml>`; the critter then
runs back to its bed and jumps there waving, with a "!" and an "I need your help!"
comic bubble drawn on the bar over the other widgets, tail pointing at the critter
(2026-12-09; it used to be a small window under the bar). The bubble goes to the
critter's right unless that side is more covered by other bar widgets (every item
with a `moduleName`, the critter's own slot excluded) or runs off the bar, so it
switches sides as the critter walks.
Questions wait in a line, oldest first (2026-12-09): `omarchy-shell claude-waiting
policy|wait|opened|done` (keyed by the hook run's pid, `list` shows the line), and
the bubble shows how many wait. Tapping it opens the oldest
(`qs ipc --pid <card pid> call claudeTouch restore`); answering an open question
opens the next. Right-click menu "Enable queue" (saved as `queue` in settings.json)
makes every question wait here instead of popping up. Older cards still use
`show <card>` / `hide`. Any other click opens the Claude
Pulse panel right under the critter (`omarchy-shell claude-pulse openAt <x> <width>`,
from the Pulse patch below); without Pulse it focuses Claude Code as upstream does.

Also in this patch:
- On battery (UPower.onBattery; Hyprland's animation switch is not seen by the
  shell until a config reload) it walks back to its bed and stays there, but
  keeps animating in place (blinks, looks about, waves, hops, taps away,
  spinner). Sub-agent critters and the code trail are hidden then. Plugging
  in lets it roam again. (2026-12-09)
- Right-click the bed for a menu (2026-12-09), saved in
  ~/.local/state/claude-critter/settings.json:
  - "Clawd animations": roam the bar or stay on the bed, overriding the power
    default until the next plug or unplug (not saved).
  - "Follow theme colour" (themeColor, default on): body and mat in the theme's
    accent, live on a theme change; off is Claude orange #D97757.
  - "Ghostty cursor FX": cursor-fx off, or back to the last effect (`cursor-fx
    toggle`; else Afterburn's CURSOR_FX) through the new `cursor-fx.sh`.
    Afterburn's watcher still switches it at the next power-profile change.
- If its bed is inside the bar's left section (upstream assumes the right), it
  roams the open bar to the right of its bed, up to the centre widgets, instead
  of having no room at all.
- Finds the bar's centre group on Omarchy 4.6 (its CenterSections lost the
  `boxStart` property the critter looked for), so it stops at the clock and
  its portals work again.
- Waiting and sent back (2026-12-10): it shows "waiting" (no "done" hop) while
  a question card is open on screen, not only while one is hidden. And
  claude-hook.sh starts a small detached watcher on Stop: if another Stop hook
  sends Claude back to work (a "Stop hook feedback:" entry in the transcript),
  it sets "thinking". The watcher ends at the next event, at session end, or
  after a day.
- A soft drop shadow (QtQuick.Effects MultiEffect), so it reads as walking
  above the widgets it passes. This replaces the
`kingof9x.claude-waiting` icon widget, which is disabled (both answer the
`claude-waiting` IPC target, so only one may be enabled).

After `omarchy plugin update airtzro.claude-critter` the patch is gone. Re-apply:

    cd ~/.config/omarchy/plugins/airtzro.claude-critter
    git apply ~/.config/omarchy/plugin-patches/airtzro.claude-critter.patch

If it no longer applies, re-enable the plain icon instead:
`omarchy plugin enable kingof9x.claude-waiting --section right`.

