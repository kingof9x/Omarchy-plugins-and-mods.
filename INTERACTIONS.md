# How the pieces work together

Some plugins and tools only work fully with others, and several change the same files. This page lists every
connection, so you know what else to install, and what can break when you change or remove one piece.

## Map

```mermaid
flowchart LR
  subgraph Claude["Claude Code on the touchscreen"]
    CTT[claude-terminal-touch]
    CRIT[Claude Critter patch]
    PULSE[Claude Pulse patch]
    WAIT[kingof9x.claude-waiting]
  end
  subgraph Touch["Rotation and touch"]
    TOMB[kingof9x.tomb-stone]
    PINCH[gpd-pinch-zoom]
    INPUT[config: input.lua]
  end
  subgraph Saver["Screensaver"]
    SS[screensaver-theme-colors]
    MON[kingof9x.monitor]
    PATH[config: hyprland.lua PATH]
    MENU[config: omarchy-menu.jsonc]
  end
  subgraph Power["Power saver"]
    LOOK[power-saver-look.py]
    TWEAK[power-profile-tweaks]
  end
  THEME[afterburn-cyber-orange]
  CURSOR[cursor-fx / Afterburn]
  LOCK[lock-screen-toggle]
  HDMI[hdmi-capture glue]
  BIND[config: bindings.lua, looknfeel.lua]
  CLONES[power, weather, notifications clones]
  REAPPLY[reapply-plugin-customizations]
  BAR[config: shell.toml]
  DICT[kingof9x.dictate]

  CTT -- "claude-waiting IPC" --> CRIT
  CTT -. "same IPC, use one" .-> WAIT
  CRIT -- "openAt IPC" --> PULSE
  CRIT -- "cursor-fx.sh" --> CURSOR
  PINCH -- "touches on Claude windows" --> CTT
  TOMB -- "touch-transform file" --> INPUT
  TOMB -- "touch-transform file" --> PINCH
  SS --> PATH
  MON -- "toggles" --> SS
  MENU -- "toggles" --> SS
  MENU --> LOCK
  THEME -- "colours" --> SS
  THEME --> CURSOR
  LOOK -- "animations off" --> CRIT
  LOOK -. "same profile" .- TWEAK
  HDMI --> BIND
  REAPPLY --> CLONES
  BAR --> DICT
  BAR --> TOMB
  BAR --> CLONES
```

## 1. Claude Code on the touchscreen

**Pieces:** [claude-terminal-touch](claude-code/claude-terminal-touch/),
[Claude Critter patch](plugins/airtzro.claude-critter/), [Claude Pulse patch](plugins/io.github.iammhador.claude-pulse/),
[kingof9x.claude-waiting](plugins/kingof9x.claude-waiting/), [gpd-pinch-zoom](hardware/gpd-pocket-4/gpd-pinch-zoom/),
[kingof9x.dictate](plugins/kingof9x.dictate/).

- claude-terminal-touch shows a card for each question. When a card is hidden (tap outside, another window has
  focus, screen locked, full-screen app), it calls the **`claude-waiting` IPC target**:
  `omarchy-shell claude-waiting show|hide|policy|wait|opened|done|list|ping`.
- **Two plugins answer `claude-waiting`:** the patched critter (waving, bubble, queue) and `kingof9x.claude-waiting`
  (a plain icon, older). **Turn on only one.** The critter is the one in use; the widget is the fallback.
- A click on the critter calls **`omarchy-shell claude-pulse openAt <x> <width>`**, which only exists with the
  Pulse patch. Without Pulse the critter focuses Claude Code instead.
- The critter's right-click menu runs `cursor-fx.sh`, which needs **`cursor-fx`** from the Afterburn theme extras.
  Without it the menu row says the tool is missing.
- **Hooks in `~/.claude/settings.json`:** the critter's `install-hooks.sh` adds 11 hooks, and claude-terminal-touch
  adds its own (as a plugin). Both run on Stop: the critter watches for "Stop hook feedback" to show "thinking".
