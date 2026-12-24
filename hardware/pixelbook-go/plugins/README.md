# Pixelbook Go: plugins made or changed on this machine

Copied from the Pixelbook Go (NYNEX, Omarchy 4.5.0) on 2026-12-11. Plugins live in
`~/.config/omarchy/plugins/`; run `omarchy restart shell` after installing or patching one.

| Folder | Kind | What it is |
|---|---|---|
| [kingof9x.dock](kingof9x.dock/) | clone (of Omarchy's `omarchy.dock`) | Full copy of the plugin. The exact changes from the built-in are in `kingof9x.dock/customizations/changes.patch` |
| [screensavermanager](screensavermanager/) | patch | `local.patch` for WhiskeyTangoFussell's Screensaver Manager |
| [omaopacity](omaopacity/) | patch + new files | `local.patch` and an `i18n/` folder for Rodrigogbhs's omaopacity |

## kingof9x.dock

Made 2026-11-06 with `omarchy plugin clone omarchy.dock` on Omarchy 4.5, moved to the 4.6.3 dock on 2026-12-24
(loaded in the Omarchy shell, not yet tried on the laptop). Changes (all marked `Customized:` in
the QML):

1. **Shown on every workspace**, not only floating ones. On tiled workspaces it reserves its own strip
   (`exclusiveZone`) so tiled windows stop above it.
2. **Hides under the screensaver**: windows on a special workspace shown on the monitor (Omarchy 4.5 opens the
   screensaver on one) count as fullscreen; it also refreshes on `activespecial`/`openwindow`/`closewindow`.
3. **Works as a clone**: a cloned plugin's scoped shell has no `appLibrary` and no `shellConfig`, so it creates
   its own `AppLibrary` and reads `dock` settings straight from `~/.config/omarchy/shell.json` (watched for
   changes) and Omarchy's default `shell.json`.

Install: copy `kingof9x.dock/` to `~/.config/omarchy/plugins/`, then in
`~/.config/omarchy/shell.json` enable `kingof9x.dock` and disable `omarchy.dock`. Pinned apps stay in the
`dock.pinned` list of `shell.json` (the LED Wine apps add `tessera-remote` and `novalct` there, see
[tools/wine-led-software](../../../tools/wine-led-software/)).

After an Omarchy update that changes the built-in dock, the
[post-update hook](../../../tools/reapply-plugin-customizations/) rebuilds it. The built-in dock has shown on every
workspace since 4.6, so if you don't need the reserved strip, you can go back to `omarchy.dock`.

## screensavermanager (patch)

- Upstream: <https://github.com/WhiskeyTangoFussell/omarchy-plugin-screensavermanager>
- Patch made against commit `61a9279`.

What the patch changes:

1. **Lock screen when dismissed**: a new toggle in the panel, `lock on|off` in `bin/screensaver-manager`,
   and Service.qml watches Hyprland's open/close window events for the `org.omarchy.screensaver` class and asks
   the CLI to lock when the first screensaver window closes.
2. **Own idle monitor**: Omarchy 4.5 no longer gives third-party plugins its idle service, so the plugin's
   takeover never fired. It now arms its own `IdleMonitor` 2 s before Omarchy's screensaver timeout.
3. **Live previews turned off** in the panel (they start the real screensaver and use a lot of CPU).
4. Matching additions to `tests/cli.test.sh`.

```bash
omarchy plugin add https://github.com/WhiskeyTangoFussell/omarchy-plugin-screensavermanager
cd ~/.config/omarchy/plugins/io.github.whiskeytangofussell.screensavermanager
git checkout 61a9279
git apply /path/to/this/folder/screensavermanager/local.patch
omarchy restart shell
```

## omaopacity (patch)

- Upstream: <https://github.com/Rodrigogbhs/omaopacity>
- Patch made against commit `02d06d0`.

The plugin's strings were hard-coded in Portuguese. The patch makes `Panel.qml` load them through
`Commons.Translations` from an `i18n/` folder, and the two new files `i18n/en.json` and `i18n/pt-BR.json`
hold the text. They follow the language picked under **Setup → Language**.

```bash
omarchy plugin add https://github.com/Rodrigogbhs/omaopacity
cd ~/.config/omarchy/plugins/io.github.rodrigogbhs.omaopacity
git checkout 02d06d0
git apply /path/to/this/folder/omaopacity/local.patch
cp -r /path/to/this/folder/omaopacity/i18n .
omarchy restart shell
```

## Installed but not changed

Kept as upstream, listed so the setup can be rebuilt: `banan.bananet`, `erasmus.birdseye` (bound to the
Overview key, see `../config/hyprland/bindings.lua`), `illegalstudio.omarchy-cmdtab`,
`io.github.dicemans.network-scanner`, `io.github.hominluo.ostat-menus`, `io.github.joshuaswarren.somafm`,
`io.github.juancasanueva.plugin-manager`, `io.github.mtolhuys.disk-lens`,
`io.github.rationalseer.multi-account-agent-manager`, `io.github.thisisgm.flea-shelf`, `simulnetdevice`,
`tiertek.tekscan`, `ucmz851.omasecurity`, `vesp.omasnitch`, `workspace-gesture-switcher`.
