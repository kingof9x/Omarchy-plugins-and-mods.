# Rebuild the Pixelbook Go from this folder

A runbook for rebuilding the Pixelbook Go (hostname **NYNEX**, Google Pixelbook Go "Atlas", i7-8500Y) as it was
on **2026-12-11**, starting from a blank drive. It is written so a person can follow it, or so an AI agent
(Claude Code) can be pointed at this folder and work through it.

**Source of truth for each step:** the README of the folder that step links to. This page sets the order and
the checks.

---

## For an AI agent: read this first

1. **Ask before every change.** The owner's rule: inspect freely, but give step-by-step instructions and get an
   explicit "yes" before creating, editing or deleting anything, or installing anything. Ask once per phase
   below, not once for the whole rebuild.
2. **Verify, don't assume.** Before copying a file, check that its destination and the tools it calls exist on
   the new system (Omarchy versions change). If something in this folder no longer matches the system, stop
   and say so; don't improvise a replacement.
3. **Root steps:** the owner runs `sudo` commands, or approves each one.
4. **Windows that open on screen** (Wine apps, installers) can't be started from a sandboxed shell; ask the
   owner to run them in a normal terminal.
5. **Copy, don't move**, and back up any file you replace: `cp file file.bak.$(date +%s)`.
6. Work from a clone of this repo, e.g. `git clone https://github.com/kingof9x/Omarchy-plugins-and-mods. ~/Work/omarchy-plugins-and-mods`.
   Below, `PB=~/Work/omarchy-plugins-and-mods/hardware/pixelbook-go`.
