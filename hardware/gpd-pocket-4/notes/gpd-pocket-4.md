# GPD Pocket 4 on Omarchy: hardware notes

DMI: vendor `GPD`, product `G1628-04`. AMD CPU/GPU. Panel `eDP-1`, natively **portrait** 1600x2560.

Sources (read 2026-12-07):
- https://wstyler.ucsd.edu/posts/linux_gpdpocket4.html (Fedora Kinoite 42, KDE/Wayland)
- https://codeberg.org/elloskelling/linux-gpd-pocket-4 (Void Linux, Xorg/xfce; its `etc/` configs and `umpc-display-rotate.c` could not be fetched)
- https://wiki.archlinux.org/title/GPD_Pocket_4 (blocked to automated fetching; read it in a browser)

## Screen rotation: what this machine uses
| Stage | Setting | Where |
|---|---|---|
| Firmware and systemd-boot menu | Can't be rotated | n/a |
| Kernel console, Plymouth, LUKS prompt | `video=eDP-1:panel_orientation=right_side_up fbcon=rotate:1` | `/etc/cmdline.d/gpd-pocket4-panel.conf` (tracked in the root-owned `/etc` git repo) |
| Hyprland desktop | transform 3 (`omarchy hyprland monitor rotate 270`) | `~/.local/state/omarchy/monitors/settings` |

- Change the kernel options with `omarchy-boot-cmdline set|unset gpd-pocket4-panel ...`, then `omarchy-boot-rebuild` (both need root).
- If the unlock prompt is upside down, use `left_side_up` and drop `fbcon=rotate:1`.
- Secure Boot is **off** in firmware (checked 2026-12-07), so unsigned boot images boot. If Secure Boot is turned on, boot images must be signed first.
- Omarchy's "90" rotates the desktop the opposite way to what it says on this panel. 270 is correct.

- **Auto-rotate (accelerometer MXC6655):** wstyler says `panel_orientation` makes udev-based auto-rotate turn 90° too far, so he leaves it off. His hwdb mount-matrix example matches the Pocket 3 (`pnG1621-02`), not `G1628-04`. Codeberg works around it with an axis-remapping script.
## Input fixes on this machine (2026-12-07)
- **Touchscreen:** `input.touchdevice = { transform = 3, output = "eDP-1" }` in `~/.config/hypr/input.lua` (committed in `~/.config`).
- **Touchpad scroll direction:** `gpd-touchpad-scroll.service` + `/etc/gpd-pocket4/touchpad-scroll-fix.py` reverse the HAILUCK mouse's wheel events (vertical and horizontal) and re-emit them as `gpd-pocket-4-touchpad`. Remove with `systemctl disable --now gpd-touchpad-scroll.service`. The Omarchy Control Panel can't do this: it applies one direction to every mouse, and Hyprland rejects a negative `scroll_factor`.

## Speakers (2026-12-08)
- Codec: Realtek ALC245 (`HDA:10ec0245,1fdb0006`). Out of the box the speakers play without any correction.
- Fix: AUR `gpd-pocket-4-pipewire` (source github.com/Manawyrm/gpd-pocket-4-pipewire; write-up kittenlabs.de/blog/2025/04/06/gpd-pocket-4-speaker-dsp/). It runs PipeWire filter-chain → Bankstown → LSP loudness comp → measured FIR convolution → multiband compressor and limiter. Installed on this machine; see system-changes.md.

## Other quirks
- **Trackpad:** shows up as a mouse emulator, not a touchpad. Scrolling is pulsed, gestures don't work, and two-finger right-click can't be configured; tap-to-click works.
- **Fingerprint reader:** see "Fingerprint reader" below; works on this machine since 2026-12-07.
- **Suspend/hibernate:** Codeberg needed workarounds for xfce power manager plus elogind. They don't apply directly to Omarchy (systemd). See "Hibernation and suspend" below.

