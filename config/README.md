# Config files

Copies of the user config files that hold changes. Most of each file is Omarchy's stock comments; the table lists
the parts that were added. **Don't copy a whole file over your own**: copy the parts you want.

| File | Goes in | What was added | Used by |
|---|---|---|---|
| `hyprland/hyprland.lua` | `~/.config/hypr/` | PATH block at the end: `~/.cargo/bin` first | [screensaver-theme-colors](../tools/screensaver-theme-colors/) |
| `hyprland/input.lua` | `~/.config/hypr/` | Touchscreen turned with the panel (transform 3); reads the touch dock's `touch-transform`; Caps Lock = Super | [kingof9x.touch-tools](../plugins/kingof9x.touch-tools/), GPD Pocket 4 |
| `hyprland/monitors.lua` | `~/.config/hypr/` | 2 px reserved above the bar on eDP-1 | bar sizing |
| `hyprland/bindings.lua` | `~/.config/hypr/` | Super+Esc: leave HDMI Capture full screen, else System menu | [hdmi-capture](../tools/hdmi-capture/) |
| `hyprland/looknfeel.lua` | `~/.config/hypr/` | HDMI Capture floats; `cursor.no_warps` (pointer stays put on focus change) | [hdmi-capture](../tools/hdmi-capture/) |
| `hyprland/autostart.lua` | `~/.config/hypr/` | Starts `power-saver-look.py` (fix the `/home/kingof9x` path for your user) | [power-saver](../tools/power-saver/) |
| `shell/shell.toml` | `~/.config/omarchy/` | Touch-sized bar (`[bar]` sizes), font base size, 1.3x spacing | all bar plugins |
| `shell/omarchy-menu.jsonc` | `~/.config/omarchy/extensions/` | System menu rows: screensaver on/off, lock screen on/off, snapshot/undo/redo task | [screensaver-theme-colors](../tools/screensaver-theme-colors/), [lock-screen-toggle](../tools/lock-screen-toggle/) |
| `fonts/60-opendyslexic.conf` | `~/.config/fontconfig/conf.d/` | OpenDyslexic for sans-serif, serif and system-ui (needs `otf-opendyslexic-nerd`) | everything |
| `shell/shell.json` | `~/.config/omarchy/` | **The GPD's whole bar layout** (2026-12-12): every widget and its side, the touch buttons first on the right with a 160 px spacer, `disabledPlugins` for the built-ins that clones replace, `cloneSourceRestores`, idle times (screensaver 150 s, lock 300 s), dock pins and position, Touch Tools settings. Plugins: [plugins/README.md](../plugins/README.md) | every bar plugin |
| `shell/defaults/agent`, `shell/defaults/dictation` | `~/.config/omarchy/defaults/` | `claude` and `superwhisper`: the same as `omarchy default agent claude` and the dictation default | Claude Code, Superwhisper |
| `ghostty/` | `~/.config/ghostty/` | Font, scroll speed, Ctrl+Enter, title bar, cursor effects. Line by line: [ghostty/README.md](ghostty/README.md) | Claude Code windows |
| `branding/about.txt`, `branding/screensaver.txt` | `~/.config/omarchy/branding/` | ASCII art for the About screen and the screensaver | screensaver |
| `icons/papercraft/*.svg.tpl` | `~/.config/omarchy/icons/papercraft/` | Claude agent icons for the Papercraft icon theme, coloured by the theme | dock, launcher |
| `fonts/fonts.conf` | `~/.config/fontconfig/` | OpenDyslexicM Nerd Font Mono first for `monospace` | terminals, editors |
| `bash/bashrc` | `~/.bashrc` | `. "$HOME/.cargo/env"` (local Rust builds first) and two guarded lines that Afterburn's installer added (cursor-fx Enter effect, red prompt on a failed command) | [screensaver-theme-colors](../tools/screensaver-theme-colors/), cursor-fx |
| `starship/starship.toml` | `~/.config/` | `error_symbol` red `❯` instead of cyan `✗`, written by Afterburn's installer | prompt |
| `apps/mimeapps.list`, `apps/xdg-terminals.list` | `~/.config/` | Chrome for the web, `run-appimage` for AppImages and executables, Superwhisper and Claude links; Ghostty as the terminal. Better made with `omarchy default browser/terminal` | [run-appimage](../tools/run-appimage/) |
| `apps/AMD Monitor.desktop`, `apps/Tattoy.desktop` | `~/.local/share/applications/` | Launchers for `amdtop` and `tattoy` (AUR packages, see [PACKAGES.md](../hardware/gpd-pocket-4/PACKAGES.md)) | launcher |

