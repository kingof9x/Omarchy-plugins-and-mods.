# Ghostty (`~/.config/ghostty/`)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: Ghostty's config, shaders and cursor effects were not in
the repo, so the Pixelbook Go could not copy them. -->

Ghostty is the GPD's default terminal, and here it runs only the agent windows (Claude Code). The whole folder is
copied by the sync: `config`, `cursor-effects/` and `shaders/`. `ghostty.css.tpl` is the one file from somewhere else
(see the table).

## Install

```bash
cp -r config/ghostty/config config/ghostty/cursor-effects config/ghostty/shaders ~/.config/ghostty/
cp config/ghostty/ghostty.css.tpl ~/.config/omarchy/themed/
omarchy theme set "$(omarchy theme current)"     # renders ghostty.css from the template
```

Ghostty reloads its config by itself (or press `ctrl+shift+,`).

## Where each line of `config` came from

| Lines | From |
|---|---|
| `config-file = ?"…/theme/ghostty.conf"`, `font-style`, `window-theme`, `window-padding-x/y = 14`, `confirm-close-surface`, `resize-overlay`, `gtk-toolbar-style`, `cursor-style*`, `shell-integration-features`, the `shift+insert`, `control+insert`, `shift+enter`, `alt+shift+enter` and `resize_split` keybinds, `async-backend` | **Omarchy default** (`/usr/share/omarchy/config/ghostty/config`), unchanged |
| `font-family = "OpenDyslexicM Nerd Font Mono"`, `font-size = 8` | **`omarchy font set`** and the font size, by hand (default: JetBrainsMono Nerd Font, 9). The same font is set in Alacritty, foot and Kitty |
| `keybind = ctrl+enter=csi:13;5u` | **By hand** (Claude Code session, 2026-12-10): sends Ctrl+Enter to Claude Code, which uses it to send a queued message |
| `mouse-scroll-multiplier = precision:50,discrete:1` | **By hand** (2026-12-10, default 0.95): fast touch and touchpad scrolling, one line per wheel step, because [gpd-pinch-zoom](../../hardware/gpd-pocket-4/gpd-pinch-zoom/) sends wheel steps to Claude Code. **Touch-friendly** |
| `config-file = cursor-effects/<effect>.conf` and the comment block above it | **cursor-fx** (installed by Afterburn, see below). `cursor-fx <name>` writes this line; `cursor-fx toggle` turns it into `# cursor-fx-last = <effect>` and back. The theme's power function runs `cursor-fx toggle` when the power source changes, so the repo copy shows whichever state the machine was in at sync time |
| `window-decoration = client`, `gtk-custom-css = ?…/theme/ghostty.css` | **By hand** (2026-12-09): a title bar with the window title (Claude Code's session name) large and bold, and a thicker floating progress bar, in the theme's colours. The CSS comes from `ghostty.css.tpl` |

`gtk-custom-css` has the full path `/home/kingof9x/…`: change it to your home folder on another machine.

## Other files

| File | From |
|---|---|
| `shaders/*-cursor.glsl`, `cursor-effects/*.conf` (aurora, cyber, embers, fireworks, glitch, hologram, katana, lightning, mecha, neon, phosphor, shockwave, teleport) | **cursor-fx** installer: ghostty-cursor-fx by Avarce (MIT), from the mirror <https://github.com/SilverWulf212/ghostty-cursor-fx>, pinned and run by Afterburn's `extras/install.sh` |
| `cursor-effects/.installed-defaults.json` | **cursor-fx**: its record of the files it installed, so it can tell your edits from its own on an update |
| `cursor-effects/cyber-orange.conf`, `shaders/cyber-orange-cursor.glsl` | **This repo**: the [afterburn-cyber-orange](../../themes/afterburn-cyber-orange/) theme's effect (also kept in that folder) |
| `cursor-effects/hack-the-planet.conf`, `shaders/hack-the-planet-cursor.glsl` | **Afterburn Hack the Planet** edition (2026-12-12, glitch effect in the Hack the Planet colours) |
| `ghostty.css.tpl` (on the machine: `~/.config/omarchy/themed/ghostty.css.tpl`) | **By hand** (2026-12-09). Omarchy renders it on every theme change into `~/.local/state/omarchy/current/theme/ghostty.css` |

`cursor-effects/embers.conf` is on the machine but not in the repo: the sync leaves out every `embers.*` file
(it is meant for the lock screen's ember frames). cursor-fx installs it again.

## How cursor-fx was installed

Afterburn's `extras/install.sh` (theme at `~/.config/omarchy/themes/afterburn`,
<https://github.com/silverwulf212/omarchy-afterburn-theme>) did it all:

- cloned ghostty-cursor-fx to `~/.local/share/afterburn/ghostty-cursor-fx` and ran its installer, which wrote
  `~/.local/bin/cursor-fx`, `shaders/` and `cursor-effects/`;
- added `~/.config/omarchy/hooks/theme-set.d/50-afterburn-extras` (sets the theme's effect on a theme change);
- with the optional "subtle pack": `~/.local/bin/afterburn`, `afterburn-watch` and the user service
  `afterburn-watch.service`, two guarded lines in `~/.bashrc` (see [config/bash](../bash/)), and the red
  `error_symbol` in `starship.toml` (see [config/starship](../starship/)).

So on a new machine: install the Afterburn theme, run its `extras/install.sh`, then copy this folder over the result.

## Hardware-specific

No. Font size 8 suits the GPD's small 8.8" screen; on a bigger screen use `omarchy font size` or change `font-size`.
