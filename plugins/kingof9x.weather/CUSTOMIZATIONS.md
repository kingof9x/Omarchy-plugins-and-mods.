# kingof9x.weather: changes from Omarchy's built-in

Clone of Omarchy's built-in `omarchy.weather` bar widget, made 2026-12-09 on
Omarchy 4.6.0 with `omarchy plugin clone omarchy.weather`. It replaces the
built-in on the bar. The weather location is in
`~/.local/state/omarchy/settings/weather.json`, shared with the built-in.

## What changed (only `BarWidget.qml`, the bar icon; the panel is untouched)

The weather glyphs (Weather Icons, U+E3xx) in OpenDyslexicM Nerd Font Mono draw
smaller and higher than their measured ink, each by a different amount, so on
the bigger bar the icon was small and sat high (the moon worst: ~16 px vs 21).

- The stock `BarIconButton` keeps the slot, taps and panel; its own glyph is
  made invisible (`foreground: "transparent"`).
- An `OpticalGlyph` on top draws the same glyph with a per-glyph size factor
  and a downward shift as a fraction of `Style.bar.iconSize` (table
  `glyphFix`), measured with `omarchy agent look plugin` against the globe.
  Glyphs not in the table get no correction. A different font needs new values.

The exact change is `customizations/changes.patch`, a diff from the pristine
clone (git commit `9c476aa` in `~/.config`).

## After an Omarchy update

The hook `~/.config/omarchy/hooks/post-update.d/20-reapply-plugin-customizations`
runs `customizations/reapply.sh`: a no-op while Omarchy's
`shell/plugins/panels/weather` is unchanged (fingerprint in
`customizations/base.sha256`); otherwise it rebuilds this clone from the new
built-in and re-applies the patch, or sends a critical notification if it no
longer fits. Run it any time with `customizations/reapply.sh --force`.

## Going back to the built-in

```bash
omarchy plugin remove kingof9x.weather
omarchy plugin enable omarchy.weather
omarchy bar put omarchy.weather --section centerEnd
```
