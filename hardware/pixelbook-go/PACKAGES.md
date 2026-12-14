# Pixelbook Go: software installed after Omarchy

Everything installed on the Pixelbook Go (NYNEX) **by the user or by Claude** after the Omarchy install, read from
the machine on 2026-12-11 (Omarchy 4.5.0). Packages Omarchy installs by itself are left out. The rebuild steps
that use these lists are in [REBUILD.md](REBUILD.md).

## How the list was made

- Start from `pacman -Qqe` (explicitly installed packages).
- Drop every package whose first install in `/var/log/pacman.log` was made by the Omarchy installer
  (`pacman ... -r /mnt ...`, 2026-11-03).
- Drop packages that Omarchy installed later by itself: those listed in
  `/usr/share/omarchy/install/omarchy-*.packages` or its hardware scripts and pulled in by an update migration or
  first-boot setup (`sof-firmware`, `thermald`, `intel-media-driver`, `vpl-gpu-rt`, `vulkan-intel`, the
  `fcitx5-*` input methods, `disktree-bin`, `gliff`, `hype`, `monologue`, `omarchy-hyprland-titlebars`,
  `omarchy-power-profiles-daemon`, `omasnap`, `owe`, `owe-lockfeed`, `signed`, `vi`, `xorg-xsetroot`).
- Dependencies pulled in automatically are not listed (for example `byobu`, `ccze`, `apg`, `speedometer`,
  `patool`, `fvs2`, `vkbasalt-cli`, `gtkd` come with the AUR packages below).

To redo this check on a rebuilt machine: `pacman -Qqe | sort` and compare with the two lists.

## Machine-readable lists

| File | Install with |
|---|---|
| [`packages/pacman.txt`](packages/pacman.txt) (25 packages: core, extra, multilib, omarchy repos) | `sudo pacman -S --needed - < packages/pacman.txt` |
| [`packages/aur.txt`](packages/aur.txt) (15 packages) | `yay -S --needed - < packages/aur.txt` |

`multilib` must be enabled in `/etc/pacman.conf` (it is on this machine) for the two `lib32-*` packages.

## Official repositories (core, extra, multilib, omarchy)

| Package | Repo | Installed | What it is | Notes |
|---|---|---|---|---|
| `alacritty` | extra | 2026-11-03 | A cross-platform, GPU-accelerated terminal emulator |  |
| `bpytop` | extra | 2026-11-04 | Resource monitor that shows usage and stats for processor, memory, disks, network and processes |  |
| `claude-desktop` | omarchy | 2026-11-04 | Official Claude desktop app with Claude Code |  |
| `cmocka` | extra | 2026-11-16 | Elegant unit testing framework for C with support for mock objects | Same day as `gcc-ada` (probably for the coreboot build) |
| `deepin-camera` | extra | 2026-11-04 | Tool to view camera, take photo and video |  |
| `flea` | omarchy | 2026-11-06 | Fast, keyboard-first file manager for Omarchy |  |
| `freerdp` | extra | 2026-11-04 | Free implementation of the Remote Desktop Protocol (RDP) | RDP client for the Omarchy Windows VM |
| `gcc-ada` | core | 2026-11-16 | Ada front-end for GCC (GNAT) | Installed 2026-11-16 with the coreboot build in `~/Work/coreboot-nynex` (probably for it) |
| `genact` | extra | 2026-11-04 | A nonsense activity generator |  |
| `ghostty` | omarchy | 2026-11-06 | Fast, native, feature-rich terminal emulator pushing modern features | Used by hackers-desktop |
| `google-chrome` | omarchy | 2026-11-03 | The popular web browser by Google (Stable Channel) | From the omarchy repo; installed with yay |
| `helix` | extra | 2026-11-04 | A post-modern modal text editor |  |
| `keyd` | extra | 2026-11-04 | A key remapping daemon for linux | Shift+Backspace = Delete; config in config/keyd/ |
| `kitty` | extra | 2026-11-06 | A modern, hackable, featureful, OpenGL-based terminal emulator |  |
| `lib32-fontconfig` | multilib | 2026-11-04 | Library for configuring and customizing font access | 32-bit fonts for Wine (Bottles) |
| `lib32-freetype2` | multilib | 2026-11-04 | Font rasterization library (32-bit) | 32-bit fonts for Wine (Bottles) |
| `linux-lts` | core | 2026-11-04 | The LTS Linux kernel and modules | Needed: the display glitches on linux-omarchy 7.2.15 (see README step 4) |
| `nano` | core | 2026-11-04 | Pico editor clone with enhancements |  |
| `nodejs` | extra | 2026-11-04 | Evented I/O for V8 javascript ("Current" release) |  |
| `omazed` | omarchy | 2026-11-04 | Live theme switching for Zed in Omarchy - automatically synchronize your Zed editor theme with your Omarchy system theme |  |
| `openbsd-netcat` | extra | 2026-11-04 | TCP/IP swiss army knife. OpenBSD variant. |  |
| `pnpm` | extra | 2026-11-08 | Fast, disk space efficient package manager |  |
| `sublime-text-4` | omarchy | 2026-11-04 | Sophisticated text editor for code, html and prose - stable build |  |
| `terminator` | extra | 2026-11-06 | Terminal emulator that supports tabs and grids |  |
| `waifu2x-ncnn-vulkan` | extra | 2026-11-06 | ncnn implementation of waifu2x converter |  |

