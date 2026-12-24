# Omarchy plugins and mods

All of the things for [Omarchy](https://omarchy.org) that I have had built or modified, mostly on a **GPD Pocket 4**
running Omarchy 4.6 (Hyprland, Omarchy shell). Each plugin and tool has its own folder with a README.
Fixes for one laptop model only are in [`hardware/`](hardware/): the GPD Pocket 4 and the Google Pixelbook Go.

Many of these pieces work together or change the same files. **Read [INTERACTIONS.md](INTERACTIONS.md)** before
you install one on its own: it says what each piece needs, what it talks to, and which files are shared.

**Updating Omarchy?** Read [UPDATING.md](UPDATING.md) first.

## Restore on another machine

<!-- 2026-12-12, Claude Code session, asked by kingof9x: one easy, safe command (first use: the Pixelbook). -->

```bash
git clone https://github.com/kingof9x/Omarchy-plugins-and-mods. ~/Work/omarchy-plugins-and-mods
cd ~/Work/omarchy-plugins-and-mods
./restore            # shows the plan; changes nothing
./restore --apply    # does it, with backups and an undo script
omarchy restart shell
```

[`restore`](restore) puts the GPD Pocket 4's plugins, bar widgets, Ghostty, Claude Code hooks and settings, and
the user-level tools on this machine. It is safe on a machine with its own boot fixes (like the Pixelbook Go):

- It writes **only inside your home folder** and never runs `sudo`: no `/etc`, `/boot`, kernel options, Limine,
  mkinitcpio, keyd, thermald or system services. Root items are only listed, with the README to read.
- It never touches `~/.config/hypr/*.lua` or `shell.toml` (panel, scale, touchpad, bar size).
- It **adds to** your bar layout (`shell.json`) and Claude Code `settings.json`; it does not replace them. A clone
  takes the place of the built-in it replaces (for example `kingof9x.menu` for `omarchy.menu`).
- It keeps your own plugins (for example the Pixelbook's `kingof9x.dock`), git-cloned plugins with their own
  state, and config files you changed (`--overwrite-config` replaces those, with backups).
- `--packages` also installs the package list, but never GPD-only or AMD-only packages, and never
  `omarchy-boot-systemd` (it would replace Limine) on another machine.
- Undo: `~/.local/state/omarchy-restore/<time>/undo.sh` puts every file back as it was.

It detects the GPD by its firmware name; every other machine is treated as "other". `./restore --help` lists the
options.

## What is here

**Kind:** *own* = written from scratch · *clone* = copy of an Omarchy built-in with changes · *modified* = copy of
someone else's plugin with changes · *patch* = only the change; get the original from upstream.

### Bar plugins (`plugins/`)

Install a plugin folder in `~/.config/omarchy/plugins/`, then run `omarchy restart shell`. **Every** plugin on the
GPD, third-party ones too, with source, commit and local changes: [plugins/README.md](plugins/README.md).

| Folder | Kind | What it does |
|---|---|---|
| [kingof9x.dictate](plugins/kingof9x.dictate/) | own | Mic button: tap to dictate with Superwhisper into the focused window |
| [kingof9x.git-history](plugins/kingof9x.git-history/) | own | Change History: git log of the system's config repos, undo with revert, installed-software list, and the GitHub tab that keeps this repo up to date |
| [kingof9x.claude-waiting](plugins/kingof9x.claude-waiting/) | own | Icon while a Claude touch question is hidden (fallback for the critter patch) |
| [kingof9x.touch-tools](plugins/kingof9x.touch-tools/) | modified (djc's Tomb Stone) | Touch Tools (was Tomb Stone): touch dock with a bar button, pin, hide and screen + touch rotation |
| [kingof9x.antigravity-pulse](plugins/kingof9x.antigravity-pulse/) | own | Google Antigravity limits and conversations in the bar |
| [kingof9x.claude-touch](plugins/kingof9x.claude-touch/) | own | On/off switch for claude-terminal-touch |
| [kingof9x.github-sync](plugins/kingof9x.github-sync/) | own | Keeps `~/Work/github` in step with your GitHub repos |
| [kingof9x.google-drive](plugins/kingof9x.google-drive/) | own | Google Drive in the bar (google-drive-ocamlfuse) |
| [kingof9x.menu](plugins/kingof9x.menu/) | clone | Omarchy menu that scrolls with a finger |
| [kingof9x.dock](plugins/kingof9x.dock/) | clone (not in use) | Touch-scrolling app grid; kept for that change only |
| [afterburn.lock](plugins/afterburn.lock/) | clone (by Afterburn) | Afterburn's lock screen with VJ mode (external displays stay on while locked) |
| [kingof9x.omawin](plugins/kingof9x.omawin/) | modified (Omawin) | Windows VM from the bar, plus a USB passthrough page (winplug) |
| [kingof9x.monitor](plugins/kingof9x.monitor/) | clone | Display panel with a Screensaver section |
| [kingof9x.power](plugins/kingof9x.power/) | clone | Drawn battery icon that drains and changes colour |
| [kingof9x.weather](plugins/kingof9x.weather/) | clone | Weather icon corrected for the OpenDyslexic font |
| [kingof9x.notifications](plugins/kingof9x.notifications/) | clone | Notifications with a close mark you can tap |
| [airtzro.claude-critter](plugins/airtzro.claude-critter/) | modified (upstream deleted: full copy) | Critter that waves for help when a Claude question waits, queue, opens Pulse |
| [io.github.iammhador.claude-pulse](plugins/io.github.iammhador.claude-pulse/) | patch | Lets the critter open the Pulse panel under itself |
| [io.github.juancasanueva.plugin-manager](plugins/io.github.juancasanueva.plugin-manager/) | patch | Plugin Manager shows plugin-mods changes and updates with "keep my changes" |
| [nynex](plugins/nynex/) | own (app in its own repo) | Pixel-art / ASCII landscapes from your photos as the screensaver and a live wallpaper. Not a bar plugin: install it with its `install.sh`. Made on the Pixelbook Go |

### Claude Code (`claude-code/`)

| Folder | Kind | What it does |
|---|---|---|
| [claude-terminal-touch](claude-code/claude-terminal-touch/) | own | Answer Claude Code's questions and approvals by tapping a card |
| [config](claude-code/config/) | settings | Claude Code's `settings.json` (hooks, plugins), hook scripts and the `CLAUDE.md` rules (no secrets) |

### Tools (`tools/`)

| Folder | Kind | What it does | Root |
|---|---|---|---|
| [power-saver](tools/power-saver/) | own | 60 Hz, no blur/animations and kernel power settings in power-saver | partly |
| [screensaver-theme-colors](tools/screensaver-theme-colors/) | patch (omarchy-screensaver) | Screensaver effects in the theme's colours | no |
| [lock-screen-toggle](tools/lock-screen-toggle/) | own | Turn automatic locking off and on from the System menu | no |
| [run-appimage](tools/run-appimage/) | own | Double-click an AppImage to run it | no |
| [reapply-plugin-customizations](tools/reapply-plugin-customizations/) | own | After an update, rebuild the clones and apply their patches again | no |
| [hdmi-capture](tools/hdmi-capture/) | own (own repo) | Desktop glue for the HDMI Capture app | no |
| [plugin-mods](tools/plugin-mods/) | own | Keep local changes to plugins across plugin updates | no |
| [nynex-boot-logo](tools/nynex-boot-logo/) | own | NYNEX.OS logo on the boot splash, login and shutdown screens | yes |
| [winplug](tools/winplug/) | settings (winplug) | The GPD's winplug config and service for Windows VM USB passthrough | yes |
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
| [gpd-hibernate-swap](hardware/gpd-pocket-4/gpd-hibernate-swap/) | own | Hibernate to the swapfile before zram (Omarchy 4.6.2 and later) | yes |
| [gpd-boot](hardware/gpd-pocket-4/gpd-boot/) | own | Boot screen and LUKS prompt the right way up | yes |
| [PACKAGES.md](hardware/gpd-pocket-4/PACKAGES.md) | list | Every package installed after Omarchy, with install commands | — |
| [notes](hardware/gpd-pocket-4/notes/) | notes | GPD quirks, and the log of every change from stock Omarchy | — |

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
| [config/](config/) | Hyprland, bar layout (`shell.json`), shell, menu, font, Ghostty, bash, starship and default-app config |

## Keeping this repo up to date

The **GitHub** tab of [Change History](plugins/kingof9x.git-history/#github-tab-keeps-this-repo-up-to-date)
copies every item again from the machine, finds new ones, removes private words, scans for secrets and opens a
pull request. [`sync/sources.tsv`](sync/sources.tsv) says where each item comes from.

## Not in this repo

- **HDMI Capture app**: own repo, <https://github.com/kingof9x/omarchy-capture-card>. `./restore` downloads,
  builds and installs it in `~/.local` (it needs the Qt 6 packages listed in its README; `--packages` installs
  them). A future ISO should build it the same way.
- **Superwhisper's panel**: comes with the `superwhisper-bin` package. Every other third-party plugin now **is** in
  this repo, as a pinned copy: [vendor/plugins/](vendor/plugins/).
- **Things made by Omarchy or by an installer**: `owe`'s theme hook, Afterburn's hook and `afterburn-watch`
  service, herdr's Claude hook, the Omarchy Claude theme, the `cmdline.d` options Omarchy writes. They come back
  when you install the same thing.
- **The task / undo tool** (`tasks`, `undo-task`, `redo-task`, `snapshot-note`): **in use on the GPD Pocket 4**
  (see [its system-changes notes](hardware/gpd-pocket-4/notes/system-changes.md)), but not copied here yet. To
  add it, copy `~/.agents/bin/` and the links in `~/.local/bin/` from the GPD.
- Anything with passwords or machine-only state: Windows VM credentials, `docker-compose.yml`, weather location,
  WirePlumber volumes, the hibernation `resume_offset`, `/etc/fstab`, Omarchy's local-agent key
  (`~/.config/omarchy/agent-local/key`), Claude Code's `.credentials.json`, history and sessions.
