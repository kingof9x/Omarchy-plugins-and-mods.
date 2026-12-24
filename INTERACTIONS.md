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
    TOMB[kingof9x.touch-tools]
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

**Pieces:** [kingof9x.touch-tools](plugins/kingof9x.touch-tools/), [config/hyprland/input.lua](config/hyprland/input.lua),
[gpd-pinch-zoom](hardware/gpd-pocket-4/gpd-pinch-zoom/), [gpd-touchpad-scroll](hardware/gpd-pocket-4/gpd-touchpad-scroll/), [gpd-boot](hardware/gpd-pocket-4/gpd-boot/).

- **Shared file:** `~/.local/state/kingof9x.touch-tools/touch-transform` (one number, 0-3).
  - Written by the touch dock's rotate buttons (`helpers/rotate.sh`).
  - Read by `input.lua` when Hyprland loads, so the touchscreen stays turned with the screen.
  - Read by `pinch-zoom.py` at the start of every touch, to map finger positions. (Its path was fixed on
    2026-12-13 after the rename; [tools/touch-gestures](tools/touch-gestures/) still uses the old one.)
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
[kingof9x.monitor](plugins/kingof9x.monitor/), [kingof9x.menu](plugins/kingof9x.menu/),
[afterburn.lock](plugins/afterburn.lock/), the Pixelbook's [kingof9x.dock](hardware/pixelbook-go/plugins/kingof9x.dock/).

- The post-update hook rebuilds them from Omarchy's new built-in and applies each `customizations/changes.patch` again.
  Steps for an update: [UPDATING.md](UPDATING.md).
- `plugins/kingof9x.dock` (GPD, not in use) is not covered.
- The critter and Pulse patches are not covered by the hook. Apply them again after `omarchy plugin update`.

## 7. Bar size and font

**Pieces:** [config/shell/shell.toml](config/shell/shell.toml), [config/fonts](config/fonts/),
[kingof9x.dictate](plugins/kingof9x.dictate/), [kingof9x.touch-tools](plugins/kingof9x.touch-tools/),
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
(upstream; the GPD's settings are in [tools/winplug](tools/winplug/)).

- The USB page talks to winplug's daemon over `/run/winplug/winplug.sock` (`HelperLink.qml` is winplug's own).
  Without winplug the page is empty; the rest of Omawin works.

## 10. Touch-friendly setup (OS, bar, terminal, Claude)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: one list of every change made for touch, so another machine
can get all of them. -->

The GPD Pocket 4 is used mostly with a finger. These are all the changes made for that, by layer. Each one is in
this repo. **GPD** = only for the GPD's hardware; the rest works on any touchscreen laptop.

