# kingof9x.omawin: Omawin plus a USB page

Copy of [Omawin](https://github.com/diogochaves/omawin) 0.6.0 (commit
`1115ec1`, MIT) with a USB passthrough page, added 2026-12-07. Renamed from
`chaves.omawin` (every occurrence, including the IPC target and the key
binding line `omarchy-shell kingof9x.omawin primary`) so updates to the
original can't overwrite it. The original is not installed.

## What was added

- `HelperLink.qml`: copied unchanged from
  [winplug](https://github.com/mechanicsunlocked/winplug) `77fbcf8` (MIT).
- `Panel.qml`:
  - Top-level USB state: a `HelperLink` to `/run/winplug/winplug.sock`,
    `usbDevices`, `usbVm`, `usbToggle()` (sends `attach` / `detach` with a
    validated `vvvv:pppp` key), status texts.
  - `usbHidden`: `258a:000c`, the built-in HAILUCK keyboard and touchpad, is
    never listed, so it can't be sent to Windows by accident.
  - A full-width **USB devices** button on the live card (any state but
    not-installed), showing how many devices are in Windows.
  - A `usb` face: "In Windows" and "On this machine" lists; tap to move a
    device. Shows a warning when the helper isn't answering, when Windows
    was started before winplug added USB access, or when a request failed.
  - `usb` added to the IPC `face` list, the title and the meta line.

## What it depends on

winplug's root half, installed 2026-12-07 from a reviewed copy kept at
`~/.local/share/winplug-src` (commit `77fbcf8`):

- `winplugd.service` (root), `/usr/local/bin/winplug`,
  `/usr/local/lib/winplug/`, `/etc/winplug/winplug.conf` (autostart off).
- It adds a `/dev/bus/usb` bind mount and a `c 189:* rmw` cgroup rule to
  `/var/lib/omarchy/windows/docker-compose.yml`, re-adding them every 10 s.
- Security cost, accepted on install: while Windows runs, its container can
  reach every USB device (not just assigned ones), and any program of this
  user can start or stop the VM, or assign a device, without a password.
- Check it with `winplug doctor`. Remove it with
  `sudo ~/.local/share/winplug-src/system/uninstall.sh`, which also removes
  the compose lines.

## Updating

This copy does not follow Omawin or winplug updates. To take a new Omawin,
diff upstream against `1115ec1`, apply it here, and keep the blocks marked
`kingof9x` in `Panel.qml`. To update winplug's root half, review the new
version, then run its `system/install.sh` again as root.
