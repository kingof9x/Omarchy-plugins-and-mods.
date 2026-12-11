# GPD Pocket 4: fingerprint reader

**Kind:** own fixes plus an edited AUR PKGBUILD. Made 2026-12-07/08. Hardware: FocalTech `2808:0752`.

Three parts:

1. **Driver** (`libfprint-ft9201-pkgbuild/PKGBUILD`): the AUR `libfprint-ft9201` package with one edit,
   `provides=('libfprint-2.so=2-64' 'libfprint=1.94.4')`, so pacman lets it replace `libfprint` for fprintd.
   It is a proprietary driver blob. Build with `makepkg -si`.
2. **No USB autosuspend** (`61-focaltech-no-autosuspend.rules`, goes in `/etc/udev/rules.d/`). The reader can't
   wake from autosuspend, and enrolment fails.
3. **Sleep hook** (`fingerprint-sleep-hook`, `fingerprint-reset.sh`, go in `/etc/gpd-pocket4/`). Stops fprintd
   around every sleep. After hibernation only, it reconnects the reader (USB `authorized` 0 then 1), because it is
   stuck otherwise. Link it so systemd runs it:
   `sudo ln -s /etc/gpd-pocket4/fingerprint-sleep-hook /usr/lib/systemd/system-sleep/gpd-fingerprint`

> **Needs root.** These files go in `/etc` and run as system services. Read the scripts before you install them.

**Update risk:** if the AUR updates `libfprint-ft9201`, an AUR helper rebuilds it without the `provides=` fix,
and the update fails. Rebuild from this PKGBUILD with the new version.

## Works with

The lock screen and `sudo` use the reader through fprintd. See
[INTERACTIONS.md](../../../INTERACTIONS.md#5-lock-screen-sleep-and-the-fingerprint-reader).
