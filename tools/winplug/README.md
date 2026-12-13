# winplug settings (Windows VM USB passthrough)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: found on the GPD by the full audit; not in the repo before. -->

**Kind:** settings for a third-party tool. winplug gives Omarchy's Windows VM container the whole USB bus while the
VM runs. The bar page for it is in [kingof9x.omawin](../../plugins/kingof9x.omawin/).

- Upstream: <https://github.com/mechanicsunlocked/winplug>, installed from commit
  `77fbcf8e9f478eb84154b777c3d7a4fec37d9f43` (a reviewed copy with its uninstaller is in `~/.local/share/winplug-src`).
- `winplugd.service` → `/etc/systemd/system/`: written by winplug's `system/install.sh`.
- `winplug.conf` → `/etc/winplug/`: the GPD's settings.

## Install

Install winplug from upstream with its `system/install.sh` (needs root), then compare its `/etc/winplug/winplug.conf` with
this one. Check with `winplug doctor`.

## Hardware-specific

**Yes.** `usb_bus = xhci.0` is the GPD's USB controller, and `user = kingof9x` is the user name. On other hardware,
find the bus with `winplug doctor` and change both. On the GPD, never give the VM `258a:000c` (the built-in
keyboard).