## AUR (installed with `yay`)

| Package | Repo | Installed | What it is | Notes |
|---|---|---|---|---|
| `animfetch-bin` | aur | 2026-11-08 | Animated system fetch that stays pinned above your shell while you work |  |
| `antigravity-ide` | aur | 2026-11-06 | An agentic development platform from Google, evolving the IDE into the agent-first era |  |
| `bottles` | aur | 2026-11-04 | Easily manage wine and proton prefix | Wine LED apps, see tools/wine-led-software |
| `cxxmatrix-git` | aur | 2026-11-06 | A C++ based scrolling Matrix digital rain along with other scenes. |  |
| `enpass-bin` | aur | 2026-11-05 | A multiplatform password manager |  |
| `gimp-appimage` | aur | 2026-11-04 | GNU Image Manipulation Program AppImage |  |
| `github-desktop` | aur | 2026-11-04 | GUI for managing Git and GitHub |  |
| `herdr-app-desktop-bin` | aur | 2026-11-05 | Native desktop workspace for terminals and coding agents that keep running (prebuilt) | Used by hackers-desktop (extras/) |
| `hollywood` | aur | 2026-11-04 | Fill your console with Hollywood melodrama technobabble. |  |
| `librewolf-hellfire-bin` | aur | 2026-11-07 | LibreWolf + HellFire optimizations, prebuilt binary (AVX2/SSE4.2, full LTO, hardened, sandboxed) |  |
| `ndi-sdk` | aur | 2026-11-06 | NewTek NDI SDK | NDI video-over-network SDK |
| `pipes-rs` | aur | 2026-11-06 | An over-engineered rewrite of pipes.sh in Rust |  |
| `tilix` | aur | 2026-11-06 | A tiling terminal emulator for Linux using GTK+ 3 |  |
| `umu-launcher-git` | aur | 2026-11-04 | This is the Unified Launcher for Windows Games on Linux, to run Proton with fixes outside of Steam | Proton launcher used by Bottles |
| `yt-dlp-gui` | aur | 2026-11-06 | A modern Qt6 GUI for yt-dlp |  |

## Installed by hand (not in any repository)

| Package | Installed | How it was installed | Notes |
|---|---|---|---|
| `python-pathvalidate` 3.3.1-1 | 2026-11-04 | `sudo pacman -U https://geo.mirror.pkgbuild.com/extra/os/x86_64/python-pathvalidate-3.3.1-1-any.pkg.tar.zst` | Needed by `bottles`, but no longer in the Arch repos or the AUR. If that URL is gone, get the same file from the Arch Linux Archive (`archive.archlinux.org/packages/p/python-pathvalidate/`). Install it **before** `bottles` |
| `tilesmith` 3.7.0-1 | 2026-11-16 | `sudo pacman -U --assume-installed http-parser=2.9.4 ~/Downloads/TileSmith-linux-x64.pacman` | TileSmith (LED tile mapping). Vendor download `TileSmith-linux-x64.pacman`, installs to `/opt/TileSmith`. `--assume-installed` gets round a dependency on `http-parser`, which Arch dropped |

## Other software (not pacman)

