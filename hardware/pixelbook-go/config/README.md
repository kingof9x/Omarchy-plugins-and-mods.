# Pixelbook Go: desktop config

Copied from the Pixelbook Go (NYNEX) on 2026-12-11. These are the **Pixelbook's** files; the GPD Pocket 4's are
in the repo's top-level [`config/`](../../../config/). Don't copy them over each other: merge the blocks you want.

| File | Goes to | Pixelbook-specific parts |
|---|---|---|
| `hyprland/hyprland.lua` | `~/.config/hypr/` | Loads `hypr.led-software` at the end (Wine LED apps) |
| `hyprland/monitors.lua` | `~/.config/hypr/` | 4K panel `eDP-1` at 3840x2160@60, scale 2, `GDK_SCALE=2` |
| `hyprland/input.lua` | `~/.config/hypr/` | `repeat_delay` 500 / `repeat_rate` 30, touchpad `scroll_factor` 0.2, terminals 0.75, 3-finger workspace swipe |
| `hyprland/looknfeel.lua` | `~/.config/hypr/` | No cursor warping on focus or workspace change |
| `hyprland/bindings.lua` | `~/.config/hypr/` | Brightness keys → `brightness-with-keyboard`; Overview key (`XF86LaunchA`) and F4 → Birdseye; 3-finger up/down → Birdseye; flea file manager |
| `hyprland/autostart.lua` | `~/.config/hypr/` | `screensaver-hide-bar` (the line is in twice on the machine), and `kbd-backlight-resume-watch` (**added in this repo 2026-12-11**, not yet on the machine) |
| `hyprland/led-software.lua` | `~/.config/hypr/` | Window rules for the Wine LED apps, see [tools/wine-led-software](../../../tools/wine-led-software/) |
| `chromium/chrome-flags.conf`, `chromium-flags.conf` | `~/.config/` | VA-API hardware video decode/encode features for the UHD 615, and loads the `disable-av1` extension (see [`../browser-extensions/`](../browser-extensions/)). **The extension path contains the home folder: change it for another user** |
| `nautilus/forward_key.py` | `~/.local/share/nautilus-python/extensions/` | The 2nd top-row key (refresh icon, `XF86Reload`) and F2 = Forward in Files |
| `bin/screensaver-hide-bar` | `~/.local/bin/` | Hides the bar while the screensaver shows (Omarchy 4.5 opens it on a special workspace, so the bar stayed on top). Needs `socat` and `jq`. Remove once Omarchy fixes it |

After editing Hyprland files: `hyprctl reload && hyprctl configerrors` (must print nothing).

Also set on this machine during the performance work (2026-11-06): window/bar opacity to opaque and
animations off, because blur at 4K on the UHD 615 cost a lot of GPU time.

## Added 2026-12-11 (for a full rebuild)

| File | Goes to | What it is |
|---|---|---|
| `keyd/default.conf` | `/etc/keyd/default.conf` (root) | Shift+Backspace = Delete (the keyboard has no Delete key). Then `sudo systemctl enable --now keyd` |
| `bash/bashrc`, `bash/bash_profile` | `~/.bashrc`, `~/.bash_profile` | Omarchy's default plus `alias hx=helix`, VTE cwd reporting for Tilix, and Bun on `PATH` |
| `omarchy/shell.json` | `~/.config/omarchy/shell.json` | Enabled/disabled plugins, bar layout, dock pins, idle timers. Restore **after** installing the plugins |
| `omarchy/shell.toml` | `~/.config/omarchy/shell.toml` | Shell font size 9 |
| `omarchy/omarchy-menu.jsonc` | `~/.config/omarchy/extensions/omarchy-menu.jsonc` | Menu additions: Plugin Library, Screensaver Manager, LED Software, Tilix/Terminator/Hackers as default-terminal choices |
| `omarchy/screensaver-manager.json` | `~/.config/omarchy/screensaver-manager.json` | Screensaver Manager settings and custom screensavers (see `../extras/`) |
| `omarchy/branding/*.txt` | `~/.config/omarchy/branding/` | ASCII art for About and the screensaver (`about.txt` is the NYNEX floppy logo, also the **fastfetch logo**) |
| `fastfetch/config.jsonc` | `/etc/fastfetch/config.jsonc` (root) | Fastfetch config: the logo from `about.txt` drawn in orange, and the OS line `NYNEX.OS (Omarchy <version>)`. Belongs to `omarchy-settings`, so updates can replace it; see [the theme's fastfetch README](../extras/themes/hack-the-planet/fastfetch/README.md) |
| `mise/config.toml` | `~/.config/mise/config.toml` | Adds the Gemini CLI; then `mise install` |
| `applications/*.desktop` | `~/.local/share/applications/` | Custom launchers: Blanc, Hackers (Gibson), music (youtube-music-cli), Task Manager (bpytop), Claude Code, and two web apps (Plugin Library, screensaver text art generator). `claude-code.desktop` has the home path written out; change it for another user |