## Fingerprint reader (set up 2026-12-07)
FocalTech/HOLTEK `2808:0752`. Upstream libfprint's `focaltech_moc` driver doesn't list `0752`, so `fprintd-list` says "No devices available".
- **Driver:** proprietary AUR `libfprint-ft9201` (vendor blob; the upstream repo was DMCA'd in Oct 2025, the AUR sources a mirror). It replaced `libfprint-git`. Its PKGBUILD provides plain `libfprint-2.so`, but `fprintd` needs `libfprint-2.so=2-64`, so it was built locally with `provides=('libfprint-2.so=2-64' ...)`. Built package kept in `~/.local/share/pkg-backup/`. Revert: `pacman -S libfprint`.
- **Autosuspend breaks it:** the package's udev rule sets `power/control=auto`. The reader can't wake from autosuspend: it re-enumerates (new device number), fprintd gets `libusb ... errno=5` and enrollment "fails before it starts". Fix: `/etc/udev/rules.d/61-focaltech-no-autosuspend.rules` sets `power/control=on`.
- **Sleep:** fprintd keeps a stale handle after the USB reset on resume ("The device has already been opened!"), and after hibernation the reader itself is stuck (`invalid context state`) until it is reconnected. Handled by the systemd-sleep hook `/usr/lib/systemd/system-sleep/gpd-fingerprint` -> `/etc/gpd-pocket4/fingerprint-sleep-hook`: it runs while the session is frozen, so the lock screen can't start fprintd mid-reset. `pre` stops fprintd; `post` stops it and, only after hibernation (`$2` hibernate, hybrid-sleep, suspend-then-hibernate), runs `fingerprint-reset.sh` (USB `authorized` 0/1, waits until configured) then waits 2 s. Never reconnect after plain suspend: the reader is fine then, and a reconnect leaves it not responding ("Device not responding to setup address"). Don't do this from a service after resume: it races the lock screen. Manual fix: `pkexec /etc/gpd-pocket4/fingerprint-sleep-hook post`.
- Enrollment: `omarchy setup security fingerprint`. All of these files are tracked in the `/etc` git repo.

## Hibernation and suspend (Arch Wiki notes)
- **Suspend never reached deep sleep (RESOLVED 2026-12-10 by kernel `linux-omarchy` 7.3.6-15; was broken on 7.3.6-11).** After the update, suspend, hibernate and the fingerprint reader after resume all work, and the "didn't reach deepest state" warning is gone. If it comes back after a kernel change, check that first. History, as found on 7.3.6-11: s2idle enters (screen off, LPS0 entry) but `amd_pmc` says "Last suspend didn't reach deepest state"; `amd-s2idle test` measured **0% hardware sleep** in three runs. Fan keeps running, sleep LED never turns orange. Nothing in this boot's logs (since 2026-12-07) shows a deep suspend.
  - Ruled out: fingerprint reader and its sleep hook, local AI model, PCIe ASPM `powersupersave` (set by power-profile-tweaks on power-saver; tested `default`), Wake-on-LAN on the built-in RTL8125 (tested `wol g`).
  - Seen during suspend: EC GPE `gpe0A` fires ~20/s (~470 in 22 s; ~0 when awake and idle); wake from GPIO pin 89 via ACPI SCI; firmware `GPIO._EVT` then sends Device Check to `\_SB.PCI0.GPP4.SDCR`, most likely the swappable module slot (the HDMI-input/KVM module; the Ethernet is built in). SMU idlemask at entry `0xffff9a7d`. The USB controller `0000:c7:00.0` (bus 3: fingerprint, camera, Bluetooth) sometimes refuses to suspend with -16 (busy), right after the camera re-enumerates.
  - Next ideas: suspend test with the HDMI-input module removed (power off first); ACPI debug trace to find which EC `_Qxx` handler fires; newer GPD BIOS/EC (installed 2.07, 2025-03-06).
  - Tools: `amd-debug-tools` (`pkexec amd-s2idle test --force --count 1 --duration 30 --logind --format md --report-file <new path>`; it refuses to overwrite a report without a tty, and tries to `pacman -Sy` missing deps itself). `echo 1 > /sys/power/pm_debug_messages` (root, until reboot) for kernel PM detail. Reports from 2026-12-09 in `~/.local/share/gpd-sleep-debug/`.
- Hibernation and fingerprint after hibernation confirmed working 2026-12-09 (with the local AI model stopped: it holds ~20 GB of GPU memory and makes hibernate fail with -12 in `amdgpu_pmops_freeze`).
- Only s2idle for suspend; S4 hibernation to the btrfs swap file works.
- **Error -12 creating image** when memory is full: zram is RAM-backed, so reclaiming into it frees nothing. The swap file has `pri=200` in `/etc/fstab`, above zram's 100 (2026-12-07). Activate with `swapon -a`: `swapon <path>` ignores fstab options. Omarchy 4.6.2 stops using the fstab priority; install `gpd-hibernate-swap/` from the repo.
- Judge a hibernate by systemd, not kernel PM lines: `journalctl -b 0 | grep -E 'Finished System Hibernate|Failed to start System Hibernate'`.
- Don't write `/sys/power/disk` by hand; use a drop-in in `/etc/systemd/sleep.conf.d/` (`HibernateMode=`).
- **Black panel after a long s2idle resume** (drm/amd#5287): reported on the 8840U/780M; this machine is the HX 370/890M, so may not apply. Try cycling DPMS for `eDP-1`; never switch VTs to recover. amdgpu module parameters don't help.
- `REG_WAIT timeout ... dcn31_program_compbuf_size` is harmless log noise on kernels 7.0–7.2, fixed in 7.3.
- **AMD crashes:** amdgpu issue 4175, "largely fixed" by kernel and BIOS updates around July 2025.
- **BIOS/EC update without Windows:** copy the `P4_BIOS` folder to a FAT USB drive, hold Fn+6 (or F7) at power-on and pick the drive, then repeat with `P4_EC`.
- **Thermals:** loud fan. Repasting with PTM 7950 dropped full-load temperatures from 85–95 °C to about 65 °C.
- **KVM module:** works both ways (HDMI capture, USB-C out). USB-C out takes over the local keyboard and mouse until it's unplugged.
- **Display:** polarized sunglasses can make the panel look black. Mirroring may ignore rotation.
- **Works out of the box:** webcam, ports, Ethernet module, touchscreen.