7. At the end, run the checks in [Phase 9](#phase-9--final-checks) and report anything that failed.

---

## What you need before starting

- The Omarchy ISO on a **Ventoy** USB stick with the files from [`ventoy/`](ventoy/) (see [README.md](README.md),
  step 1). The ISO's GRUB menu is hidden and the screen glitches without `nomodeset`.
- Internet (Wi-Fi works out of the box).
- Downloads not in this repo:
  - `TileSmith-linux-x64.pacman` (TileSmith 3.7.0, vendor download).
  - `Tessera_Remote_v3.5.2_installer.exe` (Brompton) and `NovaLCT V5.9.2.zip` (NovaStar), for the Wine apps.
  - `Blanc-1.46.0.AppImage` (optional browser).
- Firmware stays as it is: MrChromebox UEFI full ROM `MrChromebox-2609.3-dirty` (a self-built 2609.3 with the NYNEX
  boot logo, flashed 2026-12-11, see [firmware/](firmware/)). A reinstall does not touch it.

---

## Phase 1 — Install Omarchy (display fixes)

Follow [README.md](README.md) **steps 1–5** exactly:

1. Boot the stick → **Omarchy - safe graphics (nomodeset)** → install (full-disk encryption).
2. First boot: at Limine press **E**, add ` i915.enable_psr=0 i915.enable_dc=0`, **F10**.
3. Make the kernel options permanent in `/etc/default/limine` (append with `+=`; never replace the line).
4. `sudo pacman -S linux-lts`, set `BOOT_ORDER="*lts, *, *fallback, Snapshots"`, `sudo limine-update`.
5. Boot splash fix: `/etc/mkinitcpio.conf.d/zz-no-kms.conf`, then `sudo limine-mkinitcpio`.

**Check:** reboot; Limine boots the LTS entry by default, the desktop has no glitches, and
`grep -n cmdline /boot/limine.conf` shows the i915 options on every entry.

Expected end state of `/etc/default/limine` (the UUID will be different):

```bash
KERNEL_CMDLINE[default]+="cryptdevice=PARTUUID=<uuid>:root root=/dev/mapper/root zswap.enabled=0 rootflags=subvol=@ rw rootfstype=btrfs"
KERNEL_CMDLINE[default]+=" i915.enable_psr=0 i915.enable_dc=0"
BOOT_ORDER="*lts, *, *fallback, Snapshots"
```

---

## Phase 2 — Packages

Full list and reasons: [PACKAGES.md](PACKAGES.md).

```bash
cd "$PB"
grep -n '^\[multilib\]' /etc/pacman.conf        # must be enabled (uncommented) for lib32-*
sudo pacman -Syu
sudo pacman -S --needed - < packages/pacman.txt

# python-pathvalidate is needed by bottles and is in no repository any more:
sudo pacman -U https://geo.mirror.pkgbuild.com/extra/os/x86_64/python-pathvalidate-3.3.1-1-any.pkg.tar.zst \
  || echo "gone: fetch python-pathvalidate-3.3.1-1-any.pkg.tar.zst from archive.archlinux.org and pacman -U it"

yay -S --needed - < packages/aur.txt
sudo pacman -U --assume-installed http-parser=2.9.4 /path/to/TileSmith-linux-x64.pacman
```

Then the software that isn't a pacman package ([PACKAGES.md → Other software](PACKAGES.md#other-software-not-pacman)):
Bun, youtube-music-cli, herdr-project-coordinator (`hcoord`), herdr-core, the Blanc AppImage, and the
`sublime_text` link. Read each install script before running it.

**Check:** `pacman -Qqe | sort` contains every name in both lists, plus `python-pathvalidate` and `tilesmith`.

---

## Phase 3 — Hardware fixes

Do these in order; each folder's README has the exact commands and an undo.

| # | Folder | Root | Result |
|---|---|---|---|
| 1 | [audio/](audio/) | no | Speakers work (Pro Audio profile), outputs named *Laptop Speakers* / *Headphones* / *Built-in Microphone*. Installing `pixelbook-speaker-gain.service` reproduces the machine exactly, **including its failure**; see the README's note before enabling it |
| 2 | [thermal/](thermal/) | yes | thermald runs the custom config instead of `--adaptive`. Do **not** recreate the old `pixelbook-power-profile-sync` service (removed 2026-12-11, see the thermal README). Read [proposed-power-profile-change.md](proposed-power-profile-change.md): the 92 °C trip is above the 90 °C hardware throttle point. Ask the owner whether to apply that proposal instead of the old value |
| 3 | [keyboard-backlight/](keyboard-backlight/) | no | Keyboard light follows screen brightness and comes back after resume |
| 4 | `config/keyd/default.conf` → `/etc/keyd/default.conf` | yes | Shift+Backspace = Delete. `sudo systemctl enable --now keyd` |

Headphone jack after suspend is a known kernel bug with no fix installed: see
[docs/da7219-headphone-resume-bug.md](docs/da7219-headphone-resume-bug.md).

**Check:**
- `pactl list cards | grep -E 'Name|Active Profile'`: the max98373, dmic and da7219 cards show `pro-audio`.
- `journalctl -u thermald -b | grep 'config file'` names `/etc/thermald/thermal-conf.xml`.
- The brightness keys change the keyboard backlight too.

---

## Phase 4 — Desktop config

All files and what each changes: [config/README.md](config/README.md). Back up Omarchy's copy, then copy:

```bash
cd "$PB/config"
ts=$(date +%s)
for f in hyprland autostart bindings input looknfeel monitors led-software; do
  [[ -e ~/.config/hypr/$f.lua ]] && cp ~/.config/hypr/$f.lua ~/.config/hypr/$f.lua.bak.$ts
  install -Dm644 hyprland/$f.lua ~/.config/hypr/$f.lua
done
install -Dm644 chromium/chrome-flags.conf ~/.config/chrome-flags.conf
install -Dm644 chromium/chromium-flags.conf ~/.config/chromium-flags.conf
install -Dm644 nautilus/forward_key.py ~/.local/share/nautilus-python/extensions/forward_key.py
install -Dm755 bin/screensaver-hide-bar ~/.local/bin/screensaver-hide-bar
install -Dm644 bash/bashrc ~/.bashrc; install -Dm644 bash/bash_profile ~/.bash_profile
install -Dm644 mise/config.toml ~/.config/mise/config.toml && mise install
install -Dm644 omarchy/shell.toml ~/.config/omarchy/shell.toml
install -Dm644 omarchy/omarchy-menu.jsonc ~/.config/omarchy/extensions/omarchy-menu.jsonc
install -Dm644 omarchy/branding/*.txt -t ~/.config/omarchy/branding/
install -Dm644 applications/*.desktop -t ~/.local/share/applications/
update-desktop-database ~/.local/share/applications
mkdir -p ~/.config/omarchy/extensions && cp -r ../browser-extensions/disable-av1 ~/.config/omarchy/extensions/
hyprctl reload && hyprctl configerrors    # must print nothing
```

- **Before reloading Hyprland:** `bindings.lua` needs `~/.local/bin/brightness-with-keyboard` (Phase 3) and
  `flea`. `hyprland.lua` loads `led-software.lua`.
- **Paths for another user:** `chrome-flags.conf`, `chromium-flags.conf` and `applications/claude-code.desktop`
  contain `/home/kingof9x`. Change them if the username is different.
- **`autostart.lua`** in this repo also starts `kbd-backlight-resume-watch`. That line was added on 2026-12-11
  and was not yet on the old machine.
- **Not restored here:** `screensaver-manager.json` and `shell.json` wait for Phase 5.

**Check:**
- `hyprctl configerrors` prints nothing.
- The Overview key (4th key on the top row) opens Birdseye.
- Shift+Backspace deletes.
- Chromium plays YouTube with a hardware decoder (`chrome://media-internals`).

---

## Phase 5 — Plugins, theme, screensaver

1. Install the third-party plugins from the copies in this repo (no network; the omaopacity and Screensaver Manager
   patches are applied for you): `vendor/plugins/install --all` from the repo root, see
   [vendor/plugins/](../../vendor/plugins/). The list and upstream URLs are in
   [PACKAGES.md → Omarchy plugins](PACKAGES.md#omarchy-plugins).
2. Install the dock clone: [plugins/README.md](plugins/README.md).
   Also install the plugins added on 2026-12-12, which `shell.json` puts on the bar (install steps in each
   folder's README): the clones [kingof9x.power](../../plugins/kingof9x.power/),
   [kingof9x.notifications](../../plugins/kingof9x.notifications/) and [kingof9x.monitor](../../plugins/kingof9x.monitor/),
   with the [reapply hook](../../tools/reapply-plugin-customizations/);
   [kingof9x.git-history](../../plugins/kingof9x.git-history/), [kingof9x.dictate](../../plugins/kingof9x.dictate/),
   [kingof9x.omawin](../../plugins/kingof9x.omawin/), [Claude Pulse with its patch](../../plugins/io.github.iammhador.claude-pulse/)
   and [kingof9x.claude-waiting](../../plugins/kingof9x.claude-waiting/) (the Claude Critter's upstream repo is gone from
   GitHub, so the plain icon stands in for it).
3. Restore the layout: back up and copy `config/omarchy/shell.json` → `~/.config/omarchy/shell.json`, and
   `config/omarchy/screensaver-manager.json` → `~/.config/omarchy/screensaver-manager.json`. Then
   `omarchy restart shell`.
4. Install the extras: [extras/README.md](extras/README.md).
   - The `hack-the-planet` theme, then `omarchy theme set hack-the-planet` (it was the active theme). Its
     README also installs the login and boot screens (root) and the screensaver art.
   - The fastfetch logo and config: [extras/themes/hack-the-planet/fastfetch/README.md](extras/themes/hack-the-planet/fastfetch/README.md).
     Check: `fastfetch` shows the orange NYNEX.OS floppy and `NYNEX.OS (Omarchy …)` on the OS line.
   - The boot logo: `omarchy plymouth set '#0d0a14' '#ff7a1a' <path>/nynex-os-orange.png`.
   - Build and install `tux-landscape-screensaver`.
   - The hackers-desktop script and its config.
5. Font: Omarchy's default, **JetBrainsMono Nerd Font**. Nothing to change.

**Check:**
- The bar and dock look as they did (dock on every workspace).
- `omarchy plugin list` shows the plugins enabled in `shell.json`.
- The Screensaver Manager lists the two Tux screensavers.
- The "Herdr" screensaver entry is known to be broken; see `extras/README.md`.

---

## Phase 6 — Wine LED software

Follow [tools/wine-led-software/README.md](../../tools/wine-led-software/README.md), steps 1–10. That README
assumes Phase 2 installed `bottles`, `umu-launcher-git` and `python-pathvalidate`.

**Check:** both apps start from Omarchy menu → **LED Software**, and their windows are clickable.

---

## Phase 7 — Services and network

Enabled on the old machine, beyond Omarchy's defaults: `keyd` (Phase 3) and `thermald` with its override
(Phase 3). Omarchy enables the rest itself: docker.socket, cups, bluetooth, ufw, power-profiles-daemon,
avahi-daemon and others.

- **Firewall:** the old machine's ufw rules could not be read without sudo when this was written. The one
  known custom rule is the Tessera SLP rule in Phase 6, step 10. Ask the owner whether there were others.
- **Wi-Fi networks and Bluetooth pairings** are not in this repo. Reconnect them by hand.

---

## Phase 8 — Accounts and things that are not in this repo

Sign in again by hand: GitHub (`gh auth login`), Claude (desktop app and Claude Code), Enpass, Chrome and
LibreWolf profiles, Antigravity, GitHub Desktop.

Not saved anywhere in the repo, on purpose:
- `~/Work/` projects. Each has its own repo or none; copy them from a backup.
- `~/Work/coreboot-nynex/`, a coreboot build for this laptop. It is firmware, not part of an OS reinstall.
- `~/Work/hack-the-planet-build/`, the source art for the theme and logo (331 MB). Only its outputs are in
  `extras/`.
- Wine bottles (`~/.local/share/bottles/`). They are rebuilt in Phase 6, not copied.

---

## Phase 9 — Final checks

```bash
uname -r                                          # 6.18.x-lts (or newer LTS)
cat /proc/cmdline | grep -o 'i915[^ ]*'           # i915.enable_psr=0 i915.enable_dc=0
pactl list cards | grep 'Active Profile'          # pro-audio on the three avs cards
journalctl -u thermald -b | grep 'config file'
systemctl is-enabled keyd thermald
systemctl --user is-active pixelbook-speaker-gain # "failed" reproduces the old machine; see audio/README.md
hyprctl configerrors                              # empty
comm -13 <(pacman -Qqe | sort) <(cat "$PB"/packages/*.txt | sort)   # empty = all listed packages present
```

Report each result to the owner. List anything skipped, and anything this runbook got wrong, so it can be
fixed here.

## GPD setup (2026-12-12)

Added 2026-12-12. After the steps above, these bring over the GPD Pocket 4's setup. Every file was backed up as
`*.bak.<time>` before it was changed. Paths are relative to the repo root.

1. **Tools** (`tools/`): `lock-screen-toggle`, `run-appimage` (incl. the `xdg-mime` defaults), the
   `hdmi-capture` theme-set hook, `power-saver/power-saver-look.py` (started from `autostart.lua` with
   `os.getenv("HOME")`). **Not** installed: `power-profile-tweaks` (GPD only, now in `hardware/gpd-pocket-4/gpd-power-profile-tweaks/`).
2. **Touch gestures:** [`tools/touch-gestures/`](../../tools/touch-gestures/) (root service; the hardware-neutral
   port of gpd-pinch-zoom). Check: `journalctl -u touch-gestures -n 3` shows `ACPI0C50:00 0483:1058`, `grabbed=True`.
3. **Screensaver in theme colours** ([`tools/screensaver-theme-colors/`](../../tools/screensaver-theme-colors/)):
   built in `~/.local/src/omarchy-screensaver` with `cargo install --locked --path .`, plus the PATH block at the
   end of `~/.config/hypr/hyprland.lua`. It **replaces nynex** as the screensaver (chosen 2026-12-12); nynex stays
   installed. Rust comes from rustup with `--no-modify-path` (no `.bashrc` / `.profile` changes).
4. **Plugins:** copy `plugins/kingof9x.weather`, `kingof9x.touch-tools` and `kingof9x.power` to
   `~/.config/omarchy/plugins/`; `kingof9x.weather` replaces `omarchy.weather` on the bar. Patches saved in
   `~/.config/omarchy/plugin-patches/`. Claude Critter: upstream deleted; copy it from the GPD.
5. **Fonts:** `otf-opendyslexic-nerd`, `config/fonts/60-opendyslexic.conf` to `~/.config/fontconfig/conf.d/`,
   `omarchy font set "OpenDyslexicM Nerd Font Mono"`.
6. **Bar:** `[bar]` and `[spacing]` from `config/shell/shell.toml`, `base-size = 11` (was 9 here); `reserved_area`
   `top = 2` added to the Pixelbook's own `eDP-1` line in `monitors.lua` (mode, position, scale unchanged).
7. **Menu:** Disable/Enable Screensaver and Lock Screen rows in `~/.config/omarchy/extensions/omarchy-menu.jsonc`.
8. **HDMI Capture:** built from the `claude/readme-and-app` branch of
   [kingof9x/omarchy-capture-card](https://github.com/kingof9x/omarchy-capture-card) (PR #1 there, not merged yet)
   in `~/.local/src/omarchy-capture-card`: `bin/test`, then `cmake --install build --prefix ~/.local`. Its float
   rule went into `looknfeel.lua` and the Super+Esc rebind into `bindings.lua` (see `tools/hdmi-capture/`).
9. **Toast:** `~/Applications/Toast-x86_64.AppImage`, run once (adds the launcher, builds in
   `~/.local/share/Toast`).

Check: `hyprctl configerrors` empty; `PATH=... command -v omarchy-launch-screensaver` from the shell's
environment is `~/.cargo/bin/...`; the bar shows the touch-sized icons.
