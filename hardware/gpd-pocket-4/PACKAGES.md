# GPD Pocket 4: software installed after Omarchy

<!-- 2026-12-12, Claude Code session, asked by kingof9x: so another machine can install the same software. -->

Everything installed on the GPD Pocket 4 **by the user or by Claude** after the Omarchy install, read from the
machine on 2026-12-12 (Omarchy 4.6.1). Packages that Omarchy installs by itself are left out.

## How the list was made

- Start from `pacman -Qqe` (237 explicitly installed packages) and `pacman -Qqm` (28 foreign / AUR packages).
- Drop every package from Omarchy's install image (first installed 2026-12-04 by the installer).
- Drop every package listed in `/usr/share/omarchy/install/omarchy-*.packages` or installed by an Omarchy install
  script, hardware script or migration (for example `superwhisper-bin`, and the AMD first-boot set
  `linux-omarchy-xpadneo xpadneo vulkan-radeon rocminfo amdsmi rocm-smi-lib`).
- Dependencies are not listed (for example the OCaml packages that `google-drive-ocamlfuse` pulls in).

To redo it: `pacman -Qqe | sort` and compare with the two lists. **The sync does not update this file**: remake it
by hand after you install or remove software.

| File | Install with |
|---|---|
| [`packages/pacman.txt`](packages/pacman.txt) (19 packages: core, extra, multilib, omarchy repos) | `sudo pacman -S --needed - < packages/pacman.txt` |
| [`packages/aur.txt`](packages/aur.txt) (8 packages) | `yay -S --needed - < packages/aur.txt` (but see the notes for `libfprint-ft9201` and `ryzenadj`) |

`multilib` must be enabled in `/etc/pacman.conf` for `lib32-vulkan-radeon` and `steam`.

## Official repositories

| Package | Repo | Installed | What it is | GPD-only? | Notes |
|---|---|---|---|---|---|
| `alacritty` | extra | 2026-12-10 | GPU terminal | no | Font set by `omarchy font set` |
| `antigravity` | omarchy | 2026-12-07 | Google Antigravity desktop app | no | |
| `antigravity-cli` | omarchy | 2026-12-11 | Antigravity CLI (`agy`) | no | Used by [Antigravity Pulse](../../plugins/kingof9x.antigravity-pulse/) |
| `bpytop` | extra | 2026-12-07 | Resource monitor | no | |
| `claude-code` | omarchy | 2026-12-07 | Claude Code | no | |
| `claude-desktop` | omarchy | 2026-12-07 | Claude desktop app | no | |
| `fprintd` | extra | 2026-12-07 | Fingerprint D-Bus service | no (needed with the GPD driver below) | |
| `freerdp` | extra | 2026-12-07 | RDP client | no | For the Omarchy Windows VM |
| `ghostty` | omarchy | 2026-12-09 | Terminal | no | Default terminal, config in [config/ghostty](../../config/ghostty/) |
| `github-cli` | extra | 2026-12-08 | `gh` | no | Used by [GitHub Sync](../../plugins/kingof9x.github-sync/) and the Change History sync |
| `hermes-desktop` | omarchy | 2026-12-09 | Hermes Agent desktop app | no | Also wrote `~/.local/bin/hermes*` |
| `kitty` | extra | 2026-12-10 | Terminal | no | |
| `lib32-vulkan-radeon` | multilib | 2026-12-07 | 32-bit AMD Vulkan driver | AMD GPUs only | For Steam |
| `omarchy-boot-systemd` | omarchy | 2026-12-07 | Omarchy's systemd-boot stack | no | The GPD boots systemd-boot with UKIs instead of Limine |
| `openbsd-netcat` | extra | 2026-12-07 | netcat | no | Installed with `freerdp` for the Windows VM |
| `otf-opendyslexic-nerd` | extra | 2026-12-08 | OpenDyslexic Nerd Font | no | The system font |
| `python-evdev` | extra | 2026-12-07 | Python input bindings | no (but used only by GPD services) | Needed by gpd-touchpad-scroll and gpd-pinch-zoom |
| `steam` | omarchy | 2026-12-07 | Steam | no | |
| `usbutils` | core | 2026-12-07 | `lsusb` | no | |

## AUR (installed with `yay` or built locally)

| Package | Installed | What it is | GPD-only? | Notes |
|---|---|---|---|---|
| `amdtop` | 2026-12-08 | AMD GPU / CPU / NPU monitor | AMD only | Launcher: [config/apps/AMD Monitor.desktop](../../config/apps/) |
| `bankstown` | 2026-12-08 | LV2 bass plugin | **yes** (dependency of the next one) | |
| `enpass-bin` | 2026-12-07 | Password manager | no | Autostarts (`~/.config/autostart/Enpass.desktop`) |
| `google-drive-ocamlfuse` | 2026-12-11 | Google Drive as a folder | no | Used by [Google Drive](../../plugins/kingof9x.google-drive/) |
| `gpd-pocket-4-pipewire` | 2026-12-08 | PipeWire speaker DSP for the GPD Pocket 4 | **yes** | Only for this laptop's internal speakers |
| `libfprint-ft9201` | 2026-12-07 | Proprietary FocalTech fingerprint driver | **yes** | Build from [gpd-fingerprint/libfprint-ft9201-pkgbuild](gpd-fingerprint/libfprint-ft9201-pkgbuild/) (fixed `provides=`), not straight from the AUR |
| `ryzenadj` | 2026-12-07 | Ryzen power limits tool | AMD Ryzen mobile only | Built locally from the AUR |
| `tattoy-bin` | 2026-12-09 | Terminal compositor | no | Launcher: [config/apps/Tattoy.desktop](../../config/apps/) |

Tried and removed again: `wvkbd` and `squeekboard` (on-screen keyboards, 2026-12-08), `amd-debug-tools` and
`ethtool` (2026-12-09 to 12-10).

## Installed outside pacman

| What | Where | How |
|---|---|---|
| cursor-fx | `~/.local/bin/cursor-fx`, `~/.local/share/afterburn/ghostty-cursor-fx` | Afterburn's `extras/install.sh`, see [config/ghostty](../../config/ghostty/README.md#how-cursor-fx-was-installed) |
| afterburn, afterburn-watch | `~/.local/bin/` (links into the theme), user service `afterburn-watch.service` | Afterburn's `extras/install.sh` (subtle pack) |
| owe theme sync | `~/.config/omarchy/hooks/theme-set.d/10-owe-sync`, user service `owed.service` | Installed by `owe` (an Omarchy package) |
| herdr app and core | `~/.local/share/herdr-app/`, `~/.local/bin/herdr-app`, `herdr-core`, `hc` | herdr's own installer |
| cua-driver | `~/.cua-driver/`, `~/.local/bin/cua-driver` | cua-driver's installer |
| Folio with MTP | `~/.cargo/bin/folio` | Local build of `~/Work/folio-mtp` (omacom/folio main plus PR #419); drop it when upstream merges |
| omarchy-launch-screensaver | `~/.cargo/bin/` | Local build with [screensaver-theme-colors](../../tools/screensaver-theme-colors/) |
| HDMI Capture | `~/.local/bin/hdmi-capture` | Built from <https://github.com/kingof9x/omarchy-capture-card> |
| winplug | `/etc/winplug/`, `winplugd.service` | See [tools/winplug](../../tools/winplug/) |
| Node globals | `@playwright/cli` | `npm i -g @playwright/cli` |
| uv tools | `browser-use` | `uv tool install browser-use` |
| Toast | `~/Downloads/Toast-x86_64.AppImage` (`toast.desktop`) | AppImage, run with [run-appimage](../../tools/run-appimage/) |
