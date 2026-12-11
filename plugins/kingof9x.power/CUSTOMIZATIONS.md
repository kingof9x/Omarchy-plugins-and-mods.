# kingof9x.power: changes from Omarchy's built-in

Clone of Omarchy's built-in `omarchy.power` bar widget (battery, power
profile, system stats), made 2026-12-07 on Omarchy 4.6.0 with
`omarchy plugin clone omarchy.power`. It replaces the built-in on the bar.

## What changed (only `Panel.qml`, the bar icon; the panel is untouched)

1. The battery glyph is replaced by a drawn, wide horizontal battery
   (`Style.bar.iconSize * 2.6` by `* 1.25`, with a terminal nub) whose fill
   drains with the charge level.
2. Fill colour by level (Tokyo Night colours): green `#9ece6a` at 30% and
   above, yellow `#e0af68` 20–30%, orange `#ff9e64` 10–20%, red `#f7768e`
   below 10%.
3. A bolt shows inside while charging; right-click (show percentage) puts
   the number inside instead of beside it.
4. The button is a plain `WidgetButton` 48 units wide instead of
   `BarIconButton`. Its `text` is still the battery glyph with
   `labelVisible: false`: an empty text makes bar buttons invisible and
   untappable. Tap still opens the power panel.

The exact change is `customizations/changes.patch`, a diff from the pristine
clone (git commit `942cabf` in `~/.config`).

## After an Omarchy update

Same as the notifications clone: the hook
`~/.config/omarchy/hooks/post-update.d/20-reapply-plugin-customizations`
runs `customizations/reapply.sh`, which does nothing if Omarchy's
`shell/plugins/panels/power` is unchanged (fingerprint in
`customizations/base.sha256`). If it changed, it rebuilds this clone from the
new built-in and re-applies the patch, commits and restarts the shell, or, if
the patch no longer fits, keeps the old copy and sends a critical
notification so the changes above can be redone by hand.
Run it any time with `customizations/reapply.sh --force`.

## Going back to the built-in

```bash
omarchy plugin remove kingof9x.power
omarchy plugin enable omarchy.power
omarchy bar put omarchy.power --section right
```