The **Take Snapshot / Undo a Task / Redo a Task** menu rows (and the rules in
[claude-code/config/CLAUDE.md](../claude-code/config/CLAUDE.md)) call `snapshot-note`, `undo-task` and `redo-task`
from a task tool that is still being built. It is not in this repo yet; remove those rows if you don't have it.

After an edit: `hyprctl configerrors` should be empty, and `omarchy restart shell` for the bar.

## Hardware-specific parts (added 2026-12-12)

These files were made on the **GPD Pocket 4** (AMD, 8.8" portrait panel turned to landscape, 144 Hz). Most of each
file works anywhere; the lines below do not. Copying them unchanged to another laptop can turn the touchscreen
sideways or target a monitor that isn't there. The **Pixelbook Go** column says what was done there on 2026-12-12.

| File | GPD-only part | What to change on other hardware | Pixelbook Go |
|---|---|---|---|
| `hyprland/input.lua` | `touchdevice = { transform = 3, output = "eDP-1" }` | `transform` is the touchscreen's turn relative to the panel. 3 is right only for a natively portrait panel turned 270° (GPD). Landscape panels: leave the block out (or 0). `output`: your panel's name from `hyprctl monitors` | Left out: the touchscreen already matches the panel |
| `hyprland/input.lua` | the `touch-transform` reader block | Only does something with the [touch-tools](../plugins/kingof9x.touch-tools/) dock's rotate buttons; change `output` to your panel | Left out (clamshell, no rotation) |
| `hyprland/input.lua` | `kb_options = "caps:super"` | Not hardware-bound; a preference for keyboards with Caps Lock | Left out: the Pixelbook's Everything key is already Super |
| `hyprland/monitors.lua` | `output = "eDP-1", mode = "preferred"` | Panel name and mode come from `hyprctl monitors`. Keep the `reserved_area` (2 px above the touch-sized bar) on your own panel line | Kept its own `3840x2160@60`, scale 2, added `reserved_area` |
| `hyprland/autostart.lua` | `/home/kingof9x/...` path | Use `os.getenv("HOME") .. "/.config/hypr/power-saver-look.py"` | Done that way |
| `hyprland/hyprland.lua` | none (PATH block works anywhere) | — | Added; replaces nynex as the screensaver |
| `hyprland/bindings.lua`, `looknfeel.lua` | none (HDMI Capture rules) | Only useful with the HDMI Capture app | — |
| `shell/shell.toml` | none, but sizes are pixels | `[bar]` sizes are logical pixels. The GPD and the Pixelbook Go (4K at scale 2) have about the same logical pixel density, so the same numbers give the same physical bar. On a screen with very different density, scale the `[bar]` numbers by the density ratio | Same values, `base-size` 11 |
| `shell/shell.json` | `kingof9x.touch-tools` `output = "eDP-1"`; `omarchy.mv7plus` (a Shure MV7+ microphone); `kingof9x.omawin` (Windows VM) | Set `output` to your panel. Remove widgets for hardware you don't have. The `PST8PDT` clock and the dock pins are preferences | Has its own: [hardware/pixelbook-go/config/omarchy/shell.json](../hardware/pixelbook-go/config/omarchy/shell.json) |
| `ghostty/config`, terminal fonts | `font-size = 8` | A preference for the GPD's 8.8" screen; use 9 or more on a bigger screen | — |
| `bash/bashrc`, `starship/starship.toml`, `apps/*`, `branding/*`, `icons/*`, `fonts/fonts.conf`, `shell/defaults/*` | none | — | — |

**Why the comments are here and not in the files:** `sync/sources.tsv` copies these files from the GPD into the
repo, so comments added only in the repo copies would be lost at the next sync. To have them in the files too,
add them on the GPD.


## Changed only through Omarchy commands (not copied)

- Alacritty, foot and Kitty: only the font (OpenDyslexicM Nerd Font Mono, size 8). Run
  `omarchy font set "OpenDyslexicM Nerd Font Mono"` and set the size; do not copy their config files.
- `~/.config/hypr/hyprsunset.conf`, `xdph.conf`, `.luarc.json`: the same as Omarchy's defaults.
- `~/.config/hypr/tombstone-devices.lua`: written by the Touch Tools rotate helper, read by nothing. Not needed.
- `~/.config/omarchy/agent-local/key`: a secret key for Omarchy's local AI agent. **Never** copied to this repo.
- `~/.config/windows/krb5.conf`: written by Omarchy's Windows VM setup.