| Layer | Change | Where in this repo | GPD |
|---|---|---|---|
| Input | Touchscreen turned with the portrait panel (`touchdevice` transform 3 on `eDP-1`), kept after a reload from Touch Tools' `touch-transform` file | [config/hyprland/input.lua](config/hyprland/input.lua) | yes |
| Input | Touch service: in Claude Code windows swipe = scroll, tap = click, pinch = zoom; other touches pass through | [gpd-pinch-zoom](hardware/gpd-pocket-4/gpd-pinch-zoom/) (GPD), [tools/touch-gestures](tools/touch-gestures/) (finds the hardware by itself) | yes / no |
| Input | Touch scroll speed for Claude Code windows (`step = 0.04`) | [gpd-touch-scroll.conf](hardware/gpd-pocket-4/gpd-pinch-zoom/gpd-touch-scroll.conf) → `~/.config/` | yes |
| Input | Touchpad scroll direction fixed (so the global scroll setting is right for touch and touchpad alike) | [gpd-touchpad-scroll](hardware/gpd-pocket-4/gpd-touchpad-scroll/) | yes |
| Input | Gestures, udev, hwdb, libinput quirks: **none changed**. The touchpad and three-finger gestures are Omarchy's defaults (`input.lua` only has commented examples). The only udev rule, `61-focaltech-no-autosuspend.rules`, is for the fingerprint reader | — | — |
| Bar | Touch-sized bar: bigger icons and slots, 1.3x spacing, base font 11 | [config/shell/shell.toml](config/shell/shell.toml) | no |
| Bar | Big touch buttons (Touch Tools, Dictate, ~111 px each) first on the right, then a 160 px spacer so they are apart from the small icons | [config/shell/shell.json](config/shell/shell.json) (`bar.layout.right`) | no |
| Bar | Touch dock at the top edge: launcher, workspaces, rotate, layout, tablet mode, lock, battery. **Pin** reserves its space, pins the app dock and makes the bar about 1.5 times bigger | [plugins/kingof9x.touch-tools](plugins/kingof9x.touch-tools/) | rotation: yes |
| Bar | Tap-to-dictate button (Superwhisper) | [plugins/kingof9x.dictate](plugins/kingof9x.dictate/) | no |
| Bar | Notifications with a close mark you can tap | [plugins/kingof9x.notifications](plugins/kingof9x.notifications/) | no |
| Bar | Omarchy menu lists scroll with a finger drag | [plugins/kingof9x.menu](plugins/kingof9x.menu/) | no |
| Dock | Built-in `omarchy.dock` at the bottom with pinned apps (`dock` in `shell.json`); Touch Tools' Pin keeps it out and windows off it (`helpers/dock-pin.sh`) | [config/shell/shell.json](config/shell/shell.json), [kingof9x.touch-tools](plugins/kingof9x.touch-tools/) | no |
| Dock | Touch-scrolling app grid. **Not in use**: it is in the dock clone, which lost its pins | [plugins/kingof9x.dock](plugins/kingof9x.dock/) | no |
| Terminal | Ghostty: `mouse-scroll-multiplier = precision:50,discrete:1` (fast finger scroll, one line per wheel step from the touch service); large bold title bar with the session name | [config/ghostty](config/ghostty/README.md) | no |
| Claude | Questions and approvals as big touch cards; the terminal zooms in on a question and back after | [claude-code/claude-terminal-touch](claude-code/claude-terminal-touch/), on/off switch [plugins/kingof9x.claude-touch](plugins/kingof9x.claude-touch/) | no |
| Claude | Claude Critter waves with a "need your help" bubble; tap it to open the waiting card | [plugins/airtzro.claude-critter](plugins/airtzro.claude-critter/) | no |
| Claude | Rule: every question goes through the question tool, so the card shows real buttons and not a guessed Yes / No | [claude-code/config/claude-code.md](claude-code/config/claude-code.md) | no |
| Claude | Hooks that feed the critter and the cards | [claude-code/config/settings.json](claude-code/config/settings.json) | no |

**How they connect:** the touch service decides who gets a touch (Claude Code window or not), so Ghostty's scroll
setting and the touch scroll speed act together: change one and check the other. Touch Tools writes the rotation
that `input.lua` and the touch service read (section 2). Pinning Touch Tools changes the bar size from
`shell.toml` and the dock from `shell.json` while it is pinned. The cards, the critter and the question rule all
belong to section 1.

**On another touchscreen laptop:** take every row without "yes". Use [tools/touch-gestures](tools/touch-gestures/)
instead of gpd-pinch-zoom, leave out the `touchdevice` block in `input.lua` if the touchscreen already matches the
panel, and set Touch Tools' `output` to your panel.

## Files more than one piece changes

| File | Changed by |
|---|---|
| `~/.config/hypr/input.lua` | GPD touch rotation, kingof9x.touch-tools (reads its state file), Caps Lock = Super |
| `~/.config/hypr/hyprland.lua` | screensaver-theme-colors (PATH) |
| `~/.config/hypr/bindings.lua`, `looknfeel.lua` | hdmi-capture; `looknfeel.lua` also `cursor.no_warps` |
| `~/.config/omarchy/extensions/omarchy-menu.jsonc` | screensaver rows, lock-screen rows, task tool rows |
| `~/.config/omarchy/shell.json` | lock-screen-toggle (`idle.lock`), the bar's own settings, plugin placement; copy in [config/shell/shell.json](config/shell/shell.json) |
| `~/.config/ghostty/config` | Afterburn cursor-fx, the critter's menu, Afterburn's power watcher; copy in [config/ghostty](config/ghostty/) |
| `~/.claude/settings.json` | Claude Critter hooks, claude-terminal-touch plugin, Change History hooks; copy in [claude-code/config](claude-code/config/) |
| `~/.local/state/kingof9x.touch-tools/touch-transform` | written by touch-tools; read by input.lua and gpd-pinch-zoom |
