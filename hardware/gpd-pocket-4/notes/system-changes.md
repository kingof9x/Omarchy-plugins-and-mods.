# System changes on this GPD Pocket 4 (Omarchy 4.6.0)

Written 2026-12-08, before a system update; audited again 2026-12-09 before the
Omarchy 4.6.1 / kernel 7.3.6-17 update, and again 2026-12-10 before the same update (it did not run on 12-09).
Everything changed from a stock Omarchy install, and how to redo it. Hardware
background and sources are in `gpd-pocket-4.md`; the always-loaded summary is in `AGENTS.md`.

## Before the 2026-12-10 update (read this first if something broke)
Task `2026-12-10-pre-update-notes`. kingof9x asked for this note before the update.
- **It is the same update as on 2026-12-09.** That one never ran. Omarchy 4.6.0 -> 4.6.1,
  `omarchy-settings` and `omarchy-boot-systemd` 4.6.1, kernel 7.3.6-15 -> 7.3.6-17 (+ headers, xpadneo),
  `hyprland` 0.57.2-12.1 (rebuild), `claude-code` 2.1.345, `claude-desktop` 19.9903, `google-chrome` 159,
  `pi-coding-agent` 1.9.0, `folio` 0.8.7, `omarchy-nvim`, `omarchy-keyring`, `omarchy-hyprland-titlebars`,
  `mise-bin`, `playwright-cli`. **No AUR updates**, so `libfprint-ft9201` is not rebuilt this time.
- **New baseline:** `~/.agents/snapshots/2026-12-10-pre-update/` (same layout as the 2026-12-09 one, plus
  `~/.local/bin`, `~/.cargo/bin`, the sleep-lock unit and the head of every work repo in `state.txt`).
- **Boot:** the 2026-12-10 08:37 boot (7.3.6-15) was the first cold boot with all `/etc/cmdline.d/`
  options, and `/proc/cmdline` has them. So the panel rotation, `resume=` and `rtc_cmos` options are
  proven. Still: reboot straight after the update; do not hibernate in between.
- **Repos before the update:** all clean.

### What the update can break, by package (new since the 2026-12-09 audit in **bold**)
- **omarchy / omarchy-settings 4.6.1** (migrations, `/usr/share/omarchy/` changes):
  - **PATH block at the end of `hypr/hyprland.lua`**: it puts `~/.cargo/bin` first. If 4.6.1 changes
    `default/hypr/envs.lua`, the bar can run the stock screensaver again. Check with the `PATH=` line
    in "Check after the update".
  - Screensaver theme colours: `~/.cargo/bin/omarchy-launch-screensaver` (branch `theme-colors`, `8cee4ef`,
    **plus uncommitted colour-matching work in `~/Work/omarchy-screensaver`**). If 4.6.1 ships theme
    colours, uninstall this copy; if not, rebase and reinstall.
  - Hand-edited `omarchy/branding/screensaver.txt`: a branding refresh puts back the stock one.
  - Cloned plugins get no upstream fixes: `kingof9x.monitor`, `kingof9x.weather`, `kingof9x.power`,
    notifications clone, `afterburn.lock`. Touch-sized bar tokens in `shell.toml` need the same names in
    `/usr/share/omarchy/shell/Commons/Style.qml`. claude-terminal-touch links that `Commons` folder.
  - System menu extension (`omarchy-menu.jsonc`): Screensaver, Lock Screen, **Take Snapshot / Undo a
    Task / Redo a Task** rows. Check they still show.
  - Lock toggle: drop-in on `omarchy-sleep-lock.service`; check the unit name and drop-in still apply.
  - Super+Esc (hdmi-capture full screen, else `omarchy:menu.system`): check the name `menu.system` still exists.
  - `power-profile-tweaks` (`WantedBy=graphical.target` since 2026-12-10): if the Omarchy power-profiles
    unit order changes again, look for "ordering cycle" in the journal.
  - **Change History widget** (`kingof9x.git-history` 1.3.0) and its Claude Code hook `change-ledger.py`.
- **omarchy-boot-systemd 4.6.1 + kernel 7.3.6-17:** the UKI is rebuilt from `/etc/cmdline.d/`. Check the
  LUKS prompt is rotated, `/proc/cmdline`, and a hibernate + resume. Nothing here is an out-of-tree module.
- **Kernel (input):** **`gpd-pinch-zoom` now grabs the touchscreen** and gives a virtual copy
  `gpd-pocket-4-touchscreen`. If touch is dead or misplaced after the update, `pkexec systemctl stop
  gpd-pinch-zoom` gives the plain touchscreen back. The touchpad and fan services also use evdev and hwmon.
- **hyprland 0.57.2-12.1:** Lua config: `hyprctl configerrors`, `cursor.no_warps`, the hdmi-capture window
  rule, the touchscreen transform in `input.lua`, `power-saver-look.py` started by `autostart.lua`.
- **claude-code 2.1.345:** many hooks depend on it. Check a session still runs: the Stop hook
  `uncommitted-changes.sh`, `change-ledger.py`, Claude Critter's 11 hooks, the claude-terminal-touch plugin
  (cards, zoom). **Only new sessions load the new version**; restart open ones after the update.
- **claude-desktop 19:** check it still reads `~/.config/claude-desktop-flags.conf`
  (`--password-store=gnome-libsecret`), so it stays signed in.