| What | Where it lives | How to install |
|---|---|---|
| **Gemini CLI** | mise, `~/.config/mise/config.toml` | Copy [`config/mise/config.toml`](config/mise/config.toml), then `mise install`. The other AI CLIs (`claude`, `codex`, `opencode`, `antigravity-cli`, kimi-code…) come from Omarchy's `/etc/mise/conf.d/omarchy-tools.toml` and install themselves on first use |
| **Bun** | `~/.bun/` (PATH set in `~/.bash_profile`) | `curl -fsSL https://bun.sh/install \| bash` (needed by `hcoord`, below) |
| **youtube-music-cli** | `~/.local/bin/youtube-music-cli` (+ `ymc` link), launcher `music.desktop` | `curl -fsSL https://raw.githubusercontent.com/involvex/youtube-music-cli/main/scripts/install.sh \| bash` (the command used; read the script first) |
| **herdr-project-coordinator** (`hcoord`) | `~/.local/share/herdr-project-coordinator/` and the wrapper `~/.local/bin/hcoord` | `git clone https://github.com/jonathan-fielding/herdr-project-coordinator ~/.local/share/herdr-project-coordinator && cd ~/.local/share/herdr-project-coordinator && bun install`. Wrapper: `exec $HOME/.bun/bin/bun $HOME/.local/share/herdr-project-coordinator/src/cli.ts "$@"` |
| **herdr-core** (`hc`, version 0.1.18) | `~/.local/bin/herdr-core`, link `hc` | Prebuilt binary; **where it came from was not recorded**. Probably the herdr project's releases |
| **Blanc** browser 1.46.0 | `~/appimage/Blanc-1.46.0.AppImage`, launcher in [`config/applications/blanc.desktop`](config/applications/blanc.desktop) | Download the AppImage from Blanc's releases into `~/appimage/`, `chmod +x` |
| **tux-landscape-screensaver** | `~/.local/bin/` | Own program; source in [`extras/tux-landscape-screensaver/`](extras/tux-landscape-screensaver/): `make`, then copy the binary to `~/.local/bin/` |
| **sublime_text** link | `~/.local/bin/sublime_text -> /usr/bin/subl` | `ln -s /usr/bin/subl ~/.local/bin/sublime_text` |
| **kimi** wrapper | `~/.local/bin/kimi` | 4-line script that runs kimi-code through mise. Not needed: Omarchy's mise config now provides `kimi` |

Nothing is installed with Flatpak, `cargo install`, `pipx`, `uv tool` or global `npm`/`pnpm`.

## Omarchy plugins

Installed with `omarchy plugin add <url> --enable` (all from upstream, unchanged, unless noted):

A pinned copy of each one is kept in [vendor/plugins/](../../vendor/plugins/) (install with `vendor/plugins/install`).

| Plugin id | Source |
|---|---|
| `banan.bananet` | https://github.com/blazejkapala/omarchy-bananet |
| `erasmus.birdseye` | https://github.com/erasmus/omarchy-birdseye |
| `illegalstudio.omarchy-cmdtab` | https://github.com/illegalstudio/omarchy-cmdtab |
| `io.github.dicemans.network-scanner` | https://github.com/dicemans/omarchy-plugin-network-scanner |
| `io.github.hominluo.ostat-menus` | https://github.com/hominluo/omarchy-ostat-menus |
| `io.github.joshuaswarren.somafm` | https://github.com/joshuaswarren/omarchy-somafm |
| `io.github.juancasanueva.plugin-manager` | https://github.com/juancasanueva/omarchy-plugin-manager |
| `io.github.mtolhuys.disk-lens` | https://github.com/mtolhuys/omarchy-disk-lens |
| `io.github.rationalseer.multi-account-agent-manager` | https://github.com/RationalSeer/omarchy-multi-account-agent-manager |
| `io.github.rodrigogbhs.omaopacity` | https://github.com/Rodrigogbhs/omaopacity, **+ patch** in [`plugins/omaopacity/`](plugins/omaopacity/) |
| `io.github.whiskeytangofussell.screensavermanager` | https://github.com/WhiskeyTangoFussell/omarchy-plugin-screensavermanager, **+ patch** in [`plugins/screensavermanager/`](plugins/screensavermanager/) |
| `simulnetdevice` | https://github.com/mattyd-ip/simulnetdevice |
| `tiertek.tekscan` | https://github.com/TierTek/omarchy-tekscan |
| `ucmz851.omasecurity` | https://github.com/idor777/omasecurity |
| `vesp.omasnitch` | https://github.com/ipvesp/Omasnitch |
| `workspace-gesture-switcher` | https://github.com/alexanderpuschkinberlin/workspace-gesture-switcher |
| `io.github.thisisgm.flea-shelf` | Comes with the `flea` package (no git checkout) |
| `kingof9x.dock` | This repo: [`plugins/kingof9x.dock/`](plugins/kingof9x.dock/) |

Which plugins are enabled, and where bar widgets sit, is in [`config/omarchy/shell.json`](config/omarchy/shell.json).

## Added 2026-12-12 (GPD setup)

| What | How | Why |
|---|---|---|
| `otf-opendyslexic-nerd` | pacman (extra) | Default text and terminal font, as on the GPD |
| `python-evdev` | pacman (extra) | [touch-gestures](../../tools/touch-gestures/) service |
| Rust (rustup, stable) | `curl https://sh.rustup.rs \| sh -s -- -y --profile minimal --no-modify-path` | Builds Toast and the theme-colour screensaver |
| `omarchy-launch-screensaver` (local build) | `cargo install` from `~/.local/src/omarchy-screensaver` + patch | [screensaver-theme-colors](../../tools/screensaver-theme-colors/) |
| Toast | `~/Applications/Toast-x86_64.AppImage` (private repo kingof9x/toast-rs) | Live visuals app |
| `kingof9x.weather`, `kingof9x.touch-tools` | This repo: [`plugins/`](../../plugins/) | GPD bar widgets |
