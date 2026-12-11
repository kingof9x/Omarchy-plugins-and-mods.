# kingof9x.notifications

**Kind:** clone of Omarchy's built-in `omarchy.notifications`, with a small saved patch.

What changed and why: [CUSTOMIZATIONS.md](CUSTOMIZATIONS.md).

## Kept up to date

`customizations/` holds the Omarchy original's checksum (`base.sha256`), the change (`changes.patch`) and
`reapply.sh`. After an Omarchy update, the hook in
[tools/reapply-plugin-customizations](../../tools/reapply-plugin-customizations/) runs `reapply.sh`: if Omarchy
changed its built-in, the clone is rebuilt from the new built-in and the patch is applied again.

## Install

```bash
cp -r <this folder> ~/.config/omarchy/plugins/
omarchy restart shell        # a plugin reload is not always enough
```
Then put it on the bar from the bar's plugin settings (or `omarchy bar`).