- **google-chrome 159:** OpenDyslexic font prefs (chrome://settings/fonts) and the managed theme-colour policy.
- **pi-coding-agent 1.9.0:** the Afterburn cursor-fx extension `~/.pi/agent/extensions/cursor-fx.ts` and
  `showHardwareCursor: true` in `~/.pi/agent/settings.json`.
- **folio 0.8.7:** double-click on an AppImage still uses `run-appimage.desktop` (from `mimeapps.list`).
- **Not touched by this update, kept only in local state:** mic source volume 0.68 and default sink
  "GPD Pocket 4 Speakers" (WirePlumber state), `~/.config/gpd-touch-scroll.conf`, tasks links in `~/.local/bin`.

### Extra checks for this update (run them with the list under "Check after the update")
```
diff <(pacman -Qqe) ~/.agents/snapshots/2026-12-10-pre-update/packages-explicit.txt
diff <(systemctl list-unit-files --state=enabled --no-legend | awk '{print $1}') \
     <(sed -n '/## enabled system units/,/## enabled user units/p' ~/.agents/snapshots/2026-12-10-pre-update/state.txt | grep -v '^##')
systemctl --user cat omarchy-sleep-lock.service | grep ExecCondition   # the lock-toggle drop-in
omarchy menu keybindings --print | grep -i escape                       # one Super+Esc bind
grep -n PATH /usr/share/omarchy/default/hypr/envs.lua                   # compare with the block in hypr/hyprland.lua
ls -l ~/.local/bin/{tasks,undo-task,redo-task,snapshot-note}             # tasks commands
claude --version                                                         # 2.1.345 in a new session
command -v cursor-fx; systemctl --user is-active afterburn-watch         # cursor effect power switch: path, active
grep -cE '^(config-file = cursor-effects/|# cursor-fx-last = )' ~/.config/ghostty/config   # 1
```
By hand: a touch tap, swipe and pinch in a Claude Code window and in another app; the System menu rows;
a Claude Code question card; Claude Desktop still signed in.

## Before the 2026-12-09 update (that update did not run; kept for reference)
- **Baseline snapshot:** `~/.agents/snapshots/2026-12-09-pre-update/` (in `~/.agents` git):
  `state.txt` (versions, cmdline, enabled units, swap, audio, monitors, fonts, fingerprint),
  package lists (`packages-explicit/foreign/all.txt`), `shell-plugins.txt`, `plugin-git-heads.txt`,
  `desktop-entries.txt`, and `etc/`: a user-readable copy of every file tracked in `/etc` git
  (restore with `pkexec cp`; `SLEEP-HOOK-SYMLINK.txt` is the one link outside `/etc`).
  Compare after the update, e.g. `diff <(pacman -Qqe) ~/.agents/snapshots/2026-12-09-pre-update/packages-explicit.txt`.
- **No cold boot since 2026-12-07 11:33.** That boot ran kernel 7.3.6-11 *before* the panel rotation,
  `resume=` and `rtc_cmos.use_acpi_alarm=1` options existed, so `/proc/cmdline` doesn't show them yet.
  They are in `/etc/cmdline.d/` and the boot images (hibernate resumes used them), but the first
  reboot after this update is the first full cold boot with them, and the first boot of any 7.3.6-1x
  kernel (7.3.6-15 was installed 2026-12-08 and never booted; this update brings 7.3.6-17).
- **If it doesn't boot:** pick the older entry in the systemd-boot menu, or roll back with snapper
  (`omarchy update` takes a `root` snapshot first; `sudo snapper -c root list`).
- **Reboot straight after the update; don't hibernate in between.** A resume would boot the new kernel
  and try to restore an image from the old one.
- `~/.config` was clean (`57d9538`), `/etc` git was clean (last `e5b066b`), all other repos clean.

### Found in the 2026-12-09 audit (not logged before)
- **Cursor doesn't warp on focus change** (`~/.config` `37c8741`): `cursor.no_warps = true` in
  `hypr/looknfeel.lua`, so a link opened from Claude brings Chrome forward without moving the pointer.
- **Screensaver banner** `~/.config/omarchy/branding/screensaver.txt` is hand-edited ASCII art
  (`3ef4693`, `fcf5079`, `57d9538`). An Omarchy refresh of branding would put the stock one back.
- **Snapshots of 2026-12-09 12:46/15:32** (`dbc51e0`, `fcf5079`): `hdmi-capture` pinned in the dock
  (`shell.json` `pinned`), `idle.lock` 0 (the lock-screen toggle is **off** right now), Claude Pulse
  `colorScheme: theme`, and Ghostty's cursor effect switched off (`cursor-fx toggle` turns it back on).
- **Ghostty package** installed by hand 2026-12-09 00:26 (`pacman -S ghostty`, plus
  `ghostty-shell-integration`, `ghostty-terminfo`). Foot is still the default terminal.
- **amd-debug-tools pulled in more than ethtool:** `fwupd` (+ `passim`, `libxmlb`, `libqmi`, `libmbim`,
  `fwupd-efi`), `acpica`, and Python `numpy`, `pandas`, `matplotlib`, `seaborn`, `pyudev`, `cysystemd`
  and friends, all as dependencies. `pacman -Rns amd-debug-tools ethtool` removes them.
- **DNS:** `omarchy-dns Google` then `omarchy-dns DHCP` (2026-12-09 11:33-11:35). Net result is DHCP
  DNS; `/etc/systemd/resolved.conf` now holds only `DNSOverTLS=no` (written by `omarchy-dns`).
- **Not customizations, though they look like them** (Omarchy wrote them; don't "fix" them):
  `/etc/cmdline.d/amd-gpu-memory.conf` (`ttm.pages_limit`, from install),
  `/etc/systemd/system/fprintd.service.d/10-stop-timeout.conf` (Omarchy default, via migration),
  `pam_fprintd` lines in `/etc/pam.d/{sudo,polkit-1,omarchy-lock-*}` (`omarchy setup security fingerprint`),
  `/usr/lib/systemd/system-sleep/{keyboard-backlight,fprintd-resume}` (hibernation and fingerprint setup),
  `/etc/opt/chrome/policies/managed/color.json` and the Plymouth splash colours (`omarchy theme set`).
- **Outside every repo** (back up by hand if needed): `~/.cargo/bin/omarchy-launch-screensaver`,
  `~/.local/bin/{omarchy-lock-screen-toggle,run-appimage,cursor-fx,hdmi-capture}`,
  `~/.config/systemd/user/` (afterburn unit, sleep-lock drop-in), `~/.local/share/applications/*.desktop`,
  `/usr/local/bin/winplug`, `/usr/local/lib/winplug/`, and the work repos in `~/Work/`.

## Where the record is
- **`/etc` git repo** (root-owned; run git as root, e.g. `pkexec git -C /etc log`).
  Tracks only boot, hardware and winplug files, listed in `/etc/.gitignore`.
  `git show <commit>` gives the exact change for every item below.
- **`~/.config` git repo** (author kingof9x). Tracks `hypr/`, `omarchy/`,
  `foot/`, `alacritty/`, `kitty/`, `ghostty/` and `windows/krb5.conf` only.
- **`~/.local/share/pkg-backup/`**: built packages, edited PKGBUILDs, and
  copies of the hand-written `/etc` files (`etc-files/`).
- **`~/.agents` git repo** (since 2026-12-08): these notes and `AGENTS.md`.
- **Claude Code memory git repo** (since 2026-12-08):
  `~/.claude/projects/-home-kingof9x-Work/memory/`.
- **`~/.claude` git repo** (since 2026-12-08): Claude Code `settings.json` and `hooks/`.
  The Stop hook `hooks/uncommitted-changes.sh` keeps Claude from ending a turn
  while any of these five repos has uncommitted changes.
- All five repos show in the Change History bar widget (`kingof9x.git-history`).
- Not in any repo: `~/.config/claude-desktop-flags.conf`, `~/.local/share/pkg-backup/`.
  Back them up yourself.

## Packages outside the official repos
| Package | From | Notes |
|---|---|---|
| `libfprint-ft9201` 1.94.4_20250219-1 | AUR, built locally with an edited PKGBUILD | Replaced `libfprint-git`. Proprietary FocalTech TOD blob. |
| `ryzenadj` 0.19.0-1 | AUR, unchanged PKGBUILD | Installed for testing only; no limits set. Safe to remove. |
| `enpass-bin` | AUR | Installed before these notes. |
| `patchelf` | repo, as a dependency | Only for building libfprint-ft9201; `omarchy update` will offer it as an orphan, removing is fine. |
| `gpd-pocket-4-pipewire` 0.0.3-1 | AUR (Manawyrm), unchanged PKGBUILD, built locally | Speaker DSP; see entry below. |
| `bankstown` 1.1.0-2 | AUR, unchanged PKGBUILD, built locally | Bass-enhancer LV2 plugin, needed by gpd-pocket-4-pipewire. |
| `amdtop` 0.2.6-1 | AUR (author lhl), unchanged PKGBUILD, built locally | AMD CPU/GPU/NPU monitor; runs from Activity Monitor (entry below). |
| `rust` | (removed) | Was a build dependency for bankstown and amdtop. Gone by 2026-12-08; reinstall with `--asdeps` to rebuild either. |
| `github-cli` 2.106.0 | repo, explicit | Installed 2026-12-08 so git can sign in to GitHub (`gh auth login`, `gh auth setup-git`) for the private `toast-rs` repo. |
| `tattoy-bin` 0.1.8-1 | AUR, unchanged PKGBUILD (official GitHub release binary, sha256-checked) | Text-based terminal compositor, installed 2026-12-09. Package only adds `/usr/bin/tattoy`. Launcher added with `omarchy tui install "Tattoy" "tattoy" tile <favicon URL>` (`~/.local/share/applications/Tattoy.desktop`, icon `~/.local/share/icons/hicolor/256x256/apps/tattoy.png`). Remove with `omarchy tui remove Tattoy` and `yay -Rns tattoy-bin`. |

Also installed by the user on 2026-12-07: `steam` with its lib32 dependencies.

## Changes, newest first

### plugin-mods: plugin updates keep local changes (2026-12-11, task `2026-12-11-plugin-mods`, `~/.config` `7f3bbff`)
- `~/.config/omarchy/plugin-patches/plugin-mods` (link `~/.local/bin/plugin-mods`): `status`, `save`, `update <id>`,
  `apply`, `register-fork`. Update = save patch, stash, `omarchy-plugin-update`, re-apply; on conflict back to the
  old commit with the changes, plus a notification. README section in `plugin-patches/README.md`.
- Tracked now: Claude Critter, Claude Pulse, the Plugin Manager (patch files) and `kingof9x.touch-tools` (fork of
  `djc.tomb-stone` e389e2f in `mods.json`; rebuilt from the updated base, old copy in `~/.local/state/plugin-mods/backups/`).
- Plugin Manager (own patch): orange "modified" tag in both lists; the popup's update button and the expanded
  view's "Update, keep my changes" run `plugin-mods update <id> --yes`. Its normal update stays off for them.
- After editing a modified plugin: `plugin-mods save <id>` and commit the patch.
- Undo: `undo-task 2026-12-11-plugin-mods`.

### VJ mode: external displays keep their fullscreen window while locked (2026-12-11, task `2026-12-11-vj-lock-keep-external`)
- Display panel (`kingof9x.monitor`, `~/.config` `ca4ed06`): "Keep on while locked" On/Off, shown with an external
  display. Flag: `~/.local/state/omarchy/toggles/lock-keep-external` (`omarchy-toggle lock-keep-external on|off`).
- Lock (`afterburn.lock`, **not in git**: `.gitignore`'s `*.lock` matches the folder): `VjOutput.qml` on each external
  display's lock surface shows the fullscreen window of its active workspace live (toplevel capture), black if none; no
  cursor, touch and clicks do nothing, typed keys go to the hidden password. `vj-blank.sh` turns off only eDP/LVDS/DSI.
  No built-in panel on (lid shut) = normal lock everywhere. `misc:session_lock_xray` stays off (with it, a crashed
  lock client could show windows). Copies of the original/new files: `~/.agents/tasks/<tag>/files/`.
- Screensaver (`~/Work/omarchy-screensaver` `e45bd9b`, installed to `~/.cargo/bin`): with the flag, draws only on built-in
  panels; does not start when none is on.
- Not tested with an external display yet (none connected). Suspend (lid, sleep) still turns every output off.
- Undo: `undo-task 2026-12-11-vj-lock-keep-external`.

### Display panel: Philips test card (2026-12-11, task `2026-12-11-philips-test-pattern`, `~/.config` `183010c`)
- `kingof9x.monitor/PhilipsPattern.qml`: a PM5544-style card (rebuilt from pierrehenrypauly.com "9. PHILIPS.png")
  drawn in grid cells at the display's pixel size, so it fits any mode; the black box shows the active mode
  ("2560 × 1600 · 144 Hz", in the displayed orientation). Side colour columns and corner circles only where they fit.
- Pill row under Identify/Test pattern: SMPTE bars or Philips card, saved in `~/.local/state/kingof9x.monitor/test-pattern`.
  IPC: `omarchy-shell omarchy.monitor testPatternKind smpte|philips`.
- Undo: `undo-task 2026-12-11-philips-test-pattern`.

### Copy of every GitHub repo in ~/Work/github (2026-12-11, task `2026-12-11-github-clone-all`)
- `gh` was already signed in as kingof9x (keyring token, scopes repo, workflow, read:org, write:packages); git uses
  `gh auth git-credential`, so Claude Code's git and gh work too.
- Cloned all 42 repos (`gh repo clone`, 11 GB; `dustworks-hall-tree` alone 8.5 GB) into `~/Work/github/<name>`.
  Forks also got an `upstream` remote (the original project); sync uses `origin` only.
  `opossum---Open-Source-Pre-Production-Software-Suite-OSPPSS-` is empty on GitHub.
- Undo: `undo-task 2026-12-11-github-clone-all` (deletes the folder: check the GitHub Sync card for local work first).

### GitHub Sync bar plugin (2026-12-11, task `2026-12-11-github-sync-plugin`, `~/.config` commit "GitHub Sync bar plugin…")
- `~/.config/omarchy/plugins/kingof9x.github-sync/` (BarWidget.qml, `ghsync.py`, i18n), on the bar in `centerEnd`
  after Change History (the right section is hidden in tablet mode).
- Checks (git fetch of every repo in `~/Work/github` + `gh repo list`; never changes files) every 15 min / 30 min /
  1 hour / day (picked in the card, default 30 min), 45 s after login, and 30 s after a wake from suspend or
  hibernation (a gap of over 3 min between the widget's 1-minute ticks). New code: accent dot on the icon and one
  low-urgency notification per new commit or new repo. Right-click the icon: check now.
- Download: fast-forward only, for clean repos with nothing unpushed; clones repos that are new on GitHub. Repos with
  local work are skipped; per repo: Push mine (commits edits first), Back up to a branch then update
  (`local/<host>-<date>`, pushed and checked before the branch is moved to GitHub's version with `reset --keep`),
  Update, keep mine on top (`pull --rebase --autostash`; a clash aborts and puts everything back), Open terminal.
  Push and backup need a second click ("Public repo!" warning for public repos) and refuse files that look like
  secrets. Never force-push, hard reset or clean. Tested on throwaway repos (all paths) and live (lomocam).
- IPC: `omarchy-shell github-sync open|close|check|refresh`. State: `~/.local/state/kingof9x.github-sync/settings.json`.
- Only `~/Work/github` is managed; older clones elsewhere in `~/Work` (hdmi, omarchy-plugins-and-mods, ...) are not.
- Undo: `undo-task 2026-12-11-github-sync-plugin`, then `omarchy restart shell`.

### CLAUDE.md "This computer" brought up to date (2026-12-11, task `2026-12-11-claude-md-refresh`)
- `~/.agents/AGENTS.md` (= `~/.claude/CLAUDE.md`): Omarchy 4.6.1, kernel 7.3.6-17, commands now in `/usr/bin`,
  theme Afterburn Cyber Orange, ~235 packages, Ghostty as default terminal, Claude Code as default agent, and
  the `gpd-pinch-zoom` touchscreen grab. Undo: `undo-task 2026-12-11-claude-md-refresh`.

### Clawd's help bubble whenever Claude needs you, varied lines (2026-12-11, task `2026-12-11-critter-help-bubble`)
- Found: the bubble only showed for a hidden question card in Clawd's line; a session waiting on a permission
  prompt or a question in the terminal gave only the "!". Now it shows for both (not while a card is open on
  screen). It says one of 24 first-person lines (`bubble.help.1`..`24` in the plugin's `i18n/en.json`, `fr.json`),
  new each time and every 25 s. Tap: oldest waiting card, else focus Claude Code.
- Patch: `~/.config/omarchy/plugin-patches/airtzro.claude-critter.patch` + README (`~/.config` `63abece`).
- Still on the bar since 2026-12-09 (`7070e40`): `kingof9x.claude-waiting` beside the critter. Both register
  IPC target `claude-waiting`; the critter's wins today (the journal warns the other is unused).
- Undo: `undo-task 2026-12-11-critter-help-bubble`, then re-apply the older patch in the plugin folder
  (`git -C ~/.config/omarchy/plugins/airtzro.claude-critter checkout . && git apply <patch>`) and `omarchy restart shell`.

### Change History tells Claude's changes from yours; unread badge (2026-12-10, task `2026-12-10-change-history-attribution`, `~/.config` `2ed49ab`, `~/.claude` `59a3c26`)
- `kingof9x.git-history/change-ledger.py` runs as a Claude Code hook (UserPromptSubmit, PreToolUse on
  Edit/Write/MultiEdit/NotebookEdit/Bash, Stop, StopFailure, SessionEnd). A prompt marks the session busy and
  snapshots the uncommitted files (size + change time) of the five repos; files new or changed since then are
  Claude's. On Stop with files left, it stays busy while the uncommitted-changes hook sends Claude back.
- Widget 1.3.0: groups "Claude, working" (no red, no button), "system" (shell.json, cursor-fx line), "left by
  Claude" (amber), "yours" (red, **Save my edits** commits only those, literal pathspecs). Undo waits for all
  but system files. Accent badge = tasks finished since the card was last opened; pulsing dot while busy.
- State: `$XDG_RUNTIME_DIR/claude-change-ledger/<session>.json`, `~/.local/state/kingof9x.git-history/seen`.
- Limit: an edit you make while Claude works counts as Claude's.
- GitHub repo: not sent yet. PR #2 (another session) changes the same plugin files; after it merges, send
  1.3.0 with the GitHub tab and add the README section.
- Undo: `undo-task 2026-12-10-change-history-attribution`.

### Change History sync: GPD files go to hardware/ (2026-12-10)

Task: `2026-12-10-sync-gpd-hardware-folder`

- `~/.config/omarchy/plugins/kingof9x.git-history/publish-repo.py`: new files in `/etc/gpd-pocket4` are now
  offered as `hardware/gpd-pocket-4/gpd-<name>/` in Omarchy-plugins-and-mods. (was `tools/<name>/`). The repo
  moved its GPD tools there in PR #2.
- Undo: `undo-task 2026-12-10-sync-gpd-hardware-folder`.

### Change History GitHub tab (2026-12-10, task `2026-12-10-github-repo-sync`, `~/.config` `b6e6d9b`)
- `kingof9x.git-history` 1.2.0: a **GitHub** tab. Check runs `publish-repo.py check` (in the plugin folder): copies every
  item in the repo's `sync/sources.tsv` into a temporary worktree of `~/Work/omarchy-plugins-and-mods`, finds new items,
  replaces private words, scans for secrets. Publish pushes a `sync/` branch and opens or updates a PR (never main).
- Private words, not in any repo: `~/.local/share/kingof9x.git-history/private-words.tsv` (mode 600; email and full name).
- Repo: github.com/kingof9x/Omarchy-plugins-and-mods. (public), PR #1 holds the first import and `sync/sources.tsv`.
- Undo: `undo-task 2026-12-10-github-repo-sync`.

### One task = one undo: task records, undo/redo, noted snapshots (2026-12-10, task `2026-12-10-task-undo-system`)
- `~/.agents/bin/tasks` (+ `tasks-lib.sh`): one record per task in `~/.agents/tasks/<tag>/` (`task.json`, `TASK.md`,
  undo/redo log with notes and "to put it back" hints). Copies of changed files are in `tasks/<tag>/files/` (git-ignored: may hold secrets).
- Commands, symlinks in `~/.local/bin` (not in git; tracked as parts of the task): `tasks`, `undo-task`, `redo-task`, `snapshot-note`.
- Undo/redo: pick parts, then by-hand steps or a script that is shown in full, then a dry run, then a yes. Every step checks the system and skips if it changed.
- Snapshots: `important=yes,by=tasks`, so Omarchy's update snapshots keep their own 5 slots. Only the newest 3 are kept (the boot menu shows 6 in all).
- Menu: System > Take Snapshot…, Undo a Task…, Redo a Task… (`~/.config` `978b43e`). Change History: Tasks tab.
- Rule 1, the Stop hook text and the memory note: task `2026-12-10-task-undo-rules`.
- Undo: `undo-task 2026-12-10-task-undo-system`.

### Stop hook review (2026-12-10, `~/.claude` `ecd663b` `22d8ceb`, `~/.config` `3d3a565`, touch `a7595a8`)
- Uncommitted-changes Stop hook (`~/.claude/hooks/uncommitted-changes.sh`) no longer sends Claude back for
  changes Claude did not make in that turn: it skips `ghostty/config` when only the cursor-fx line differs (the
  power function flips it), and `omarchy/shell.json` (the shell rewrites it from the bar). Claude still commits
  its own edits to both.
- Claude Critter (`claude-hook.sh` and `BarWidget.qml`, in `plugin-patches/airtzro.claude-critter.patch`):
  "waiting" (no "done" hop) while a touch card is open on screen; a detached watcher started on Stop sets
  "thinking" when another Stop hook sends Claude back ("Stop hook feedback:" in the transcript).
- claude-terminal-touch 0.28.0 (`~/Work/claude-terminal-touch`, now in git: `a7595a8` holds all of
  0.16–0.28, local repo, no remote): Esc on a card = "Answer in the terminal"; Esc in the terminal (SIGTERM
  to the hook) closes the card; a card closes itself when its hook process is gone; the hooks set
  `statusMessage`, so the spinner line says a card waits. Installed with
  `claude plugin marketplace update kingof9x-claude-terminal-touch` and
  `claude plugin update claude-terminal-touch@kingof9x-claude-terminal-touch`; sessions load it on restart.
  Still open: `TODO.md` in that repo.
- Plugin cache: removed 15 old cached touch versions (0.1.0–0.15.0) from
  `~/.claude/plugins/cache/kingof9x-claude-terminal-touch/` (not in git). 0.27.0 stays until open sessions
  restart; then it can go too.
- Tested: while a Stop hook runs, a typed message is queued until the hook ends (Ctrl+X Ctrl+S does not get past
  it); Esc sends SIGTERM to the hook.

### After the 2026-12-08 update: fixes on 2026-12-10
First cold boot since the 2026-12-08 update (kernel 7.3.6-15; no update ran after the 12-09 snapshot,
so the `-17` expected there was never installed).
- **power-profile-tweaks didn't start** (`/etc` `418ab8d`). `omarchy-power-profiles-daemon` 0.30-10 orders
  `power-profiles-daemon` `After=multi-user.target`; our unit (`After=power-profiles-daemon`,
  `WantedBy=multi-user.target`) made an ordering cycle and systemd dropped its start job. Now
  `WantedBy=graphical.target` (re-enabled; copy in `pkg-backup/etc-files/` updated).
- **Mic boost back at +30 dB.** The 12-09 `amixer` setting never survived a restart: PipeWire's ACP path
  merges `Internal Mic Boost` into the source volume (`volume = merge`) and recomputes it from that.
  Fixed by setting the source volume instead: `wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 0.68` gives
  boost 1 (+10 dB) + Capture 63 (+30 dB), the highest volume that does. Kept in WirePlumber state
  (`~/.local/state/wireplumber/`, not in git). Undo: set it back to 1.00.
- **Screensaver: bar used the stock build.** `/usr/share/omarchy/default/hypr/envs.lua` prepends
  `/usr/share/omarchy/bin` to PATH (`hl.env`) for everything Hyprland starts, the bar included, so the
  stock 1.3.1 ran, not `~/.cargo/bin`'s theme-colour build (only `bash -lc` found that). Not caused by
  the update. Fixed (`~/.config` commit "Hyprland: put ~/.cargo/bin first…"): a block at the end of
  `hypr/hyprland.lua` sets PATH to `~/.cargo/bin`, Omarchy bin, then the rest; then `omarchy restart shell`.
  Nothing else in `~/.cargo/bin` shadows a command. Undo: delete that block once theme colours ship
  upstream (and `cargo uninstall omarchy-launch-screensaver`).
- **Screensaver colour matching changed (2026-12-10, `~/Work/omarchy-screensaver`, uncommitted, rebuilt with
  `cargo install --path . --force`).** Plain OKLab nearest-colour sent most ttfx defaults (blues, purples,
  greens) to greys (121 of ~230), and the purple `8A008A` that starts nearly every final gradient to the
  brown. `src/theme.rs` now weights hue down (`HUE_WEIGHT` 0.08), lifts colourful mid-tones to lightness
  0.70 (`MID_LIFT_*`), and pulls colourful targets toward the accent hue (`ACCENT_PULL` 0.5; new `Palette`
  type carries the accent). On Afterburn Cyber Orange the top match is now `#ff7a1a`. Previous binary
  kept only in the session scratchpad; undo with `git -C ~/Work/omarchy-screensaver diff` / rebuild.

### Lock screen toggle (2026-12-09, `~/.config` `234044d`)
- Menu: System > Disable Lock Screen / Enable Lock Screen (`omarchy/extensions/omarchy-menu.jsonc`), shown by the
  flag `~/.local/state/omarchy/toggles/lock-off`.
- Script (not in git): `~/.local/bin/omarchy-lock-screen-toggle [toggle|on|off|status]`. Off sets `idle.lock` to 0
  in `omarchy/shell.json` (old value kept in `~/.local/state/omarchy/lock-screen-idle-seconds`) and stops
  `omarchy-sleep-lock.service`, the user unit that locks before suspend/hibernate. On restores both. Locking by
  hand still works.
- Drop-in (not in git): `~/.config/systemd/user/omarchy-sleep-lock.service.d/kingof9x-lock-toggle.conf` adds an
  `ExecCondition` so the unit doesn't start at login while the flag exists.
- After an Omarchy update: `systemctl --user cat omarchy-sleep-lock.service` still ends with the drop-in, and the
  unit name is unchanged (if Omarchy renames it, the toggle stops covering suspend).

### HDMI Capture app (2026-12-09, `~/Work/hdmi`, `~/.config` `e265471`..`48570ab`)
- App: `~/Work/hdmi`, GitHub `kingof9x/omarchy-capture-card` (public; PR #1 adds the app). Shows a USB HDMI capture card in a floating window,
  with a full-screen button and a "Stats for nerds" sidebar. C++/Qt Quick, from the omarchy-make-app scaffold.
- Installed for this user only with `cmake --install build --prefix ~/.local`: `~/.local/bin/hdmi-capture`,
  `~/.local/share/applications/hdmi-capture.desktop`, `~/.local/share/icons/hicolor/scalable/apps/hdmi-capture.svg`.
  Remove with `xargs rm < ~/Work/hdmi/build/install_manifest.txt`.
- Icon follows the theme: `hdmi-capture icon` rewrites the installed SVG; the app does it on start and on a theme
  change; hook `~/.config/omarchy/hooks/theme-set.d/60-hdmi-capture-icon` does it on every switch.
- Hyprland: `o.window("^hdmi-capture$", { float = true, center = true })` in `hypr/looknfeel.lua`; Super+Esc in
  `hypr/bindings.lua` is a Lua function: if the focused window is `hdmi-capture` and full screen, it leaves full
  screen, else it opens the System menu (`omarchy:menu.system`).
- Recording (2026-12-09): settings in `~/.config/hdmi-capture/hdmi-capture.conf` (format, codec, folder, audio);
  recordings go to `~/Videos` by default. The app sets `QT_FFMPEG_ENCODING_HW_DEVICE_TYPES=,` (software encoding)
  because Qt's VAAPI H.264 path fails here ("Function not implemented") and writes an empty file; ffmpeg's own
  h264_vaapi works. Repo commits use the GitHub no-reply email (set in the repo's git config).
- Card on this machine: MACROSILICON `3188:1000` "HDMI Capture", `/dev/video2`, USB 5 Gbit/s. Its YUYV mode gives
  garbage frames; MJPEG 1920x1080 at 60 fps works. The app always prefers MJPEG.
- After an Omarchy update: check `omarchy menu keybindings --print | grep -i escape` still shows one Super+Esc bind
  (upstream may rename the system-menu shortcut `menu.system`), and that `hyprctl configerrors` is empty.
- Undo: remove the installed files, delete the hook, revert the `~/.config` commits, `hyprctl reload`.

### Packages for sleep debugging (2026-12-09, not in git)
- Installed `amd-debug-tools` and its dependency `ethtool` (official repo) to run `amd-s2idle`. Undo: `pacman -Rns amd-debug-tools ethtool`.
- No config changed; ASPM `default` and WoL `g` were set at runtime only for a test (gone after reboot).

### Display panel cloned for a screensaver section (2026-12-09, `~/.config`)
- `omarchy plugin clone omarchy.monitor` -> `~/.config/omarchy/plugins/kingof9x.monitor` (now on the bar in its place).
  Added at its bottom: Screensaver On/Off (`omarchy-toggle screensaver-off`), Colours Theme/Effect's own
  (`omarchy-toggle screensaver-theme-colors-off`), and Preview (`bash -lc 'omarchy-launch-screensaver force'`).
  A `screensavers` list in Panel.qml is the place to add other screensavers and a picker later.
- Update risk: Omarchy's own display-panel fixes no longer reach this copy. To go back:
  `omarchy bar put omarchy.monitor` in its place and remove `kingof9x.monitor` (or re-clone and re-add the section).
- System menu: "Disable/Enable Screensaver" rows in `~/.config/omarchy/extensions/omarchy-menu.jsonc`.

### Screensaver follows the theme's colours (2026-12-09, not in git)
- Local build of `omacom/omarchy-screensaver` from `~/Work/omarchy-screensaver`, branch `theme-colors`
  (not committed yet). Each effect's colours are mapped to the nearest colours in
  `~/.local/state/omarchy/current/theme/colors.toml`. ttfx's `blackhole` ignores its colour option,
  so it is left out of the random pick. The backdrop stays black.
- 2026-12-09: the palette is the theme's look only (accent, backgrounds, foregrounds, selection,
  border gradient stops, and ANSI colours within 45 deg OKLCh hue of the accent; neutrals always).
  Before, every colors.toml colour counted, so Afterburn's fixed violet ANSI magenta made effects purple.
- Installed with `cargo install --locked --path .` to `~/.cargo/bin/omarchy-launch-screensaver`.
  The idle timer and the menu entry both run it through `bash -lc`, where `~/.bashrc` puts
  `~/.cargo/bin` ahead of `/usr/share/omarchy/bin`, so this copy wins. No root needed. A plain
  `/usr/local/bin` install would not work, because `/usr/share/omarchy/bin` comes first.
- Turn the theme colours off or on again: `omarchy-toggle screensaver-theme-colors-off`. A command
  run once can pass `--no-theme-colors` or `--theme-colors`.
- Undo: `cargo uninstall omarchy-launch-screensaver`.
- Update risk: Omarchy screensaver updates won't apply while this copy is installed. Uninstall it
  once upstream has the feature. A rebuilt or reinstalled `~/.cargo/bin` loses it.
- 2026-12-10: committed locally (`8cee4ef`, branch `theme-colors`); no upstream PR, since several open PRs cover the same thing. On a new upstream release: uninstall this copy if it has theme colours, else rebase and reinstall.

### Question card ttfx intro; critter waits in its bed (2026-12-09)
- claude-terminal-touch 0.24.0 (`~/Work/claude-terminal-touch`, not in git): on mains power every card (questions,
  approvals and follow-ups) is drawn by a random `ttfx` effect (Omarchy package, already installed) in the active
  theme's colours: the card runs ttfx over a grid laid out like its own text and draws the frames in place, keeping the last frame's colours; every
  drawn colour is snapped to the theme's accent, text or background shades (`fx.SHOWN`). The text box
  takes several lines (Shift+Enter); answer
  descriptions wrap and rows grow to fit.
- Questions wait in Clawd's line (0.24.0, critter `~/.config` `d93d5e0`): while a fullscreen app is focused,
  with "Enable queue" in Clawd's right-click menu, or while another question is open; the bubble shows the count,
  a tap opens the oldest. Hook timeouts raised to 86400 s so a question can wait through a film.
- 0.25.0: cards also for questions Claude asks in plain text (Stop hook `touch.py reply`; the answer goes back as
  the Stop hook's block reason; skipped for `claude -p`/SDK; `CLAUDE_TOUCH_REPLY=0` turns it off), for plan approval
  (ExitPlanMode) and for MCP elicitations (`Elicitation` hook `touch.py elicit`).
- 0.26.0: a card pops up only while its own terminal window is focused (found by walking the hook's parent
  processes to a Hyprland window; with several sessions in one terminal, also by the window title = the session's
  ai-title). Otherwise, or with the screen locked, it waits in Clawd's line. `CLAUDE_TOUCH_FOCUS=0` turns this off.
- 0.27.0: a waiting card opens by itself when its terminal (and tab) gets focus, unless another card is open
  (the card polls `hyprctl activewindow` every 0.8 s while hidden; touch.py passes CT_TERM_ADDR/CT_TERM_TITLE).
  (`question-card/shell.qml`; `scripts/fx.py` picks effect and colours). Never `matrix`/`thunderstorm` (unpaced they write GBs). `CLAUDE_TOUCH_FX=0` turns it off.
  Needs a `/plugin` update and a Claude Code restart to load.
- Critter help mode (`~/.config` `5271bf8`): runs back to its bed and jumps there; the "I need your help!" bubble is
  its own small layer window under the bar (bar widgets drew over the in-bar one).

### Claude Pulse bar plugin; critter click opens it (2026-12-09, `~/.config` `e2d2156`)
- `omarchy plugin add https://github.com/iammhador/omarchy-claude-pulse.git` (upstream `206713b`, reviewed copy in
  `~/.local/share/claude-pulse-src/repo`), in the bar's left section. Reads `~/.claude` sessions and transcripts,
  sends the Claude Code OAuth token only to `api.anthropic.com/api/oauth/usage` (every 5 min, never rewrites it),
  and checks status.claude.com and the npm registry. Writes `~/.cache/claude-pulse/`, `~/.local/state/claude-pulse/`.
  Plays sounds and shows its own alert cards (finished, needs approval, questions).
- A critter click opens the Pulse panel right under the critter (`~/.config` `0f9af03`): Pulse is patched with an
  `openAt(x, width)` IPC call, the critter sends its bar position (a hidden touch question still comes first;
  without Pulse it focuses Claude Code as before). Both patches: `~/.config/omarchy/plugin-patches/`, re-apply after
  `omarchy plugin update`; both plugin folders are `ignore = dirty` in `~/.config/.gitmodules`.
- Undo: `omarchy plugin remove io.github.iammhador.claude-pulse` (the critter then falls back by itself).

### Claude Critter bar plugin, with a help mode (2026-12-09, `~/.config` `679b6ab`, `~/.claude` `2530135`)
- `omarchy plugin add https://github.com/airtzro/claude-critter` (upstream `05355fa`, reviewed copy in
  `~/.local/share/claude-critter-src/repo`), enabled in the bar's right section. Its `install-hooks.sh`
  added 11 async hooks to `~/.claude/settings.json` (backup `settings.json.bak.<timestamp>`).
- Local patch `~/.config/omarchy/plugin-patches/airtzro.claude-critter.patch` (see the README there):
  the critter answers the `claude-waiting` IPC target. While a claude-terminal-touch card is hidden it
  bounds around waving with "!" and an "I need your help!" bubble; tapping it reopens the card.
  `kingof9x.claude-waiting` is disabled in its place (same IPC target: enable only one).
- Patch also (`~/.config` `1ed3c5a`): help mode still moves when Hyprland animations are off (power-saver-look.py
  turns them off in power-saver, and Omarchy then reports reduced motion, which keeps the critter in bed); other
  moods rest then. With its bed in the left section it roams right, up to the clock (upstream gave it no room there).
  It now finds Omarchy 4.6's centre widgets again (upstream looked for a removed `boxStart` property, so it walked
  over the clock) and has a drop shadow.
- **After `omarchy plugin update airtzro.claude-critter`:** re-apply the patch (`git apply`, see README).
- Undo: `install-hooks.sh --remove`, `omarchy plugin remove airtzro.claude-critter`,
  `omarchy plugin enable kingof9x.claude-waiting --section right`.

### Internal mic boost lowered to +10 dB (2026-12-09, not in git)
- `Internal Mic Boost` was at 3 (+30 dB) on top of `Capture` 63 (+30 dB): a quiet room clipped 12% of
  samples, so Superwhisper only made out the last few words of a dictation. Set with
  `amixer -c 1 sset 'Internal Mic Boost' 1` (+10 dB; room noise stdev ~3100, no clipping; 0 gave ~1000).
- Kept by ALSA's own state (`alsa-restore.service` saves at shutdown). Undo: same command with 3.
- After an update: `amixer -c 1 sget 'Internal Mic Boost'` should still say 1.

### Claude Waiting bar widget (2026-12-09, `~/.config` `10d2a5a`)
- `~/.config/omarchy/plugins/kingof9x.claude-waiting/`, put on the bar's right section. Hidden (no width)
  until a claude-terminal-touch question card is hidden; then a red question icon. Tapping it runs
  `qs ipc -n -p <card shell.qml> call claudeTouch restore`. IPC: `omarchy-shell claude-waiting show <path>|hide|ping`.
- Replaces the card's floating "Claude is waiting" pill (still used if the widget isn't on the bar).
- Undo: `omarchy bar` to remove it, then delete the folder.

### Afterburn theme and extras, theme not active (2026-12-09, `~/.config` `43f887b`..`f2404cf`)
From `silverwulf212/omarchy-afterburn-theme` @ `1be4011`. Its `extras/install.sh` was run with the
final `omarchy theme set` taken out. The active theme stays Starship. Chosen step by step:
- **Installed:** base theme `~/.config/omarchy/themes/afterburn` plus six editions `afterburn-{cyber,lite,
  overdrive,phantom,redline,voltage}` (untracked, like other themes). cursor-fx (pinned `252df6c`):
  `~/.local/bin/cursor-fx`, `ghostty/{shaders,cursor-effects}/` (committed), pi extension
  `~/.pi/agent/extensions/cursor-fx.ts`, and `showHardwareCursor: true` in `~/.pi/agent/settings.json`.
  The theme-set hook `50-afterburn-extras` (committed). Subtle pack: `~/.local/bin/afterburn{,-watch}`
  (links), `~/.config/afterburn/afterburn.conf` (HEAT_SOURCE=pressure, git-ignored), user unit
  `afterburn-watch.service` (enabled, git-ignored; the hook starts it only on Afterburn themes),
  `~/.local/share/applications/afterburn-colors.desktop`. Two lines at the end of `~/.bashrc` (cursor-fx
  Enter hook, fail flash). The hook switches starship `error_symbol` to a red `❯` on Afterburn only.
  Lock plugin clone `~/.config/omarchy/plugins/afterburn.lock` (git-ignored), enabled only on Afterburn
  themes. While it is in use, Omarchy lock-screen updates don't reach it.
- **Skipped:** font switch (kept OpenDyslexic). Boot/login screen
  (`omarchy-plymouth-set-by-theme` doesn't exist on Omarchy 4.6). Ghostty was already the default.
- **Backups:** `~/.local/state/afterburn-prep-backup-20261209/` (bashrc, starship.toml, pi settings).
  Afterburn's own state is in `~/.local/state/afterburn/`.
- **Undo:** `~/.config/omarchy/themes/afterburn/extras/uninstall.sh`.
- **Update:** `omarchy theme update`, then re-run `extras/install.sh`. That ends with `omarchy theme
  set afterburn`, so switch back afterwards if you want to stay on another theme.

### claude-terminal-touch: menu fix, queue, question card, icons, own git repo (2026-12-08, v0.15.0)
- The plugin source `~/Work/claude-terminal-touch/` is now a git repo.
- Fix (`ae14922`): rows with a description were sent as `label<TAB>desc`, which `omarchy-menu-select` reads as
  `<glyph><TAB><label>`, so option labels were squashed into the icon slot. Rows now start with an empty glyph.
- An on-screen keyboard for "Type my own answer…" was tried and fully undone the same day: wvkbd (`2626a80`, AUR,
  with `scdoc`) and then squeekboard (`f44f9da`, repo, with `gnome-desktop`, `gnome-desktop-common`, `feedbackd`,
  `libgmobile`, `gsound`). Neither can float (both dock full-width at the bottom), so the user dropped it.
  All those packages are removed, the code is reverted (`6c39277`), and the wvkbd backup is deleted.
- v0.7.0: questions from several sessions queue instead of replacing the open menu (lock file
  `$XDG_RUNTIME_DIR/claude-terminal-touch/menu.lock`), and long questions wrap as rows above the answers.
- v0.8.0: answers are numbered and extra rows have icons.
- v0.9.0: a question too long for the menu prompt shows as a paragraph in a click-through Quickshell card above
  the menu (`scripts/question-card/shell.qml`), replacing the wrapped rows from v0.7.0.
- v0.10.0: the card is joined to the top edge of the menu box. The box position comes from sizes measured on
  Omarchy 4.6 (replaced in v0.12.0).
- v0.11.0: question and answers merged into one card (light grey divider, smaller dimmer question text);
  "Type my own answer" uses the plugin's own Quickshell text box with a visible cursor.
- v0.12.0: the card takes its size, colors and font from Omarchy's own `Commons` (Style, Color) through a link
  `scripts/question-card/Commons -> /usr/share/omarchy/shell/Commons`, repeating Menu.qml's formulas; the
  `MENU_*` measurements are gone. If an Omarchy update renames those Style values or changes the menu's layout,
  the card may misplace or fail to load (the menu still works without it). touch.py recreates the link if missing.
- v0.12.1: approvals for AskUserQuestion itself are allowed at once, so no Yes/No prompt with raw JSON comes before a question.
- v0.13.0 (2026-12-09): a Back row from the 2nd question of a set, and a "Check your answers" screen before sending.
- v0.14.0 (2026-12-09): questions and answers are drawn in the plugin's own single Quickshell window (styled from
  Omarchy's Commons) instead of a card over omarchy-menu-select; the Omarchy menu is only the fallback now.
- v0.14.1: "Claude asks" 11 px, question 14 px (fixed, user's choice).
- v0.15.0: Back on the review screen; a tap outside or Esc shrinks the window to a "Claude is waiting" bar
  (layer `claude-touch-waiting`) instead of closing it.
- Installed copy updated with `claude plugin marketplace update kingof9x-claude-terminal-touch` and
  `claude plugin update claude-terminal-touch@kingof9x-claude-terminal-touch`; old cache folders
  `0.1.0` to `0.14.1` remain beside `0.15.0` (same script).
- Undo the fix: `git -C ~/Work/claude-terminal-touch revert ae14922`, then rerun both update commands.

### Touch-sized top bar (2026-12-09, `~/.config` `2f91de3`..`f46fc6f`)
- `~/.config/omarchy/shell.toml`: `[bar]` tokens raised so the bar is 28 px with 21 px icons
  (values are multiplied by the 11/12 font scale), `[font] body = 18` (workspace numbers, clock,
  popup text), `[spacing] scale = 1.3` (wider workspace slots, roomier popups).
- `~/.config/hypr/monitors.lua`: `reserved_area` top 2 px on eDP-1, so the whole bar sits 2 px
  below the panel edge. Scale and rotation still come from the monitor panel.
- Mic (`kingof9x.dictate`) and touch dock (`kingof9x.tomb-stone`) buttons are both ~111 px wide with
  the glyph centred, and follow `Style.bar.iconSize`. `kingof9x.power` battery button width now
  follows its gauge.
- Weather widget cloned as `kingof9x.weather` (`40a52c6`): the weather glyphs draw small and high in
  this font, so the bar icon is redrawn with per-glyph corrections. Re-applied after updates by the
  same post-update hook as `kingof9x.power`; notes in its `CUSTOMIZATIONS.md`.
- After an Omarchy update: check the `[bar]` token names in `/usr/share/omarchy/shell/Commons/Style.qml`
  still exist, and `omarchy restart shell` after editing a plugin (reload is unreliable).

### Dictate button on the bar (2026-12-08, `~/.config` `07ccf6e`)
- Bar widget `kingof9x.dictate` (`~/.config/omarchy/plugins/kingof9x.dictate/`), right section.
  Tap: `superwhisper record` (toggle) so the text pastes into the focused window, e.g. a Claude
  Code prompt. Red while recording, hourglass while transcribing, right-click cancels.

### Pinch to zoom terminal text (2026-12-08, `/etc` `7c10d78`)
- System service `gpd-pinch-zoom.service` runs `/etc/gpd-pocket4/pinch-zoom.py` (python-evdev).
  It reads the touchscreen without grabbing it, so taps and scrolling still reach apps. A
  two-finger pinch sends the zoom keys through a virtual keyboard (uinput), but only when the
  focused window is a terminal (foot, Alacritty, Ghostty, kitty), asked through the Hyprland socket.
- Source and installer: `~/Work/gpd-pinch-zoom/`. Unit added to `/etc/.gitignore` allow-list.
- Undo: `systemctl disable --now gpd-pinch-zoom`, remove the script and unit, commit in `/etc`.
- 2026-12-10 (`/etc` `d06c4f2`): one-finger swipe scrolls Claude Code. Claude Code's full-screen
  view turns on mouse reporting; Ghostty then sends a touch swipe as a click, so it did not scroll.
  The service now adds a virtual mouse `GPD Pocket 4 Touch Scroll` (Hyprland: `gpd-pocket-4-touch-scroll`).
  When one finger moves up or down and a `claude` process runs in the focused window, it moves the
  pointer to the window centre and sends wheel steps. Speed: `SCROLL_STEP` (bigger = slower).
  Rotation is read from the touch dock's `touch-transform` file. Install updates with
  `pkexec bash ~/Work/gpd-pinch-zoom/install.sh "<commit message>"` (now restarts the service and uses
  the owner's git identity). Undo: reinstall `pinch-zoom.py.orig-2026-12-10` from that folder.
- Same day, `~/.config` `1813d09`: Ghostty `mouse-scroll-multiplier` 0.95 -> 50 (user's request).
- Same day (`/etc` `ec64596`): touch scroll step 0.05 -> 0.15 (too fast). The user tunes it in
  `~/.config/gpd-touch-scroll.conf` (`step = <n>`, bigger = slower, read when all fingers lift; no root).
  That file is NOT in the `~/.config` git repo (allow-list .gitignore); back it up by hand.
- Same day (`/etc` `b951c2c`): the service now GRABS the touchscreen. Touches on a window that
  runs `claude` (no bar/popup on top) are handled by the service: swipe = wheel, short tap = left
  click at the finger, pinch = zoom; Ghostty never sees them, so no text selection. All other
  touches go through the virtual copy `GPD Pocket 4 Touchscreen` (Hyprland `gpd-pocket-4-touchscreen`).
  Rotation maths fixed from a calibration run (transform 3: screen x = v, screen y = 1 - u).
  If touch misbehaves: `pkexec systemctl stop gpd-pinch-zoom` gives the plain touchscreen back
  (the kernel drops the grab when the process ends). Older versions in ~/Work/gpd-pinch-zoom:
  `pinch-zoom.py.orig-2026-12-10` (pinch only), `pinch-zoom.py.v2-scroll-2026-12-10` (scroll, no grab).
- Same day (`/etc` `e6deba4`, `2ceff0f`): one journal line per touch (`journalctl -u gpd-pinch-zoom`:
  raw, transform, screen, layout, route). Portrait test showed transform 0 maps right; the bug was
  the rotation file being read only after fingers lift, so the first touch after a turn used the old
  rotation. Now read at every touch start. User confirmed portrait works; log removed again.

### claude-terminal-touch Claude Code plugin (2026-12-08, `~/.claude` `d7fe110`)
- Ran `claude plugin marketplace add ~/Work/claude-terminal-touch` and
  `claude plugin install claude-terminal-touch@kingof9x-claude-terminal-touch` (user scope, v0.1.0).
- `settings.json` gets `extraKnownMarketplaces` and `enabledPlugins` (in git). Outside git: `~/.claude/plugins/known_marketplaces.json`,
  `installed_plugins.json` and a copy in `plugins/cache/kingof9x-claude-terminal-touch/`. At runtime it writes flag files in `$XDG_RUNTIME_DIR/claude-terminal-touch/`.
- Hooks zoom the terminal in (Ctrl+= x4 through `hyprctl sendshortcut` in foot) on questions and approvals, and back out (Ctrl+0) afterwards. `CLAUDE_TOUCH=0` turns it off.
- Full log: `~/Work/claude-terminal-touch-install.log`.
- Undo: `claude plugin uninstall claude-terminal-touch@kingof9x-claude-terminal-touch`, then
  `claude plugin marketplace remove kingof9x-claude-terminal-touch`.

### Fingerprint reader reconnected in a sleep hook (2026-12-08, `/etc` `7d14a40`..`e5b066b`)
- After hibernation the reader (2808:0752) is stuck (kernel: `usb 3-3.3: WARN: invalid context state`):
  even a fresh fprintd prompts but never reads a finger. Reconnecting it (USB `authorized` 0 then 1) fixes it.
- First attempt (`7d14a40`, `42afb18`, `d7d63ed`) did the reconnect in `fprintd-sleep-start.service`. It raced with the
  lock screen, which starts fprintd on wake: the reconnect then left fprintd with a dead connection ("device unconfigured").
- Now (`3564392`): `/etc/gpd-pocket4/fingerprint-sleep-hook`, linked from `/usr/lib/systemd/system-sleep/gpd-fingerprint`
  (**symlink outside git**; systemd only reads hooks from `/usr/lib`). Hooks run while user.slice is frozen: `pre` stops
  fprintd, `post` stops it; only after hibernate variants does it also run `/etc/gpd-pocket4/fingerprint-reset.sh`
  (reconnects, waits until configured) and wait 2 s more (`e5b066b`). Reconnecting after plain suspend broke the reader
  ("Device not responding to setup address" when fprintd opened it 0.7 s later; the lock screen's claim then hung).
  `fprintd-sleep-stop/start.service` were disabled and removed. Omarchy's own hook `fprintd-resume` (not package-owned)
  only try-restarts fprintd, a no-op once the hook has stopped it.
- Undo: `rm /usr/lib/systemd/system-sleep/gpd-fingerprint`; restore the services from `/etc` git (`git show d7d63ed:...`)
  and `systemctl enable` them.
- After an Omarchy update: check the symlink still exists.

### AMD Monitor launcher for amdtop (2026-12-08/09, not in git)
- Installed `amdtop` from the AUR (built with makepkg using a temporary `rust`, installed with pacman -U, then `rust` was removed).
- On 2026-12-08 Activity Monitor was pointed at amdtop; on 2026-12-09 that was undone, so
  `~/.local/share/applications/Activity Monitor.desktop` matches Omarchy's shipped copy again (runs btop).
- Added `~/.local/share/applications/AMD Monitor.desktop` with `omarchy tui install "AMD Monitor" amdtop float btop`,
  plus a Comment and Keywords (amdtop, system, monitor, gpu, npu). Opens in the default terminal as a floating `TUI.float` window.
- The orange flecks around amdtop are Ghostty's Embers cursor effect (`~/.config/ghostty/cursor-effects/embers.conf`), not amdtop.
- Undo: `omarchy tui remove "AMD Monitor"`, optionally `yay -Rns amdtop`.

### OpenDyslexic everywhere (2026-12-08, `~/.config` `7e54bfe`)
- Installed `otf-opendyslexic-nerd` (official repo, pacman via pkexec).
- `~/.config/fontconfig/conf.d/60-opendyslexic.conf` (now tracked in `~/.config`):
  puts `OpenDyslexic Nerd Font Propo` first wherever Liberation Sans/Serif is in the
  pattern, which covers sans-serif, serif, system-ui, Arial, Times and Helvetica,
  because Omarchy's `50-omarchy.conf` maps those to Liberation. Kept outside
  `fonts.conf` on purpose: `omarchy font set` overwrites `fonts.conf`.
- Monospace: `omarchy font set "OpenDyslexicM Nerd Font"` (terminals, bar, `fonts.conf`).
- GTK (gsettings, not in git): `font-name` `OpenDyslexic Nerd Font Propo 11`,
  `document-font-name` `... 12`, `monospace-font-name` `OpenDyslexicM Nerd Font 11`.
  Previously `Adwaita Sans 11` and `Adwaita Sans 12`.
- Chrome and all Brave channels: `webkit.webprefs.fonts` standard/sans/serif set to
  the Propo font and fixed set to OpenDyslexicM in each `Default/Preferences`
  (backups `Preferences.bak-fonts-*`). Shown at chrome://settings/fonts.
- To undo: delete `60-opendyslexic.conf`, run `omarchy font set "JetBrainsMono Nerd Font"`,
  `gsettings reset` the three keys, and pick the old fonts in the browsers' font settings.

### Larger fonts (2026-12-08 01:50, `~/.config` `3a0dbbb`)
Terminals 7 -> 8 (foot, alacritty, ghostty), kitty 7 -> 9, `omarchy/shell.toml`
`[font] base-size` 9 -> 12. Same commit time: `e45e1af`, the git-history widget's
`Model.js` gained `parseStatus`/`parseDiff` (work in progress).
An `omarchy refresh` of a terminal config would put the stock size back.

### Double-click to run AppImages (2026-12-08, not in git)
- Folio had no app for AppImages (they sniff as `application/x-pie-executable`).
- Added `~/.local/bin/run-appimage` and the hidden entry
  `~/.local/share/applications/run-appimage.desktop`. The entry declares AppImage and
  executable types. Folio only reads defaults from `mimeapps.list`, so these were also set with
  `xdg-mime default run-appimage.desktop` for `application/vnd.appimage`,
  `application/x-iso9660-appimage`, `application/x-pie-executable` and `application/x-executable`
  (4 lines in `~/.config/mimeapps.list`; that file is git-ignored in `~/.config`).
- The script runs a file only if it has the AppImage magic bytes and is executable.
  Other programs get a notification and are not run. It starts the AppImage with
  `uwsm-app`, from the AppImage's folder.
- Undo: delete the 4 `run-appimage.desktop` lines from `~/.config/mimeapps.list`, delete both
  files, then `update-desktop-database ~/.local/share/applications`.

### GitHub SSH host key (2026-12-08, not in git)
- Added `github.com` (ED25519) to `~/.ssh/known_hosts` by an `ssh -T git@github.com` check
  while checking why the Toast AppImage can't download `kingof9x/toast-rs` (it needs a
  GitHub sign-in; this machine has none). Harmless; undo: `ssh-keygen -R github.com`.

### Speaker DSP (2026-12-08)
- Installed `gpd-pocket-4-pipewire` (AUR, by the Kittenlabs author) with its
  dependencies `bankstown` (AUR) and `lsp-plugins-lv2` (repo); `rust` was added
  as a build dependency. The packages were built with makepkg from reviewed
  PKGBUILDs and installed with `pacman -U`. They are not yay-tracked builds, but
  `yay -Sua` will still pick up AUR updates.
- Files: `/usr/share/pipewire/pipewire.conf.d/sink-gpd-pocket-4.conf` plus two
  correction `.wav` files there, all owned by pacman. They add the sink "GPD Pocket 4
  Speakers" (`audio_effect.convolver`), which feeds the ALC245 speaker sink.
- The default sink was set to it with `wpctl set-default` (WirePlumber state in
  `~/.local/state/wireplumber/`, not in git). Headphones on the jack also go
  through the DSP; to bypass it, pick "Ryzen HD Audio Controller Analog Stereo".
- Undo: `sudo pacman -Rns gpd-pocket-4-pipewire bankstown lsp-plugins-lv2 rust`,
  then `systemctl --user restart pipewire wireplumber`.

### Windows VM, recorded after the fact (2026-12-08)
Made on 2026-12-07 and 2026-12-08 without being logged; tracked on 2026-12-08.
- In git now: `/etc` `5aff068` (`winplugd.service`, `/etc/winplug/winplug.conf`),
  `~/.config` `4cca5b4` (`windows/krb5.conf`: no DNS lookups for a KDC, for RDP).
- winplug (2026-12-07 21:59), installed by `~/.local/share/winplug-src/system/install.sh`:
  `/usr/local/bin/winplug`, `/usr/local/lib/winplug/winplugd.py`, the unit and
  settings above, `winplugd.service` enabled and started; it also adds the USB
  bind mount (`/dev/bus/usb`) to the VM compose and changes the `Exec=` of
  `~/.local/share/applications/windows-vm.desktop` (original kept in
  `X-Winplug-Original-Exec=`). Undo all of it, as root:
  `~/.local/share/winplug-src/system/uninstall.sh` (detaches USB devices from
  Windows first). The folder's top-level `uninstall.sh` only removes a bar widget.
- `/var/lib/omarchy/windows/docker-compose.yml` (root-owned, holds the guest
  password, so not in git): written by `omarchy windows vm install`, then patched
  by winplug as above. Rerunning the install rewrites it.
- `~/.windows/`: VM rebuilt 2026-12-08 00:27-00:33 from `custom.iso`
  (5.4 GB), 64 GB `data.img`. Undo: `omarchy windows vm remove`, then reinstall.
- `~/.config/windows/credentials`: guest password for RDP, not in git.

### Power profile follows battery use (2026-12-07)
- **Hyprland look** (`~/.config` `05b2c90`): `hypr/power-saver-look.py`, started by
  `o.launch_on_start(...)` in `hypr/autostart.lua`. In power-saver: eDP-1 at
  60 Hz, blur and animations off (runtime `hyprctl eval`, never saved). Leaving
  power-saver runs `hyprctl reload` (back to 144 Hz). Watches the profile with
  `gdbus monitor` (plain `dbus-monitor` is refused for users on this bus).
- **Kernel settings** (`/etc` `7f277bd`): `power-profile-tweaks.service` runs
  `/etc/gpd-pocket4/power-profile-tweaks.sh`. Power-saver: PCIe ASPM
  `powersupersave`, `amdgpu/panel_power_savings` 3. Otherwise `default` / 0.
  Reapplied after resume.
  Redo: copy files from `pkg-backup/etc-files/`, `systemctl enable --now power-profile-tweaks`.
- Undo: remove the autostart line; `systemctl disable --now power-profile-tweaks`.

### Swap priority for hibernation (2026-12-07, `/etc` `01f6eb7`)
`/etc/fstab`: `/swap/swapfile none swap defaults,pri=200 0 0` (was `pri=0`), so
it is used before zram (100) and hibernation doesn't fail with Error -12.
Activate with `swapoff /swap/swapfile && swapon -a` (`swapon <path>` ignores fstab options).

### Fingerprint reader, FocalTech 2808:0752 (2026-12-07)
1. **Driver.** Upstream libfprint doesn't support 0752. Build AUR `libfprint-ft9201`
   with the PKGBUILD in `pkg-backup/libfprint-ft9201/`. The only edit:
   `provides=('libfprint-2.so=2-64' 'libfprint=1.94.4')`. The AUR's plain
   `libfprint-2.so` doesn't satisfy fprintd's versioned dependency, so pacman
   refuses the swap. Or install the built package directly:
   `pacman -U ~/.local/share/pkg-backup/libfprint-ft9201-1.94.4_20250219-1-x86_64.pkg.tar.zst`
   (answer yes to removing libfprint-git). Revert: `pacman -S libfprint-git`.
2. **No USB autosuspend** (`/etc` `e9d8104`): `/etc/udev/rules.d/61-focaltech-no-autosuspend.rules`
   sets `power/control=on`. The driver's own rule sets `auto`. The reader can't
   wake from it, re-enumerates, and enrollment "fails before it starts".
3. **Sleep** (`/etc` `e9d8104`): `fprintd-sleep-stop.service` (WantedBy `sleep.target`)
   and `fprintd-sleep-start.service` (WantedBy suspend, hibernate, hybrid-sleep,
   suspend-then-hibernate targets). `systemctl enable` both. **Replaced 2026-12-08** by
   the sleep hook `gpd-fingerprint` (see the entry at the top).
4. Enroll: `omarchy setup security fingerprint`. Right index finger enrolled;
   works for sudo/polkit.

### Claude Desktop keyring (2026-12-07, not in git)
`~/.config/claude-desktop-flags.conf` contains `--password-store=gnome-libsecret`.
Electron doesn't recognise Hyprland and otherwise stores credentials unencrypted.
GNOME Keyring was already installed and running.

### Earlier on 2026-12-07 (before this record; see the repos)
- `/etc`: hibernation (`2d3e28c`, `omarchy hibernation setup`: swap file,
  `resume.conf`, resume hook), touchpad scroll reversal (`47bebd0`,
  `gpd-touchpad-scroll.service` + `/etc/gpd-pocket4/touchpad-scroll-fix.py`), fan boost
  (`dbb1257`, `gpd-fan-boost*.service` + `/etc/gpd-pocket4/fan-boost.py`), panel
  rotation for early boot (`/etc/cmdline.d/gpd-pocket4-panel.conf`).
- `~/.config`: touchscreen rotation, terminal/shell font sizes, bar and dock
  plugins (Plugin Manager, Tomb Stone, cloned power and notifications plugins,
  Omawin USB page, History widget), Claude Code icon. `git -C ~/.config log` lists them.
- Windows VM: see its entry above.

## Update risks to check
- **`omarchy update` runs `yay -Sua --noconfirm`.** If the AUR ever bumps
  `libfprint-ft9201`, yay rebuilds it from the AUR PKGBUILD without the
  `provides=` fix. The transaction then fails (fprintd's dependency) and the
  update stops there. Fix: rebuild from `pkg-backup/libfprint-ft9201/PKGBUILD`
  with the new version, or add `libfprint-ft9201` to `IgnorePkg` in `/etc/pacman.conf`.
- **Omarchy reinstalling libfprint-git:** migration `1785090473` only acts when
  both libfprint and libfprint-git are missing, and it has already run. The
  fingerprint setup keeps a vendor fork. A future migration could still swap
  it: after the update, `pacman -Q libfprint-ft9201` and `fprintd-list $USER`.
- **Kernel update:** nothing here is a kernel module, so no rebuild needed.
  `/etc/cmdline.d/` options survive; Omarchy rebuilds the UKI.
- **`omarchy refresh hyprland`** would overwrite `hypr/autostart.lua` (backed up)
  and drop the power-saver-look line.
- **First cold boot with the `/etc/cmdline.d/` options** (see the top): check the LUKS prompt is
  rotated and `/proc/cmdline` has them. If the screen is upside down, see `gpd-pocket-4.md`.
- **Omarchy shell updates don't reach the clones:** `kingof9x.monitor`, `kingof9x.weather`,
  `kingof9x.power`, the notifications clone, `afterburn.lock`. Patched git plugins
  (`airtzro.claude-critter`, `io.github.iammhador.claude-pulse`) only change on `omarchy plugin update`;
  re-apply `~/.config/omarchy/plugin-patches/` then.
- **Screensaver:** `~/.cargo/bin/omarchy-launch-screensaver` still shadows Omarchy's, so screensaver
  fixes in 4.6.1 won't show until it is uninstalled.
- **claude-terminal-touch** links `/usr/share/omarchy/shell/Commons`; if 4.6.1 renames Style values the
  question card may misplace or fail (the Omarchy menu fallback still works).


## Check after the update
```
# Fingerprint
pacman -Q libfprint-ft9201 fprintd; fprintd-list $USER; fprintd-verify
cat /sys/bus/usb/devices/*/power/control  # reader 'on'
# Hardware services (all should say active / enabled)
systemctl is-active gpd-touchpad-scroll gpd-fan-boost winplugd power-profile-tweaks gpd-pinch-zoom
amixer -c 1 sget 'Internal Mic Boost' | grep 'Front Left'   # 1 [33%] [10.00dB]
wpctl get-volume @DEFAULT_AUDIO_SOURCE@   # 0.68 (sets the boost above)
omarchy-shell claude-waiting ping   # ok (answered by the patched critter)
grep -c kingof9x ~/.config/omarchy/plugins/airtzro.claude-critter/BarWidget.qml   # >0: help-mode patch still applied
grep -c kingof9x ~/.config/omarchy/plugins/io.github.iammhador.claude-pulse/BarWidget.qml   # >0: openAt patch still applied
systemctl is-enabled power-profile-tweaks gpd-fan-boost-resume
journalctl -b | grep 'ordering cycle'   # empty
ls -l /usr/lib/systemd/system-sleep/gpd-fingerprint   # -> /etc/gpd-pocket4/fingerprint-sleep-hook
# Swap and hibernation
swapon --show=NAME,PRIO        # swapfile 200, zram 100
cat /proc/cmdline              # resume=, resume_offset=, panel_orientation, fbcon=rotate:1, rtc_cmos.use_acpi_alarm=1
# Desktop
pgrep -f power-saver-look.py   # running
hyprctl monitors | grep -i transform   # eDP-1 transform 3
wpctl status | grep -A2 Filters   # audio_effect.convolver present
winplug doctor   # two FAILs are expected: app entry and bar plugin. The bar uses kingof9x.omawin,
                 # which starts Windows with omarchy-windows-vm launch; winplug's own plugin and entry are unused.
git -C ~/.config status --short   # empty: no Omarchy refresh overwrote a tracked file
# Added 2026-12-09
uname -r; pacman -Q linux-omarchy   # same version: the new kernel actually booted
hyprctl configerrors           # empty
hyprctl getoption cursor:no_warps | head -1   # bool: true
P=$(tr '\0' '\n' </proc/$(pgrep -f 'quickshell -n -p /usr/share/omarchy/shell')/environ | sed -n 's/^PATH=//p'); PATH=$P bash -c 'command -v omarchy-launch-screensaver'   # ~/.cargo/bin/...
diff <(pacman -Qqe) ~/.agents/snapshots/2026-12-09-pre-update/packages-explicit.txt
diff <(systemctl list-unit-files --state=enabled --no-legend | awk '{print $1}') \
     <(sed -n '/## enabled system units/,/## enabled user units/p' ~/.agents/snapshots/2026-12-09-pre-update/state.txt | grep -v '^##')
```
By hand: touchpad scroll direction, pinch zooms text in foot, touchscreen taps land under the finger, the
boot/LUKS screen is rotated, the bar shows the custom plugins, suspend and resume.

### Touch dock (kingof9x.tomb-stone): auto-rotate fixed, manual + auto buttons (2026-12-09)
- Code is in `~/.config` git (commit "Touch dock: working auto-rotate…").
- Not in git: `~/.local/state/kingof9x.tomb-stone/touch-transform` (0–3), the touchscreen's
  turn, written by `helpers/rotate.sh` and read by `~/.config/hypr/input.lua`. The screen's
  turn is saved by Omarchy in `~/.local/state/omarchy/monitors/settings`.
- Landscape = transform 3; portrait = 2 with the hinge on the right (the Portrait button), 0 with it on the left (auto only). Sensor x = +900 is hinge-right (mxc4005).
- `~/.config/hypr/tombstone-devices.lua` is no longer written or used (it was never loaded).
- Undo: revert the commit and delete the state file, then `hyprctl reload`.

### Afterburn Cyber Orange theme (2026-12-09)
- New theme `~/.config/omarchy/themes/afterburn-cyber-orange` (git-ignored by `~/.config`, like every
  `afterburn-*` folder): a copy of `afterburn-cyber` turned back to orange. Palette = base Afterburn orange
  (`afterburn_cool = #e8703a`); red/yellow/green/magenta stay as in Cyber. Cyber knobs kept (slow turn, dim
  0.12, glow 17, falling lock embers); icons Yaru-dark. Cyber's own still, heat variants and unlock.png
  rotated with `magick -modulate 100,100,56` (unlock 50.5); live loop `live-amber-path.mp4` from
  `live-phosphor-path.mp4` with ffmpeg `hue=h=-89`; stills 2-6 are the base originals.
- Cursor effect `cyber-orange` (`~/.config` commit c4db107): `ghostty/cursor-effects/cyber-orange.conf` +
  `ghostty/shaders/cyber-orange-cursor.glsl` = cyber-cursor.glsl with orange RAIN_COLOR/TRAIL_COLOR.
- Two local commits in the afterburn theme repo (`extras/afterburn-theme.sh`): `cyber-orange` added to
  `AB_CURSOR_FX_NAMES`, and `ab_edition_file` accepts hyphenated names. **After `git pull` of the theme**
  (or re-running its installer), check both are still there, or the theme falls back to embers/defaults.
  Check: `afterburn status` on this theme shows `CURSOR_FX cyber-orange (edition)`.
- Undo: `omarchy theme set afterburn-cyber`, delete the theme folder, revert those commits.

### Tomb Stone Pin also pins the app dock (2026-12-11, task `2026-12-11-tombstone-pins-dock`)
- `kingof9x.tomb-stone`: while the touch dock is pinned and shown, `helpers/dock-pin.sh on` sets the
  Omarchy dock to `always` (`omarchy-dock visibility`, writes `shell.json`) and adds the dock's band
  (xs + 36*fontScale + 2*md px) to `general:gaps_out` on the dock's edge with `hyprctl eval` (live only).
  The stock dock has `exclusiveZone: 0`, and a layer zone or `reserved_area` would push the dock in too,
  so the gap is the way to keep tiled windows clear. Floating windows are not moved.
- Unpin, Hide or a shell restart runs `off`: old visibility (key removed if it had none) and gap come back.
  Saved values: `~/.local/state/tomb-stone/`. A Hyprland reload while pinned re-applies the gap.
- After an Omarchy update, check DockWindow.qml still has `exclusiveZone: 0` and the same slot size.
- Undo: `undo-task 2026-12-11-tombstone-pins-dock` (unpin first).

### Touch scrolling in the app menu (2026-12-11, task `2026-12-11-menu-touch-scroll`)
- `omarchy plugin clone omarchy.menu` made `kingof9x.menu` (shell.json now uses it, `omarchy.menu` disabled).
- `kingof9x.menu/Menu.qml`: a touchscreen-only `DragHandler` on `resultList` scrolls the list and flings
  at release. It takes the touch from the row's MouseArea after the drag threshold, so a tap still opens a row.
- The clone does not get Omarchy updates. After an Omarchy update that changes the menu, re-clone and
  re-add the DragHandler (search for "kingof9x" in Menu.qml).
- Undo: `undo-task 2026-12-11-menu-touch-scroll`.

### Critter tap opens questions again; Claude Terminal Touch plugin (2026-12-11, task `2026-12-11-claude-touch-plugin`)
- Cause: `kingof9x.claude-waiting` was back on the bar (since `~/.config` 7070e40, 2026-12-09) and won the
  `claude-waiting` IPC target in 27 shell starts; then cards could not join Clawd's line and a tap opened Pulse.
  Fix (`~/.config` 27797d1): widget off the bar (`omarchy plugin disable`), its IpcHandler `enabled: false`,
  manifest says "Old". Check: no "will not be used ... claude-waiting" in `journalctl --user` after a restart.
- New service plugin `kingof9x.claude-touch` ("Claude Terminal Touch", in `plugins` of shell.json): the
  on/off switch. claude-terminal-touch 0.29.0 (`~/Work/claude-terminal-touch` 6dea54b) shows no card while
  the plugin folder exists but is not enabled. IPC `omarchy-shell claude-touch status` -> "on".
  Open sessions load 0.29.0 only after a restart (0.28.0 ignores the switch).
- Undo: `undo-task 2026-12-11-claude-touch-plugin`, then the plugin-update commands in that task's note.

### Touch scrolling in the dock's app list (2026-12-11, task `2026-12-11-dock-grid-touch-scroll`)
- `omarchy plugin clone omarchy.dock` made `kingof9x.dock` (shell.json uses it, `omarchy.dock` disabled).
- `kingof9x.dock/AppGrid.qml`, cell MouseArea: touch input (`event.source` not `MouseEventNotSynthesized`)
  scrolls the grid and flings at release; press-and-hold picks the app up to drag it to the dock; hold and
  release opens the app's menu. Mouse behaviour is unchanged.
- The clone does not get Omarchy updates: after a dock change upstream, re-clone and re-add (search "kingof9x").
- Same day: the menu's touch fling (`2026-12-11-menu-touch-scroll`) had the wrong sign; fixed in 9c06ba7.
- Undo: `undo-task 2026-12-11-dock-grid-touch-scroll`.

### Tomb Stone is now Touch Tools; bigger bar while pinned (2026-12-11, task `2026-12-11-touch-tools-rename`)
- `~/.config/omarchy/plugins/kingof9x.tomb-stone` -> `kingof9x.touch-tools` (id, name, shell.json entries,
  logs `touch-tools:`, layer namespace `omarchy-touch-tools`, `TouchTools.js`). State folders:
  `~/.local/state/kingof9x.touch-tools/touch-transform` (read by `hypr/input.lua`) and `~/.local/state/touch-tools/`
  (dock-pin.sh). `~/.config/hypr/tombstone-devices.lua` keeps its name (written by write-rotation.py, read by nothing).
- While pinned and shown, Service.qml puts 1.5x bar sizes into `Color.userShellValues` (in memory, on top of
  `~/.config/omarchy/shell.toml`): bar 24 -> 36 px. Unpin re-reads shell.toml. If Omarchy renames
  `Color.userShellValues`, `mergeShell` or `userShellFile`, this stops working: check after a shell update.
- Copies in `~/Work/omarchy-plugins-and-mods` and `~/Work/github/Omarchy-plugins-and-mods.` still use the old name.
- Undo: `undo-task 2026-12-11-touch-tools-rename`.

### Big touch buttons in the upper right (2026-12-11, task `2026-12-11-touch-targets-right`)
- shell.json: `kingof9x.touch-tools` and `kingof9x.dictate` first in `bar.layout.right`, then `omarchy.spacer`
  size 160, so they sit about halfway between the middle and far-right icons. A spacer, not a new section
  (kingof9x chose this over cloning the bar). Put more touch widgets before the spacer; adjust the size if
  the right side grows or shrinks.
- Undo: `undo-task 2026-12-11-touch-targets-right`.

### files-touched Claude Code plugin (2026-12-11, task `2026-12-11-files-touched`)
- `/plugin` with two lines in one command enabled 7 Anthropic Directory plugins (kept, the user chose them)
  but not files-touched. Added marketplace `claude-mods` (GitHub Plagemes/claude-mods, third party) and
  installed `files-touched@claude-mods` 1.1.2 after a review: no network or shell; a `/files` pane of files
  read/edited/created. Loads in new sessions. Undo: `claude plugin uninstall files-touched@claude-mods`,
  `claude plugin marketplace remove claude-mods`.

### Antigravity Pulse bar plugin (2026-12-11, task `2026-12-11-antigravity-pulse`)
- New plugin `~/.config/omarchy/plugins/kingof9x.antigravity-pulse/`, made after Claude Pulse: Antigravity
  arch logo + used % of the busiest limit in the bar; panel with each model group's 5-hour and weekly
  limits, reset times and recent CLI/app conversations (a CLI one resumes with `agy -r <id>`); right-click
  menu: Follow system theme, New agy session, Open Antigravity app, Open Antigravity Pulse.
- Data: `bin/antigravity-pulse-helper` runs `agy usage --json` (package `antigravity-cli`), so the desktop
  app need not be open (kingof9x uses the CLI; both share one quota). Fallback: the running app's local
  language server (`~/.gemini/antigravity/daemon/hub_*.json`). Last answer cached in
  `~/.cache/antigravity-pulse/last.json`. If `agy usage` output changes after an update, the panel shows
  "no answer".
- Bar entry `kingof9x.antigravity-pulse` in shell.json, next to Claude Pulse. Undo: `undo-task 2026-12-11-antigravity-pulse`.

## 2026-12-11: Claude Code STE and question-tool rules (2026-12-11-claude-ste-rules)
- New file `~/.claude/claude-code.md` (Claude Code only): write replies in ASD-STE100; ask every question with AskUserQuestion and correct options.
- `AGENTS.md` imports it with `@~/.claude/claude-code.md`. Other agents ignore the line.

### Dock back to built-in (2026-12-11, task `2026-12-11-dock-restore`)
- Task `2026-12-11-dock-grid-touch-scroll` cloned `omarchy.dock` to `kingof9x.dock` for touch scrolling in the
  app grid. A clone gets the scoped plugin shell (no `shellConfig`, no `appLibrary`), so the dock lost all
  pinned apps and theme icons. Fix: `omarchy plugin disable kingof9x.dock`, `omarchy plugin enable omarchy.dock`.
  The clone folder stays, unused. Do not clone the dock again: it cannot work as a clone on Omarchy 4.6.1.
  Undo: `undo-task 2026-12-11-dock-restore` (brings the broken clone back).

## 2026-12-11: touch card shows "A, or B?" choices (2026-12-11-touch-or-choices)
- `~/Work/claude-terminal-touch` v0.30.0: for a plain-text question such as "Keep the old file, or delete it?", the Stop card shows each choice as a button, not Yes and No.
- Installed plugin updated with `claude plugin update` (cache 0.30.0). New Claude Code sessions use it.

### Google Drive bar plugin (2026-12-11, task `2026-12-11-google-drive`)
- Package `google-drive-ocamlfuse` 0.9.0 from the AUR (snapshot 3 before). It pulled in AUR deps camlidl,
  ocamlfuse, cppo, ocaml-ocplib-endian, ocaml-lwt and repo OCaml libs. Undo all: `yay -Rns google-drive-ocamlfuse`.
- New plugin `~/.config/omarchy/plugins/kingof9x.google-drive/` (copy of the Omarchy Dropbox plugin), bar right
  after the tray. Sign in mounts `~/GoogleDrive`; the switch mounts/unmounts (unmount writes
  `~/.local/state/kingof9x.google-drive/paused`); the shell mounts at start when signed in and not paused.
  Sign-in data is in `~/.gdfuse/default/` (token, never commit). Recent files read the tool's cache
  (`~/.gdfuse/default/cache/cache.db`, table `resource`): if the list stays empty, check that schema.

## 2026-12-11: touch card shows the reply above the question (2026-12-11-touch-reply-context)
- `~/Work/claude-terminal-touch` v0.31.0: the card shows Claude's reply above the question (full if short, else headings and first sentences, with "Show the full reply").
- Installed plugin updated with `claude plugin update`. New Claude Code sessions use it.

## 2026-12-11 — DJM-S9 audio test (2026-12-11-djm-s9-audio-test)
- Linux sees the Pioneer DJM-S9 (`2b73:000b`) only as MIDI: the kernel has no quirk entry for its vendor-specific audio interface 0.
- Test: reloaded snd-usb-audio with `quirk_alias=2b73000b:2b730017` (DJM-250MK2), runtime only. Probe failed with error -32 (stall). Reloaded with no options; no files changed.
- Next possible step: a real S9 quirk entry (like the DJM-S11 patch in Linux 7.3), built as a patched module.

## 2026-12-12 — Hack the Planet theme (2026-12-12-hack-the-planet-theme)
- Copied `colors.toml`, `icons.theme`, `CREDITS.txt` and `backgrounds/` from kingof9x/Omarchy-plugins-and-mods `themes/hack-the-planet` to `~/.config/omarchy/themes/hack-the-planet/`, then `omarchy theme set hack-the-planet` (was afterburn-cyber-orange).
- Not installed: the repo's SDDM and Plymouth login screens (this machine uses greetd and systemd-boot UKIs), the screensaver text, and the fastfetch logo and config.

## 2026-12-12 — Change History: red only for errors (2026-12-12-change-history-red-errors-only)
- `kingof9x.git-history` icon is red only for errors: git cannot read a repo, `change-ledger.py` fails, an undo or save fails or needs a follow-up, or the GitHub check fails or finds a secret. The card lists them.
- Unsaved own edits show a small accent dot at the bottom right (no red).
- `change-ledger.py`: `~/.claude/settings.json` is "system" when only top-level switches change (Claude Code writes them itself, for example `agentPushNotifEnabled`). Nested edits (hooks, permissions) stay "mine".

## 2026-12-12 — Hack the Planet extras and Chrome colour (2026-12-12-hack-the-planet-extras)
- `~/.config/omarchy/branding/screensaver.txt` and `about.txt` (NYNEX.OS floppy) from the theme repo.
- `~/.config/fastfetch/config.jsonc` (gitignored; copy in `~/.local/share/hack-the-planet/`): user copy of `/etc/fastfetch/config.jsonc` from omarchy-settings 4.6.1, with an orange logo and a NYNEX.OS line. After an Omarchy update that changes the `/etc` file, make the copy again.
- `~/.config/omarchy/themes/hack-the-planet/chromium.theme` = `13,13,13`: Chrome made a purple palette from the background `#0d0a14`.
- Boot screen: nothing to do. Omarchy 4.6's own splash (not Plymouth) takes the theme colours; its logo is fixed in package files.
- Theme repo note: kingof9x/Omarchy-plugins-and-mods. PR #10.

## 2026-12-12 — Afterburn Hack the Planet, eased border turn (2026-12-12-afterburn-hack-the-planet)
- New theme `~/.config/omarchy/themes/afterburn-hack-the-planet` (git-ignored like every `afterburn-*` folder): the Hack the Planet palette as an Afterburn edition. Border stops orange `#ff7a1a`, violet `#b44bff`, light orange `#ffb070` (third stop added); `afterburn_cool = #c4502a`. `edition.conf`: cursor `hack-the-planet`, ROTATE slow, ROTATE_EASE 1.5, DIM 0.10, GLOW_RANGE 18, lock embers `spark`. Wallpapers: the PCB city still and `backgrounds/live-pcb-city.mp4` (12 s loop: light pulses run along the circuit traces, some windows twinkle; made by a numpy script, script in the theme folder: `tools/render-live.py`). No cool/hot heat wallpapers.
- Cursor effect `hack-the-planet` (`~/.config` 3b2ded0): `ghostty/cursor-effects/hack-the-planet.conf` + `ghostty/shaders/hack-the-planet-cursor.glsl` = glitch-cursor.glsl with palette 14 (cyan) replaced by light orange.
- Afterburn repo local commit f6158b7: new edition key `ROTATE_EASE` (off or 0.3–5 s; base off). With it, `afterburn apply` turns Hyprland's own borderangle loop off and appends `extras/hyprland-spin.lua`: an `hl.timer` turns the gradient (30 fps; about +9 % of one CPU core while turning, nothing when still), eases to a stop and fades the glow when saver/quiet comes on, eases up when it ends. The generated file is the same in every mode, so a saver change does not reload Hyprland. Phase kept in `~/.local/state/afterburn/spin`. `afterburn status` shows a `turn:` line. Group borders keep a still gradient (setting them every frame costs a third of a core). Tests added; `afterburn` tests: 312 pass, 1 old failure (JetBrains Mono not installed).
- **After `git pull` of the Afterburn theme:** check that f6158b7 and the two cyber-orange commits are still there (`git -C ~/.config/omarchy/themes/afterburn log --oneline -4`), or this theme loses its cursor effect and the eased turn.
- "Plugged in" means the saver is off: Afterburn's saver follows the power-saver profile (Omarchy picks it on battery). Performance or balanced on battery also turns the border.
- Undo: `undo-task 2026-12-12-afterburn-hack-the-planet` (switches back to hack-the-planet, moves the theme folder to `~/.local/share/task-backups/`, reverts the ~/.config commit). The `tasks` tool cannot track the nested Afterburn repo, so revert its commit by hand: `git -C ~/.config/omarchy/themes/afterburn revert --no-edit f6158b7`.

## 2026-12-12 — NYNEX.OS logo on boot splash and login screen (2026-12-12-nynex-boot-logo)
- Omarchy 4.6's boot splash and greeter both draw `Logo.qml` (via `Splash.qml`). Replaced only where it is loaded, not in the package:
  - Boot splash: mkinitcpio build hook `/etc/initcpio/install/nynex-splash` (added by `/etc/mkinitcpio.conf.d/zz-nynex-splash.conf`) copies `/usr/local/share/nynex-splash/{Logo.qml,logo.png}` into the initramfs after `omarchy-splash`. Rebuilt with `omarchy-boot-rebuild`.
  - Login screen: `usr-share-omarchy-default-splash-ui-Logo.qml.mount` (read-only bind mount). `/etc/pacman.d/hooks/nynex-logo-{unmount,remount}.hook` stop and start it around `omarchy-settings` updates, because pacman cannot replace a mounted file.
- Snapshot 4 before. After an Omarchy update: if `Splash.qml` stops using `Logo { color: ... }`, the logo can vanish; check the boot and login screens.
- Undo: disable the mount, remove the files and the conf, then `omarchy-boot-rebuild`.

## 2026-12-12 — NYNEX.OS logo on the reboot and shutdown screen (2026-12-12-nynex-reboot-icon)
- The reboot/shutdown screen (shell `ShutdownCover.qml`, then Plymouth in shutdown mode) draws `/var/lib/omarchy/login/shutdown.png`, not `Logo.qml`, so `2026-12-12-nynex-boot-logo` did not change it.
- `/usr/local/share/nynex-splash/shutdown.png`: NYNEX.OS floppy, 184x184, orange `#ff7a1a` on black (drawn from `~/.config/omarchy/branding/about.txt`, 4 px per half-block).
- `nynex-shutdown-logo.path` (PathChanged on that file) + `nynex-shutdown-logo.service` (oneshot, also at boot): copies the NYNEX icon back when `omarchy-theme-set-splash-colors` rewrites it at a theme change. Tested: back within 1 s.
- The icon stays orange for every theme (it does not follow the accent colour).
- Undo: `systemctl disable --now nynex-shutdown-logo.path nynex-shutdown-logo.service`, delete the 3 files, then change theme once.

## 2026-12-12 — Local Folio build: MTP devices in the sidebar (2026-12-12-folio-mtp-local-build)
- Folio 0.8.7 hides all MTP devices (`src/places.cpp` skips `fuse.gvfsd-fuse`), so the OP-1 field did not show. Normal USB drives already show through UDisks2.
- Source: `~/Work/folio-mtp`, branch `local-mtp` = upstream `main` (241f149) + PR #419 (https://github.com/omacom/folio/pull/419, head 130454d). Built with `bin/build`.
- Installed: `~/.local/opt/folio-mtp/folio`, link `~/.cargo/bin/folio` (before `/usr/bin` in PATH). D-Bus overrides in `~/.local/share/dbus-1/services/` (portal chooser + FileManager1) point to the local binary.
- Tests: 111/111 UI tests pass with `GIO_USE_VOLUME_MONITOR=unix`. With a real MTP device connected, `keyboardNavigationHidesMouseHoverAndMouseHidesKeyboardHighlights` (from #413) fails: the device row moves the sidebar rows. Plain `main` passes.
- Known upstream limit: issue #403, copying *to* a GVfs MTP folder fails.
- **When Folio from pacman has PR #419:** run `undo-task 2026-12-12-folio-mtp-local-build`, or delete the 4 files. Until then the local build does not get Folio updates; rebuild with `git pull` + merge + `bin/build`, then copy `build/folio` to `~/.local/opt/folio-mtp/`.

## 2026-12-13 — gpd-pinch-zoom reads the Touch Tools rotation file (2026-12-13-pinch-zoom-touch-tools-path)
- Bug: since the Tomb Stone → Touch Tools rename (2026-12-11), `TRANSFORM_FILE` in `pinch-zoom.py` pointed at `~/.local/state/kingof9x.tomb-stone/touch-transform`, which no longer existed. The service always used rotation 3, so in portrait, swipes and taps in Claude Code windows went to the wrong place. Landscape was not affected.
- Fix: the path is now `~/.local/state/kingof9x.touch-tools/touch-transform` in `~/Work/gpd-pinch-zoom/pinch-zoom.py` and `/etc/gpd-pocket4/pinch-zoom.py` (/etc commit cd98cf4); service restarted.
- Check: Touch Tools → Portrait, then swipe and tap in a Claude Code window: scroll and taps follow the finger.
- The Pixelbook's `tools/touch-gestures/touch-gestures.py` in the repo still has the old path (it is for the Pixelbook, not changed here).

## 2026-12-19 — Live from the Push 3 SSD in an offline container (2026-12-19-push3-live-test)
- Test only: Ableton Live 11.3.4 from the Push 3 SSD (the original SSD, a `dd` copy is in the Push) runs on this computer with its normal GUI, through Xwayland.
- Folder `~/Work/ableton linux/push3-test/`: `Containerfile` (ubuntu:20.04 + old libs + `libnsl.so.2` copied from the SSD), `run.sh`, `Options-desktop.txt` (Push options removed), logs, and `home/` (all files that Live writes; delete it to reset).
- Podman image `localhost/push3-live-test` and network `push3-offline` (`--internal`, no internet). The SSD's `/opt/push3` and Core Library are mounted read-only; the SSD partitions were also remounted read-only with `udisksctl` (replug to make them writable).
- Live needs `/run/udev` and `/etc/machine-id` (read-only) to make its hardware ID (root disk serial through udev); without them it stops with "could not deduce a hardware ID".
- Start: `AUDIO=1 ./run.sh` (no timeout). Audio is plain ALSA; choose the analog output in Live, not HDMI. If PipeWire holds the card, the container needs the PipeWire ALSA plugin.
- Undo: `undo-task 2026-12-19-push3-live-test` (removes the folder, the image and the network).

## 2026-12-19 — fetch shows NYNEX.OS and a 3D floppy logo (2026-12-19-fetch-nynex)
- `fetch` (AUR `fetch-git`, areofyl/fetch) now uses the same name as fastfetch: the OS line reads `NYNEX.OS (Omarchy <version>)`.
- Files in `~/.config/fetch/` (ignored by the `~/.config` repo; copy in `~/.local/share/task-files/2026-12-19-fetch-nynex/`): `config` (fields, `custom_OS=...`, sextant shading, Y-axis spin), `logo.txt` (the NYNEX.OS floppy, made for 3D: ANSI colors per part, equal character weights so the label text does not smear), `make-logo.py` (makes `logo.txt` again).
- fetch cannot run commands, so the version is static text. The post-update hook `~/.config/omarchy/hooks/post-update.d/30-fetch-nynex-version` writes the new `omarchy-version` into the config.
- The logo uses 16 ANSI colors (fetch reads only 30–37/90–97), so it follows the terminal theme: body yellow, shutter white, label bright white, text magenta.
- Undo: `undo-task 2026-12-19-fetch-nynex`.

## 2026-12-19 — fetch floppy: more detail, readable label, fits beside the text (2026-12-19-fetch-nynex-detail)
- `~/.config/fetch/logo.txt` is now a 64×32 floppy, made by `~/.config/fetch/make-logo.py`: insertion arrow, shutter track, head window, write-protect and HD holes, and "NYNEX" / ".OS" in 7-row letters with 2-column strokes, dark (ANSI 30) on the white label.
- fetch puts the highest logo point at the first text row. One marker point 3 rows above and below the floppy (ANSI 30 = the background in the current theme) moves the floppy down, so the flip does not go above that row. If a theme's color 0 is not the background, the markers show as two small dots.
- `config`: `spin=x` and `size=0.75`. A spin around Y grew about 4 rows from perspective; the X flip grows almost nothing. Measured: the logo uses rows 1–20 and the palette ends at row 21. After adding or removing fields, change `size`.
- fetch sizes logos by source characters (no scaling to fit), so a larger source logo gives a larger, more distorted render, not more detail.
- Copies: `~/.local/share/task-files/2026-12-19-fetch-nynex-detail/` (new), `.../2026-12-19-fetch-nynex/` (old). Undo: `undo-task 2026-12-19-fetch-nynex-detail`.

## 2026-12-19 — fetch: short CPU and Display lines (2026-12-19-fetch-short-lines)
- fetch gives the logo only the columns the text does not use (max 60). In the 91×44 fetch window, the CPU and Display lines (57 and 56 characters) left 30 columns, and the floppy label was unreadable.
- `~/.config/fetch/config`: `cpu` → `custom_CPU=Ryzen AI 9 HX 370 (24)`, `display` → `custom_Display=1600x2560, 144 Hz` (static text). The logo now gets about 44 columns; measured at 91×44: logo rows 1–20, palette ends at row 21.
- Undo: `undo-task 2026-12-19-fetch-short-lines`.

## 2026-12-19 — fetch: back to the Y-axis spin (2026-12-19-fetch-y-spin)
- kingof9x prefers the Y spin; the X flip (from 2026-12-19-fetch-nynex-detail) is gone: `spin=y`, `size=0.6` in `~/.config/fetch/config`.
- The Y spin grows about 4 rows from perspective, so `make-logo.py` now puts its invisible markers 12 rows above and below the floppy (default pad 12). Measured at 91×44: logo rows 1–20, palette ends at row 21. Size 0.65 reaches row 22.
- Undo: `undo-task 2026-12-19-fetch-y-spin` (back to the X flip at 0.75).

## 2026-12-19 — fetch: readable NYNEX label (2026-12-19-fetch-nynex-label)
- The floppy label now says NYNEX only (kingof9x's choice); the floppy size is unchanged (size 0.6, Y spin).
- fetch gives each terminal cell one color, so the letters are drawn one pixel per screen cell: 5 rows high, N 4 cells wide, Y/E/X 3 cells. The label is a little wider (source columns 3–60) and the write-protect holes are narrower.
- The cell mapping was measured with a calibration logo at size 0.6 in the 91×44 window: label cell i ↔ source column 7 + 2.63·i, row j ↔ source row 13 + 2.6·j (`CX, SX, CY, SY` in `make-logo.py`). Another window size or `size` can move the letters off the cells.
- Labels cut as holes did not work: fetch fills gaps of 2 source columns.
- Undo: `undo-task 2026-12-19-fetch-nynex-label`.

## 2026-12-19 — fetch -L <name>: saved fetch logos (2026-12-19-fetch-saved-logos)
- The NYNEX floppy (logo.txt, config, make-logo.py) is saved in `~/.config/fetch/saved/nynex/`.
- `~/.config/fetch/fetch-saved.bash` defines a bash function `fetch`: `fetch -L nynex` copies the set into `~/.config/fetch/` and runs fetch; `fetch -L` lists the sets; `fetch --save NAME` saves the active logo and config. fetch itself has no `-L`; other options pass through to `/usr/bin/fetch`.
- `~/.bashrc` sources it (one line at the end). Only interactive bash has the function.
- The post-update hook `30-fetch-nynex-version` now also updates the version in `saved/*/config` (~/.config commit).
- Undo: `undo-task 2026-12-19-fetch-saved-logos`.

## 2026-12-19 — fetch: ASCII NYNEX set (2026-12-19-fetch-nynex-ascii)
- New set `~/.config/fetch/saved/nynex-ascii/`: same logo and size as `nynex`, with `shading_mode=ascii` and `light=front` (the label is solid `@`; the NYNEX letters, in terminal color 0, show as cut-outs). Measured at 91×44: rows 1–20.
- It is the active set now. Switch with `fetch -L nynex` (blocks) or `fetch -L nynex-ascii`.
- Undo: `undo-task 2026-12-19-fetch-nynex-ascii` (removes the set and puts the block version back as active).

## 2026-12-19 — Screensaver shows the NYNEX floppy (2026-12-19-screensaver-nynex)
- `~/.config/omarchy/branding/screensaver.txt` is now a copy of `branding/about.txt` (the NYNEX.OS floppy that fastfetch shows). It replaced the Hack the Planet logo (5e57e77). ~/.config commit.
- Preview: `omarchy-launch-screensaver force`. Undo: `undo-task 2026-12-19-screensaver-nynex`, or `omarchy branding screensaver reset` for the Omarchy logo.

## 2026-12-19 — Screensaver keeps the theme's purple (2026-12-19-screensaver-theme-purple)
- Local screensaver build (`~/Work/omarchy-screensaver`, branch `theme-colors`, commit bf3f5a5), reinstalled to `~/.cargo/bin` with `cargo install --path . --locked`.
- `src/theme.rs`: a colourful effect colour far from the accent's hue now goes to the palette's vivid colours of its own hue, when there are any. In Hack the Planet, ttfx's purple and blue defaults now become the theme purple `#b44bff` (from the border gradient) instead of orange/red. Orange-only themes are unchanged.
- `thunderstorm` joins `blackhole` in `IGNORES_THEME`: its rain is a fixed `aaaaff` (blue streaks).
- Undo: `undo-task 2026-12-19-screensaver-theme-purple` (puts the old binary back; the repo commit stays).

## 2026-12-19 — Screensaver: mostly orange, hints of purple, less white (2026-12-19-screensaver-orange-mix)
- Local screensaver build, commit on `theme-colors` (see `git log` in `~/Work/omarchy-screensaver`), reinstalled to `~/.cargo/bin`.
- Only light, clear purples (within 25°, OKLab L ≥ 0.5) keep the theme purple; ttfx's dark `8A008A` and blues go to the accent. Pure white (L ≥ 0.95, grey) goes to the accent's lightest tint (`ffb070` in Hack the Planet, `ffc48a` in Afterburn Cyber Orange).
- Mix over all effect defaults in Hack the Planet: ~80% orange family, 5% purple, 6% lavender, 4% white (before: 52/19/6/19).
- Undo: `undo-task 2026-12-19-screensaver-orange-mix` (old binary back).

## 2026-12-19 — Screensaver: about 12% purple, little white on screen (2026-12-19-screensaver-purple-12)
- Local screensaver build, commit on `theme-colors` in `~/Work/omarchy-screensaver`, reinstalled to `~/.cargo/bin`.
- Default-grey and hard-coded white characters get the accent's light tint (`vt::raster_with`). Colourful effect colours never become the theme's whites. Purples within 35° (also ttfx's dark `8A008A`, so beams has purple) go to the theme purple, never to an accent-family pink-red.
- Measured on screen over all effects in Hack the Planet: 75% orange family, 13% purple, 1% white (before: 76/9/8).
- Undo: `undo-task 2026-12-19-screensaver-purple-12` (previous binary back).

## 2026-12-19 — Screensaver: about 18% purple, 1% white on screen (2026-12-19-screensaver-purple-18)
- Local screensaver build, commit on `theme-colors` in `~/Work/omarchy-screensaver`, reinstalled to `~/.cargo/bin`.
- Darker purples and purples within 50° keep the theme purple; blues and darker cyans go to the purple too (`SECOND_HUE_MARGIN`). The light cyan `00D1FF` stays light orange (with it, purple is ~32%).
- Measured on screen over all effects in Hack the Planet: 70% orange family, 17% purple, 1% white (before: 75/13/1).
- Undo: `undo-task 2026-12-19-screensaver-purple-18` (previous binary back).

## 2026-12-19 — Screensaver: 5 s hold on the finished logo, effects at 75% speed (2026-12-19-screensaver-hold-speed)
- Local screensaver build, commit on `theme-colors` in `~/Work/omarchy-screensaver`, reinstalled to `~/.cargo/bin`.
- `ENGINE_RATE` 90 steps ttfx (was 120, the same as the redraw rate); `HOLD_TICKS` keeps the last picture 5 s before the next effect. Stock 1.3.1 has no hold.
- Undo: `undo-task 2026-12-19-screensaver-hold-speed` (previous binary back).

## 2026-12-19 — Change History: ignore Python cache; per-file actions (2026-12-19-change-history-notice-actions)
- `~/.config/.gitignore` skips `__pycache__/` and `*.pyc`. A cache file (`kingof9x.git-history/__pycache__/publish-repo.cpython-314.pyc`, made 2026-12-12 16:58, probably by the GPD audit session in `~/Work/omarchy-plugins-and-mods`) stuck in the notice as "left by Claude". The folder was deleted.
- `kingof9x.git-history`: each uncommitted file has Save this file (its own commit), Dismiss / Show again, Ask Claude (Claude Code in a terminal with a prompt about the file) and Search the web (file and folder name only).
- `change-ledger.py dismiss|undismiss <repo> <path>`: dismissed files are in `~/.local/state/kingof9x.git-history/dismissed.json` and come back when they change.
- Undo: `undo-task 2026-12-19-change-history-notice-actions`.

## 2026-12-19 — Screensaver: effects at 105 steps/s, 3 s hold (2026-12-19-screensaver-hold-3s)
- Local screensaver build, commit on `theme-colors` in `~/Work/omarchy-screensaver`, reinstalled to `~/.cargo/bin`.
- `ENGINE_RATE` 105 (was 90; stock 120), `HOLD_SECONDS` 3 (was 5).
- Undo: `undo-task 2026-12-19-screensaver-hold-3s` (previous binary back).

## 2026-12-19 — animfetch: NYNEX.OS line and floppy logo (2026-12-19-animfetch-nynex)
- New `~/.config/animfetch/config.toml` (git-ignored in `~/.config`, like `fetch` and `fastfetch`): `[overrides.os]` runs `omarchy-version`, so the row reads `NYNEX.OS (Omarchy <version>)` with no update hook. `animation = "nynex"`, `style = "raw"`, width 46, height 23.
- `~/.config/animfetch/anim/nynex/00.txt`: the floppy from `~/.config/omarchy/branding/about.txt`, one still frame in the fastfetch orange (`38;2;255;122;26`).
- After an update: check `animfetch --once`. If `omarchy/branding/about.txt` changes, make the frame again.
- Undo: `undo-task 2026-12-19-animfetch-nynex` (deletes `~/.config/animfetch`).

## 2026-12-19 — Screensaver: effects at 112 steps/s (2026-12-19-screensaver-speed-112)
- Local screensaver build, commit on `theme-colors`, reinstalled to `~/.cargo/bin`. `ENGINE_RATE` 112 (was 105; stock 120). Hold stays 3 s.
- Undo: `undo-task 2026-12-19-screensaver-speed-112` (previous binary back).

## 2026-12-19 — animfetch: the screensaver animation (2026-12-19-animfetch-screensaver-anim)
- `~/.config/animfetch/anim/nynex-screensaver`: 9201 frames (45 MB), all 35 screensaver effects in the theme colours, each with a 3 s hold, about 5.5 minutes. `config.toml` plays it at 28 fps (112 steps/s, every 4th step). The still floppy (`anim/nynex`) stays as an option.
- Made by `examples/animfetch_frames.rs` in `~/Work/omarchy-screensaver` (commit on `theme-colors`). The colours are saved in the frames: run it again after a theme change or a new screensaver build (command in `config.toml`).
- Cost: about 220 MB memory and 11 % of one core for each animfetch, 0.45 s start.
- Undo: `undo-task 2026-12-19-animfetch-screensaver-anim` (deletes the frames, puts the still-logo config back).

## 2026-12-19 — Ghostty: comment says who changes the cursor-effect line (2026-12-19-ghostty-cursor-comment)
- `~/.config/ghostty/config`: the comment names the power switch and the theme hook (`theme-set.d/50-afterburn-extras`) as what changes the line; the Claude note is about the comment only.
- Undo: `undo-task 2026-12-19-ghostty-cursor-comment`.

## 2026-12-19 — animfetch: unpin around full-screen programs (2026-12-19-animfetch-fullscreen-wrapper)
- `~/.config/animfetch/fullscreen.bash` (sourced from the end of `~/.bashrc`): when the terminal has an in-place `animfetch --pin` (pid file `$XDG_RUNTIME_DIR/animfetch-dev-pts-N.pid`), `top htop btop bpytop nvtop btm glances lazygit nvim vim tmux` run with the pin removed and pin again after. Change the list with `ANIMFETCH_FULLSCREEN`. Skipped in kitty split mode.
- Scrollback under an in-place pin is still lost (a terminal limit); kitty split mode keeps it.
- Undo: `undo-task 2026-12-19-animfetch-fullscreen-wrapper` (puts `~/.bashrc` back, deletes the file).

## 2026-12-19 — kitty: animfetch split mode (2026-12-19-kitty-animfetch-split)
- In kitty, `animfetch --pin` draws the animation in its own split above the shell: the scrollback stays and full-screen programs fit below. It needs nothing new: Omarchy's `/etc/xdg/kitty/kitty.conf` already sets `allow_remote_control socket-only`, `listen_on` and `confirm_os_window_close 0`, and `splits` is an enabled layout.
- `~/.config/kitty/kitty.conf`: `window_border_width 0` so the two splits look like one window (all kitty splits).
- If an Omarchy update removes remote control from kitty's defaults, the split mode stops and animfetch pins in place.
- Undo: `undo-task 2026-12-19-kitty-animfetch-split`.

## 2026-12-19 — amdtop follows the Omarchy theme (2026-12-19-amdtop-theme)
- Hook `~/.config/omarchy/hooks/theme-set.d/70-amdtop-theme` writes `~/.config/amdtop/themes/omarchy.toml` from the current theme's `btop.theme` on every theme change. `~/.config/amdtop/state.json` selects the theme `omarchy` (was `twilight`).
- A running amdtop keeps the old colours until it starts again. If an amdtop update changes its theme schema (now `schema = 1`), amdtop rejects the file: check the hook.
- Undo: `undo-task 2026-12-19-amdtop-theme`.

## 2026-12-19 — kitty: Ghostty settings ported (2026-12-19-kitty-port-ghostty)
- `~/.config/kitty/kitty.conf`: Ctrl+Enter as CSI-u, Super+Ctrl+Shift+Alt+arrows resize splits (5 cells), `wheel_scroll_multiplier 1` and `touch_scroll_multiplier 50` (Ghostty `precision:50,discrete:1`), kitty's own title bar (`hide_window_decorations no`, theme background), `include ~/.local/state/kitty-cursor-trail.conf`.
- Already the same in Omarchy's kitty defaults: font, padding, block cursor, copy/paste keys, Shift+Enter, Alt+Shift+Enter. `afterburn-fail.bash` and gpd-pinch-zoom work in kitty as they are.
- Not portable: Ghostty cursor shaders (kitty has none; its built-in `cursor_trail` stands in), the GTK CSS title bar, `async-backend`, `resize-overlay`.
- `~/.config/kitty/cursor-trail-power` (from `hypr/autostart.lua`): trail on with mains power, off on battery; checks `/sys/class/power_supply` every 5 s, writes the state file, sends SIGUSR1 to kitty.
- Undo: `undo-task 2026-12-19-kitty-port-ghostty`.

## 2026-12-19 — animfetch: frames follow the theme (2026-12-19-animfetch-theme-sync)
- `~/.config/omarchy/hooks/theme-set.d/80-animfetch-frames`: after a theme change, builds and runs `animfetch_frames` (`~/Work/omarchy-screensaver`) in the background, then swaps the new `anim/nynex-screensaver` in. Log: `~/.local/state/animfetch-frames.log`. New pins get the new colours; running pins keep the old ones.
- Undo: `undo-task 2026-12-19-animfetch-theme-sync`.

## 2026-12-19 — animfetch wrapper: really remove the pin (2026-12-19-animfetch-wrapper-fix)
- `~/.config/animfetch/fullscreen.bash` ran `animfetch --unpin >/dev/null`: with stdout not a terminal, animfetch prints a fetch and keeps the pin, so the wrapper did nothing. Now only stderr is hidden. Tested in a real Ghostty window: pinned before, no pin during the program, pinned again after.
- Undo: `undo-task 2026-12-19-animfetch-wrapper-fix` (puts the old file back).

## 2026-12-19 — kitty: window title in a top tab bar (2026-12-19-kitty-title-tab-bar)
- `hide_window_decorations no` (from 2026-12-19-kitty-port-ghostty) showed no title bar: on Hyprland kitty draws none. Replaced with the tab bar as title bar: `tab_bar_edge top`, `tab_bar_min_tabs 1`, `active_tab_font_style bold`, `tab_bar_margin_height 4 4`. Checked with a screenshot.
- Undo: `undo-task 2026-12-19-kitty-title-tab-bar`.

## 2026-12-19 — amdtop theme uses the theme's main colours (2026-12-19-amdtop-theme-colours)
- `70-amdtop-theme` now takes `accent` and the `hyprland_active_border` colours from `colors.toml` (gradients: border 2 → accent → border 3; temperature ends in `red`). `btop.theme` is only the fallback, because its green put colours on screen that the theme's look does not have.
- An open amdtop writes its own theme to `~/.config/amdtop/state.json` when it closes. If amdtop shows `twilight` again, close every amdtop and set `"theme": "omarchy"`.
- Undo: `undo-task 2026-12-19-amdtop-theme-colours`.

## 2026-12-19 — open amdtop follows theme changes (2026-12-19-amdtop-live-theme)
- `~/.bashrc`: function `amdtop()` runs amdtop with the marker `AMDTOP_THEME_RESTART=1` and starts it again when the theme hook stopped it (exit 143 plus the flag `$XDG_RUNTIME_DIR/amdtop-theme-restart`). It also resets the terminal after amdtop is stopped by a signal.
- `70-amdtop-theme` stops (SIGTERM) only amdtop processes with that marker, after it writes the new theme. amdtop has no live reload (tested 0.2.6); if a later version gets one, remove the function and the restart part.
- Undo: `undo-task 2026-12-19-amdtop-live-theme`.

## 2026-12-19 — Change History logs Claude Code switches; Stop hook uses its rules (2026-12-19-change-history-switches-submodules)
- `change-ledger.py` commits a top-level switch that Claude Code writes in `~/.claude/settings.json` as "Claude Code setting: ..." (undo it from the Claude tab). If a busy Claude session wrote it, Claude commits it with its task.
- It also lists a plugin submodule whose edits its `plugin-mods` patch does not hold, as `omarchy/plugins/<id>`. Save writes the patch and commits that file.
- `~/.claude/hooks/uncommitted-changes.sh` now asks `change-ledger.py pending`, so the Stop hook and the widget use the same rules. The old git check is the fallback.
- Undo: `undo-task 2026-12-19-change-history-switches-submodules`.
