# Lock screen toggle

**Kind:** own tool. Made 2026-12-09.

`omarchy-lock-screen-toggle [toggle|on|off|status]` turns automatic locking off and on. Locking by hand still works.

- **Off:** sets `idle.lock` to 0 in `~/.config/omarchy/shell.json` (keeps the old value in
  `~/.local/state/omarchy/lock-screen-idle-seconds`), stops `omarchy-sleep-lock.service` (locks before sleep),
  and makes the flag `~/.local/state/omarchy/toggles/lock-off`.
- **On:** puts both back.
- `kingof9x-lock-toggle.conf` is a drop-in for `omarchy-sleep-lock.service`: it doesn't start at login while the
  flag exists.

## Install

```bash
install -Dm755 omarchy-lock-screen-toggle ~/.local/bin/omarchy-lock-screen-toggle
install -Dm644 kingof9x-lock-toggle.conf ~/.config/systemd/user/omarchy-sleep-lock.service.d/kingof9x-lock-toggle.conf
systemctl --user daemon-reload
```
Menu rows: **System > Disable / Enable Lock Screen**, in [config/shell/omarchy-menu.jsonc](../../config/shell/omarchy-menu.jsonc).

**Update risk:** if Omarchy renames `omarchy-sleep-lock.service`, the toggle no longer covers sleep.
