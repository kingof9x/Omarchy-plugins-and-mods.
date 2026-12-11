# Run AppImages with a double-click

**Kind:** own tool. Made 2026-12-08.

Folio had no app for AppImages. `run-appimage` runs a file only if it has the AppImage magic bytes and is
executable; other programs get a notification and are not run. It starts the AppImage with `uwsm-app`, from the
AppImage's folder.

## Install

```bash
install -Dm755 run-appimage ~/.local/bin/run-appimage
install -Dm644 run-appimage.desktop ~/.local/share/applications/run-appimage.desktop
for t in application/vnd.appimage application/x-iso9660-appimage application/x-pie-executable application/x-executable; do
  xdg-mime default run-appimage.desktop $t
done
update-desktop-database ~/.local/share/applications
```