- **gpd-pinch-zoom** takes over touches on any window that runs `claude`: swipe = scroll, tap = click, pinch = zoom.
  claude-terminal-touch also zooms the terminal (Ctrl+= on a question, Ctrl+0 after). Both send the same keys.
- **Dictate** and the card's "Speak my answer" row both use Superwhisper.

## 2. Screen rotation and touch

**Pieces:** [kingof9x.tomb-stone](plugins/kingof9x.tomb-stone/), [config/hyprland/input.lua](config/hyprland/input.lua),
[gpd-pinch-zoom](hardware/gpd-pocket-4/gpd-pinch-zoom/), [gpd-touchpad-scroll](hardware/gpd-pocket-4/gpd-touchpad-scroll/), [gpd-boot](hardware/gpd-pocket-4/gpd-boot/).

- **Shared file:** `~/.local/state/kingof9x.tomb-stone/touch-transform` (one number, 0-3).
  - Written by the touch dock's rotate buttons (`helpers/rotate.sh`).
  - Read by `input.lua` when Hyprland loads, so the touchscreen stays turned with the screen.
  - Read by `pinch-zoom.py` at the start of every touch, to map finger positions.
- gpd-pinch-zoom **grabs** the touchscreen and sends other touches on through the virtual device
  `gpd-pocket-4-touchscreen`. Any Hyprland setting for the touchscreen (`input:touchdevice`) acts on that virtual
  device.
- gpd-touchpad-scroll does the same for the touchpad (virtual mouse `gpd-pocket-4-touchpad`), so set scroll
  direction globally, never per device.
- gpd-boot turns only the boot screen. The desktop's turn comes from Omarchy's monitor settings (transform 3).

## 3. Screensaver

**Pieces:** [screensaver-theme-colors](tools/screensaver-theme-colors/), [kingof9x.monitor](plugins/kingof9x.monitor/),
[config/hyprland/hyprland.lua](config/hyprland/hyprland.lua), [config/shell/omarchy-menu.jsonc](config/shell/omarchy-menu.jsonc),
[afterburn-cyber-orange](themes/afterburn-cyber-orange/).

- The local build lives in `~/.cargo/bin`. It only runs from the bar and the idle timer because of the **PATH block
  in `hyprland.lua`**. Remove both together.
- **Two places toggle it:** the display panel (kingof9x.monitor) and the System menu rows. Both use Omarchy's toggle
  flags `screensaver-off` and `screensaver-theme-colors-off`, so they always agree.
- Colours come from whichever theme is active.

## 4. Power saver

**Pieces:** [power-saver](tools/power-saver/) (`power-saver-look.py` and `power-profile-tweaks`),
[Claude Critter patch](plugins/airtzro.claude-critter/), [kingof9x.power](plugins/kingof9x.power/), the Afterburn theme.

- Both power-saver parts watch the same power profile, separately: one changes Hyprland, one changes kernel settings.
- When power-saver-look turns **animations off**, Omarchy reports reduced motion. The critter patch then keeps only
  its help mode moving; the other moods rest. On battery the critter stays in its bed.
- Afterburn's watcher turns the Ghostty cursor effect off in power-saver and back on after. The `cursor-fx` line in
  `~/.config/ghostty/config` therefore changes by itself; the critter's menu changes it too.
- kingof9x.power shows and switches the profile, which starts all of the above.

## 5. Lock screen, sleep and the fingerprint reader

**Pieces:** [lock-screen-toggle](tools/lock-screen-toggle/), [config/shell/omarchy-menu.jsonc](config/shell/omarchy-menu.jsonc),
[gpd-fingerprint](hardware/gpd-pocket-4/gpd-fingerprint/), [gpd-fan-boost](hardware/gpd-pocket-4/gpd-fan-boost/), the Afterburn theme.

