# kingof9x.notifications: changes from Omarchy's built-in

This is a clone of Omarchy's built-in `omarchy.notifications` plugin, made
2026-12-07 on Omarchy 4.6.0 (plugin version 2.0.0) with
`omarchy plugin clone omarchy.notifications`. The clone replaces the built-in,
so the built-in is disabled while this folder exists.

## Why

On the GPD Pocket 4's touchscreen the notification close mark (✕) was hard to
use: it only appeared on mouse hover, which a finger tap never produces, and it
was a small target.

## What changed (only `Toast.qml`)

1. The ✕ is always shown, not only on hover.
2. The time stamp and the ✕ sit side by side instead of crossfading in the
   same spot, so the time stays visible.
3. The ✕ is larger: `Style.font.body * 2.2` instead of `Style.font.caption * 1.44`, laid out at the time stamp's height so the row (and card) does not grow.
4. Its tap area reaches `Style.space(16)` past the mark on every side
   (was 3), without making the card bigger.
5. `rightSideReserved` is always true, so every card keeps room for the ✕
   (new cards with no time yet used to leave none).

The exact change is `customizations/changes.patch`, a diff from the
pristine clone (git commit `7906bcb` in `~/.config`).

## After an Omarchy update

The clone does not get Omarchy's updates to notifications by itself. The hook
`~/.config/omarchy/hooks/post-update.d/20-reapply-plugin-customizations` runs
`customizations/reapply.sh` after every `omarchy update`. It:

1. Compares the built-in plugin with the fingerprint in
   `customizations/base.sha256`. Unchanged: it does nothing.
2. Changed: commits the current clone, copies the new built-in (undoing the
   old changes), keeps this clone's id and name, and re-applies the patch.
3. Patch applies: swaps the new copy in, backs the old one up to
   `~/.local/state/omarchy-clone-backups/`, commits to `~/.config`,
   restarts the shell and shows a notification.
4. Patch fails: keeps the old copy running and shows a critical notification
   "Notification touch fix needs redoing". Redo the five changes above by
   hand in the new `Toast.qml` (or ask Claude to), then save a new patch and
   fingerprint.

Run it by hand any time with `customizations/reapply.sh --force`.

## Going back to the built-in

If Omarchy adds a touch-friendly close button (requested upstream), or to
undo this:

```bash
omarchy plugin remove kingof9x.notifications
omarchy plugin enable omarchy.notifications
```

The hook `20-reapply-plugin-customizations` is shared with the
`kingof9x.power` clone; delete it only once no clone needs it.
