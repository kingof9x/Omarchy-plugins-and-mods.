# Omarchy plugins and mods

All of the things for [Omarchy](https://omarchy.org) that I have had built or modified, mostly on a **GPD Pocket 4**
running Omarchy 4.6 (Hyprland, Omarchy shell). Each plugin and tool has its own folder with a README.
Fixes for one laptop model only are in [`hardware/`](hardware/): the GPD Pocket 4 and the Google Pixelbook Go.

Many of these pieces work together or change the same files. **Read [INTERACTIONS.md](INTERACTIONS.md)** before
you install one on its own: it says what each piece needs, what it talks to, and which files are shared.

## What is here

**Kind:** *own* = written from scratch · *clone* = copy of an Omarchy built-in with changes · *modified* = copy of
someone else's plugin with changes · *patch* = only the change; get the original from upstream.

### Bar plugins (`plugins/`)

Install a plugin folder in `~/.config/omarchy/plugins/`, then run `omarchy restart shell`.

| Folder | Kind | What it does |
|---|---|---|
| [kingof9x.dictate](plugins/kingof9x.dictate/) | own | Mic button: tap to dictate with Superwhisper into the focused window |
| [kingof9x.git-history](plugins/kingof9x.git-history/) | own | Change History: git log of the system's config repos, undo with revert, installed-software list, and the GitHub tab that keeps this repo up to date |
| [kingof9x.claude-waiting](plugins/kingof9x.claude-waiting/) | own | Icon while a Claude touch question is hidden (fallback for the critter patch) |
| [kingof9x.tomb-stone](plugins/kingof9x.tomb-stone/) | modified (djc's Tomb Stone) | Touch dock with a bar button, pin, hide and screen + touch rotation |
| [kingof9x.omawin](plugins/kingof9x.omawin/) | modified (Omawin) | Windows VM from the bar, plus a USB passthrough page (winplug) |
| [kingof9x.monitor](plugins/kingof9x.monitor/) | clone | Display panel with a Screensaver section |
| [kingof9x.power](plugins/kingof9x.power/) | clone | Drawn battery icon that drains and changes colour |
| [kingof9x.weather](plugins/kingof9x.weather/) | clone | Weather icon corrected for the OpenDyslexic font |
| [kingof9x.notifications](plugins/kingof9x.notifications/) | clone | Notifications with a close mark you can tap |
| [airtzro.claude-critter](plugins/airtzro.claude-critter/) | patch | Critter that waves for help when a Claude question waits, queue, opens Pulse |
| [io.github.iammhador.claude-pulse](plugins/io.github.iammhador.claude-pulse/) | patch | Lets the critter open the Pulse panel under itself |
| [nynex](plugins/nynex/) | own (app in its own repo) | Pixel-art / ASCII landscapes from your photos as the screensaver and a live wallpaper. Not a bar plugin: install it with its `install.sh`. Made on the Pixelbook Go |

### Claude Code (`claude-code/`)

| Folder | Kind | What it does |
|---|---|---|
| [claude-terminal-touch](claude-code/claude-terminal-touch/) | own | Answer Claude Code's questions and approvals by tapping a card |

### Tools (`tools/`)

| Folder | Kind | What it does | Root |
|---|---|---|---|
| [power-saver](tools/power-saver/) | own | 60 Hz, no blur/animations and kernel power settings in power-saver | partly |
| [screensaver-theme-colors](tools/screensaver-theme-colors/) | patch (omarchy-screensaver) | Screensaver effects in the theme's colours | no |
| [lock-screen-toggle](tools/lock-screen-toggle/) | own | Turn automatic locking off and on from the System menu | no |
| [run-appimage](tools/run-appimage/) | own | Double-click an AppImage to run it | no |
| [reapply-plugin-customizations](tools/reapply-plugin-customizations/) | own | After an update, rebuild the clones and apply their patches again | no |
| [hdmi-capture](tools/hdmi-capture/) | own (own repo) | Desktop glue for the HDMI Capture app | no |
| [wine-led-software](tools/wine-led-software/) | own (guide + scripts) | Brompton Tessera Remote and NovaStar NovaLCT (Windows LED-processor apps) under Wine with Bottles: install steps, fixes, launchers | firewall only |

### Hardware (`hardware/`)

Fixes for one laptop model. Don't install them on other hardware.

**[GPD Pocket 4](hardware/gpd-pocket-4/)** (AMD, panel turned 270°):

| Folder | Kind | What it does | Root |
|---|---|---|---|
| [gpd-pinch-zoom](hardware/gpd-pocket-4/gpd-pinch-zoom/) | own | Touchscreen: pinch zooms terminals; swipe and tap for Claude Code | yes |
| [gpd-touchpad-scroll](hardware/gpd-pocket-4/gpd-touchpad-scroll/) | own | Fixes the GPD touchpad's backwards scroll | yes |
| [gpd-fan-boost](hardware/gpd-pocket-4/gpd-fan-boost/) | own | Faster fan when the CPU is hot | yes |
| [gpd-fingerprint](hardware/gpd-pocket-4/gpd-fingerprint/) | own + edited PKGBUILD | FocalTech reader: driver, no autosuspend, fix after hibernation | yes |
| [gpd-boot](hardware/gpd-pocket-4/gpd-boot/) | own | Boot screen and LUKS prompt the right way up | yes |

**[Google Pixelbook Go](hardware/pixelbook-go/)** (Intel, board Atlas): how to install Omarchy without a glitched
screen. Ventoy files to boot the installer with `nomodeset`, kernel options for `i915`, the LTS kernel, the boot
splash fix and a checklist of what works. Was the separate repo `omarchy-pixelbook-go`; its history is kept here.
Also the customizations made on the Pixelbook after the install: audio (Pro Audio profile), thermald config,
keyboard backlight, Hyprland and browser config, the `kingof9x.dock` clone and two plugin patches.

### Themes and config

| Folder | What it is |
|---|---|
| [themes/afterburn-cyber-orange](themes/afterburn-cyber-orange/) | Orange edition of the Afterburn theme, its cursor effect and two patches to Afterburn |
| [themes/afterburn-hack-the-planet](themes/afterburn-hack-the-planet/) | Hack the Planet as an Afterburn edition: eased border turn (turns on AC, still on battery), glitch cursor effect, live circuit wallpaper, three patches to Afterburn |
| [themes/hack-the-planet](themes/hack-the-planet/) | Neon orange and purple *Hackers* theme with its wallpaper, NYNEX.OS login and boot screens, and screensaver |
| [config/](config/) | Hyprland, shell, menu and font config with the changes the tools above need |

## Keeping this repo up to date

The **GitHub** tab of [Change History](plugins/kingof9x.git-history/#github-tab-keeps-this-repo-up-to-date)
copies every item again from the machine, finds new ones, removes private words, scans for secrets and opens a
pull request. [`sync/sources.tsv`](sync/sources.tsv) says where each item comes from.

## Not in this repo

- **HDMI Capture app**: own repo, <https://github.com/kingof9x/omarchy-capture-card>.
- **Unchanged third-party plugins** I use: Plugin Manager (juancasanueva), djc's Tomb Stone (the original),
  Superwhisper's panel, Afterburn's lock screen clone, and `owe`'s theme hook.
- **The task / undo tool** (`tasks`, `undo-task`, `redo-task`, `snapshot-note`): still being built.
- Anything with passwords or machine-only state: Windows VM credentials, `docker-compose.yml`, weather location,
  WirePlumber volumes, the hibernation `resume_offset`.

## Warning

These are made for one machine (GPD Pocket 4, AMD, Omarchy 4.6). The `hardware/gpd-pocket-4/` services grab input devices
and control the fan: read them before you install them on other hardware. Clones of Omarchy built-ins don't
get Omarchy's fixes; see each folder's notes.