- The toggle writes `idle.lock` in `~/.config/omarchy/shell.json`, a file the shell also rewrites from bar settings.
- It controls `omarchy-sleep-lock.service`, the lock before sleep. The menu rows show by the flag
  `~/.local/state/omarchy/toggles/lock-off`.
- The lock screen (Omarchy's, or `afterburn.lock` on Afterburn themes) starts fprintd on wake. The fingerprint sleep
  hook stops fprintd before sleep and, after hibernation, reconnects the reader before the lock screen uses it.
- The fan boost service also stops before sleep (firmware curve back) and starts again after.

## 6. Clones of Omarchy built-ins and updates

**Pieces:** [reapply-plugin-customizations](tools/reapply-plugin-customizations/), [kingof9x.power](plugins/kingof9x.power/),
[kingof9x.weather](plugins/kingof9x.weather/), [kingof9x.notifications](plugins/kingof9x.notifications/),
[kingof9x.monitor](plugins/kingof9x.monitor/).

- The post-update hook rebuilds power, weather and notifications from Omarchy's new built-in and applies each
  `customizations/changes.patch` again.
- **kingof9x.monitor has no `customizations/` folder**, so it does not get Omarchy's fixes. Same for `afterburn.lock`.
- The critter and Pulse patches are not covered by the hook. Apply them again after `omarchy plugin update`.

## 7. Bar size and font

**Pieces:** [config/shell/shell.toml](config/shell/shell.toml), [config/fonts](config/fonts/),
[kingof9x.dictate](plugins/kingof9x.dictate/), [kingof9x.tomb-stone](plugins/kingof9x.tomb-stone/),
[kingof9x.power](plugins/kingof9x.power/), [kingof9x.weather](plugins/kingof9x.weather/).

- `shell.toml` makes the bar touch-sized. The Dictate and touch dock buttons (~111 px) and the drawn battery follow
  `Style.bar.iconSize`, so they grow and shrink with it.
- The weather icon corrections are measured for **OpenDyslexicM Nerd Font Mono**. With another font, the
  corrections make the icon worse: use Omarchy's own weather widget then.

## 8. HDMI Capture

**Pieces:** [hdmi-capture](tools/hdmi-capture/), [config/hyprland/bindings.lua](config/hyprland/bindings.lua),
[config/hyprland/looknfeel.lua](config/hyprland/looknfeel.lua), the app's own repo.

- **Super+Esc** is replaced: it leaves full screen in HDMI Capture and opens the System menu everywhere else.
  If you don't use HDMI Capture, remove the rebind.

## 9. Windows VM

**Pieces:** [kingof9x.omawin](plugins/kingof9x.omawin/), [winplug](https://github.com/mechanicsunlocked/winplug)
(not in this repo).

- The USB page talks to winplug's daemon over `/run/winplug/winplug.sock` (`HelperLink.qml` is winplug's own).
  Without winplug the page is empty; the rest of Omawin works.

## Files more than one piece changes

| File | Changed by |
|---|---|
| `~/.config/hypr/input.lua` | GPD touch rotation, kingof9x.tomb-stone (reads its state file), Caps Lock = Super |
| `~/.config/hypr/hyprland.lua` | screensaver-theme-colors (PATH) |
| `~/.config/hypr/bindings.lua`, `looknfeel.lua` | hdmi-capture; `looknfeel.lua` also `cursor.no_warps` |
| `~/.config/omarchy/extensions/omarchy-menu.jsonc` | screensaver rows, lock-screen rows, task tool rows |
| `~/.config/omarchy/shell.json` | lock-screen-toggle (`idle.lock`), the bar's own settings, plugin placement |
| `~/.config/ghostty/config` | Afterburn cursor-fx, the critter's menu, Afterburn's power watcher |
| `~/.claude/settings.json` | Claude Critter hooks, claude-terminal-touch plugin |
| `~/.local/state/kingof9x.tomb-stone/touch-transform` | written by tomb-stone; read by input.lua and gpd-pinch-zoom |
