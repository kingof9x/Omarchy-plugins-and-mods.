# NYNEX.OS boot, login and shutdown logo

<!-- 2026-12-12, Claude Code session, asked by kingof9x: found on the GPD by the full audit; not in the repo before. -->

**Kind:** own (made 2026-12-12 on the GPD, task `2026-12-12-nynex-boot-logo`). Puts the Hack the Planet NYNEX.OS
logo on Omarchy's boot splash, the greetd login screen and the reboot / shutdown screen, without changing any
package file. Goes with the [hack-the-planet](../../themes/hack-the-planet/) theme. **Needs root.**

| File | Goes in | What it does |
|---|---|---|
| `logo.png`, `Logo.qml`, `shutdown.png` | `/usr/local/share/nynex-splash/` | The logo and the QML that shows it |
| `nynex-splash` | `/etc/initcpio/install/` | mkinitcpio hook: copies `Logo.qml` over Omarchy's splash logo in the initramfs |
| `zz-nynex-splash.conf` | `/etc/mkinitcpio.conf.d/` | Adds the hook to `HOOKS`, after `omarchy-splash` |
| `usr-share-omarchy-default-splash-ui-Logo.qml.mount` | `/etc/systemd/system/` | Read-only bind mount of `Logo.qml` over Omarchy's, for the login screen |
| `nynex-logo-unmount.hook`, `nynex-logo-remount.hook` | `/etc/pacman.d/hooks/` | Take the mount away while pacman updates `omarchy-settings`, put it back after |
| `nynex-shutdown-logo.path`, `nynex-shutdown-logo.service` | `/etc/systemd/system/` | Put `shutdown.png` back each time Omarchy writes its own reboot icon (every theme change) |

## Install

These files are the GPD Pocket 4's own (copied from its `/etc` and `/usr/local` by the 2026-12-12 audit). They work
on any Omarchy 4.6 machine, the Pixelbook Go included:

```bash
sudo tools/nynex-boot-logo/install.sh            # install and rebuild the boot image
sudo tools/nynex-boot-logo/install.sh --check    # what is installed
sudo tools/nynex-boot-logo/install.sh --remove   # undo
```

`./restore --apply --boot-logo` runs the same script at the end. It rebuilds the boot image with
`limine-mkinitcpio` on a Limine machine (the Pixelbook), `omarchy-boot-rebuild` on systemd-boot (the GPD). It adds
only its own mkinitcpio drop-in, so the Pixelbook's `zz-no-kms.conf` splash fix stays. If `omarchy-splash` is not in
`HOOKS`, the hook does nothing and only the login and reboot screens change; `--check` says so.

Not used for this: `themes/hack-the-planet/login-screen/` (Plymouth and SDDM files for Omarchy before 4.6).

By hand, the same steps:

```bash
sudo install -Dm644 -t /usr/local/share/nynex-splash logo.png Logo.qml shutdown.png
sudo install -Dm644 nynex-splash /etc/initcpio/install/nynex-splash
sudo install -Dm644 zz-nynex-splash.conf /etc/mkinitcpio.conf.d/zz-nynex-splash.conf
sudo install -Dm644 -t /etc/systemd/system usr-share-omarchy-default-splash-ui-Logo.qml.mount nynex-shutdown-logo.path nynex-shutdown-logo.service
sudo install -Dm644 -t /etc/pacman.d/hooks nynex-logo-unmount.hook nynex-logo-remount.hook
sudo systemctl enable --now usr-share-omarchy-default-splash-ui-Logo.qml.mount nynex-shutdown-logo.path
omarchy-boot-rebuild
```

Undo: disable the two units, delete the files, run `omarchy-boot-rebuild`, and change the theme once.

**Hardware-specific:** no. It needs Omarchy 4.6's greetd login and `omarchy-splash` hook.
