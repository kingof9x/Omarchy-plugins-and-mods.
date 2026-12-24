# My Display (with a Screensaver section)

**Kind:** clone of Omarchy's built-in `omarchy.monitor` (display panel), made 2026-12-09 with
`omarchy plugin clone omarchy.monitor`. It replaces the built-in on the bar.

## What changed

A **Screensaver** section at the bottom of the panel:

- On / Off: `omarchy-toggle screensaver-off`
- Colours: Theme / the effect's own: `omarchy-toggle screensaver-theme-colors-off`
- Preview: `bash -lc 'omarchy-launch-screensaver force'`

A `screensavers` list in `Panel.qml` is the place to add other screensavers and a picker later.

The Theme colours switch only does something with the local screensaver build in
[tools/screensaver-theme-colors](../../tools/screensaver-theme-colors/).

## Update risk

The [post-update hook](../../tools/reapply-plugin-customizations/) rebuilds this copy when Omarchy changes its display
panel, from `customizations/changes.patch`. To go back: put `omarchy.monitor` on the bar
in its place and remove this plugin.

## Install

```bash
cp -r <this folder> ~/.config/omarchy/plugins/
omarchy restart shell        # a plugin reload is not always enough
```
Then put it on the bar from the bar's plugin settings (or `omarchy bar`).
