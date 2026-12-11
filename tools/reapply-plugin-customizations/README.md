# Re-apply plugin customizations after an update

**Kind:** own Omarchy hook (`post-update`).

After `omarchy update`, runs `customizations/reapply.sh` in every plugin folder that has one. Today that is
[kingof9x.power](../../plugins/kingof9x.power/), [kingof9x.weather](../../plugins/kingof9x.weather/) and
[kingof9x.notifications](../../plugins/kingof9x.notifications/). Each script rebuilds its clone from Omarchy's new
built-in and applies its saved patch again; it does nothing when the built-in did not change.

[kingof9x.monitor](../../plugins/kingof9x.monitor/) has no `customizations/` folder yet, so updates don't reach it.

## Install

```bash
install -Dm755 20-reapply-plugin-customizations ~/.config/omarchy/hooks/post-update.d/
```
