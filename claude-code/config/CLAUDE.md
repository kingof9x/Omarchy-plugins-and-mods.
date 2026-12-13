<!-- Your instructions for every coding agent. Omarchy links this file into each agent harness (Claude Code, Codex, Pi, OpenCode, and the rest), so what you write here applies to all of them. -->

# This computer

Surveyed 2026-12-07, updated 2026-12-11 after the Omarchy 4.6.1 update. Re-check versions before relying on them.
<!-- 2026-12-11, Claude Code session, asked by kingof9x: the section still said Omarchy 4.6.0, the Starship theme and foot. -->

## System
- **Omarchy 4.6.1** (Arch-based, `ID=omarchy`), kernel `linux-omarchy` 7.3.6-17. Check with `omarchy version` and `uname -r`.
- **Omarchy commands** live in `/usr/bin` since 4.6.1; `/usr/share/omarchy/bin` holds links to them. Local builds in `~/.cargo/bin` still come first in PATH (block at the end of `~/.config/hypr/hyprland.lua`, and `~/.bashrc`).
- **Desktop:** Hyprland 0.57.2 on Wayland, session run by UWSM, login via greetd.
- **Omarchy shell** (Quickshell) draws the bar, dock, notifications and menus. Bar is at the top.
- **Theme:** Afterburn Cyber Orange (a local copy of Afterburn Cyber; the Afterburn theme and its editions are in `~/.config/omarchy/themes/`; check with `omarchy theme current`). **Font:** OpenDyslexicM Nerd Font Mono (check with `omarchy-font-current`).
- **Shell:** bash, with starship, zoxide, eza, bat, fzf, ripgrep, fd. Runtimes through `mise`; Python through `uv`.
- **Packages:** about 235 installed explicitly with pacman/yay. No Flatpaks.

## Hardware: GPD Pocket 4
- Panel `eDP-1` is natively portrait (1600x2560). The desktop is rotated with Hyprland transform 3 (`omarchy hyprland monitor rotate 270`).
- Early boot (console, Plymouth, LUKS prompt) is rotated by `video=eDP-1:panel_orientation=right_side_up fbcon=rotate:1` in `/etc/cmdline.d/gpd-pocket4-panel.conf`. After any kernel-option change run `omarchy-boot-rebuild`.
- Bootloader is systemd-boot with UKIs (not Limine). Secure Boot is off.
- Hibernation is set up (2026-12-07): `/swap/swapfile` (46.6 GB, RAM-sized) in `/etc/fstab`, `resume=/dev/mapper/root resume_offset=…` in `/etc/cmdline.d/resume.conf`, `rtc_cmos.use_acpi_alarm=1`, resume hook in `/etc/mkinitcpio.conf.d/omarchy_resume.conf`. Lid and idle still only suspend. If the swap file is moved or recreated, the offset changes: rerun `omarchy hibernation setup`. The swap file has `pri=200` so it is used before zram (100); otherwise hibernation can fail with Error -12 when memory is full.
- Fingerprint reader (FocalTech `2808:0752`) runs on the proprietary AUR `libfprint-ft9201` (built locally with a fixed `provides=`, copy in `~/.local/share/pkg-backup/`). USB autosuspend is off for it (`/etc/udev/rules.d/61-focaltech-no-autosuspend.rules`), and the sleep hook `/usr/lib/systemd/system-sleep/gpd-fingerprint` (-> `/etc/gpd-pocket4/fingerprint-sleep-hook`) stops fprintd around every sleep and, after hibernation only, reconnects the reader (hibernation leaves it stuck otherwise).
- Touchscreen (`nvtk0603:00-0603:f001`) is rotated to match: `input.touchdevice = { transform = 3, output = "eDP-1" }` in `~/.config/hypr/input.lua` (the Touch Tools touch dock, formerly Tomb Stone, changes it through `~/.local/state/kingof9x.touch-tools/touch-transform`). System service `gpd-pinch-zoom.service` grabs the touchscreen: it handles touches on Claude Code windows itself (swipe = scroll, tap, pinch = zoom) and passes the rest on as the virtual `gpd-pocket-4-touchscreen`. If touch misbehaves, `pkexec systemctl stop gpd-pinch-zoom` gives the plain touchscreen back.
- Touchpad is a USB mouse emulator (`HAILUCK CO.,LTD USB KEYBOARD Mouse`) whose scroll runs backwards. System service `gpd-touchpad-scroll.service` runs `/etc/gpd-pocket4/touchpad-scroll-fix.py` (python-evdev): it grabs the device, flips its wheel events and re-emits them as the virtual mouse `gpd-pocket-4-touchpad`. So set scroll direction globally (Hyprland `input.natural_scroll` or the Control Panel); never per-device for the touchpad. The original `hailuck-co.-ltd-usb-keyboard-mouse` is grabbed and sends nothing.
- Fan: in-tree `gpd_fan` driver (hwmon `gpdfan`: `fan1_input`, `pwm1`, `pwm1_enable`; 2 = firmware curve, 1 = manual, **0 = full speed**, never use pwmconfig). System service `gpd-fan-boost.service` runs `/etc/gpd-pocket4/fan-boost.py`: firmware curve (~2100–3500 rpm) until 70 °C Tctl, then pwm 192 (~4300 rpm), 255 (~5350 rpm) from 80 °C, back to firmware below 62 °C; restores mode 2 on exit and before sleep (`gpd-fan-boost-resume.service` restarts it after).
- Windows VM USB passthrough: root service `winplugd.service` (winplug, reviewed copy and uninstaller in `~/.local/share/winplug-src`) gives the VM container the whole USB bus while it runs; bar UI is the USB page of `kingof9x.omawin`. Never assign `258a:000c` (built-in keyboard). Check with `winplug doctor`.
- Quirks, fixes and sources: `~/.agents/gpd-pocket-4.md`.
- Every change from stock Omarchy, how to redo it, and what to check after an update: `~/.agents/system-changes.md`.

## Default apps
- Terminal: Ghostty (foot, Alacritty and Kitty configs are there too)
- Coding agent: Claude Code (`omarchy default agent`). Dictation: Superwhisper.
- Browser: Google Chrome (Brave and Edge configs are there too)
- Editor: Plain, through `omarchy-launch-editor`; Neovim with `omarchy-nvim` in the terminal
- Files: Folio. Images, video and music: Omaview.
- Change them with `omarchy default ...` or `xdg-mime`, not by hand.

## Installed apps
- **Omarchy apps:** Omacut, Omacalc, Omawrite, Hype, Monologue, Signed, Folio, Plain, Omaview, Omasnap
- **Productivity:** LibreOffice, Obsidian, Papers (PDF), Pinta, LocalSend
- **Dev:** git, lazygit, neovim, docker + compose, podman, nodejs, ruby, cmake, base-devel, playwright-cli, tree-sitter-cli
- **Agents:** Claude Code, pi-coding-agent, opencode, omarchy-local-ai
- **Dictation:** Superwhisper (user service, with a bar panel plugin)
- **Other:** cliamp, herdr, btop, fastfetch, tmux, yt-dlp, ffmpeg, tesseract (OCR)
- **Web apps** (`~/.local/share/applications/`): ChatGPT, Basecamp, HEY, Discord, WhatsApp, Google Messages/Photos/Maps/Contacts, Spotify, YouTube, Netflix, X, Zoom, Game Vibes
- **Input methods:** fcitx5 with Chinese, Japanese (mozc), Korean and Chewing
- **Security and backups:** ufw (+ ufw-docker), snapper on btrfs, gnome-keyring

## Where the settings live
| What | Where |
|---|---|
| Hyprland (keys, monitors, look, input, autostart) | `~/.config/hypr/*.lua`: `bindings`, `monitors`, `looknfeel`, `input`, `autostart`, `hyprland` |
| Bar, dock, idle, lock | `~/.config/omarchy/shell.json` |
| Launcher menu | `~/.config/omarchy/extensions/omarchy-menu.jsonc` |
| Custom themes, plugins, hooks | `~/.config/omarchy/themes/`, `plugins/` (has `superwhisper-panel`), `hooks/*.d/` |
| Agent and dictation defaults | `~/.config/omarchy/defaults/` |
| Terminals | `~/.config/foot/`, `alacritty/`, `kitty/`, `ghostty/` |
| Which app opens what | `~/.config/mimeapps.list` |
| Desktop environment variables | `~/.config/uwsm/env.d/` |
| Shell aliases and exports | `~/.bashrc`, `~/.config/starship.toml` |
| Other apps | `~/.config/{nvim,git,lazygit,tmux,btop,superwhisper,opencode}/` |
| User services | `~/.config/systemd/user/`, `~/.config/autostart/` |
| Claude Code | `~/.claude/settings.json`, `~/.claude/skills/` |
| This file | `~/.claude/CLAUDE.md` links to `~/.agents/AGENTS.md`, which all coding agents share |
| Boot and hardware config (root-owned git repo at `/etc`, tracks only these) | `/etc/fstab`, `/etc/kernel/cmdline`, `/etc/cmdline.d/*.conf`, `/etc/mkinitcpio.conf`, `/etc/mkinitcpio.conf.d/`, `/etc/gpd-pocket4/`, `/etc/systemd/system/gpd-touchpad-scroll.service`, `gpd-fan-boost*.service`, `/etc/udev/rules.d/61-focaltech-no-autosuspend.rules` |
| Omarchy defaults (**read only, never edit**) | `/usr/share/omarchy/` |

Use the `omarchy` CLI (`omarchy commands`, `omarchy <group> --help`) before editing files by hand. Never edit `/usr/share/omarchy/`: updates overwrite it.

# Rules

1. **One task = one undo.** Every task that changes the system gets a task record, so I can undo (and redo) the whole task or a part of it. <!-- 2026-12-10, Claude Code session, asked by kingof9x: before this, "commit before" snapshots mixed other changes into one commit, so one undo undid more than one task. -->
   - **Start:** `tasks begin YYYY-MM-DD-short-name --title "..." --why "..."`.
   - **Commit only the task's own files** (`git add <paths>`, never `git add -A`), one commit per repo if you can. End every commit message with the line `Task: <tag>`. Repos: `~/.config` (author kingof9x), `/etc` (boot files only, root-owned: run git as root in the same pkexec script as the change), `~/.agents`, `~/.claude`, and Claude's memory folder.
   - **The cursor-fx line in `~/.config/ghostty/config`:** never mention it, never ask about it, never list it in a summary or a note. It flips with power (`cursor-fx toggle`, a tool Claude made), and a comment in the file says so. Leave it uncommitted; if your task must change that file, include it in the commit. Exception: tell me if the line is gone or the cursor effect no longer switches with power (for example after a system update). <!-- 2026-12-10, Claude Code session, asked by kingof9x: Claude kept telling kingof9x about this line, because the rule below listed it as a change to tell about. The exception was added the same day, also asked by kingof9x. -->
   - **Changes that are not yours** (bar settings in `shell.json`, my own edits): leave them uncommitted and tell me. Only if your task must change the same file, first commit them alone as `Outside changes (not Claude): <files>`, with no `Task:` line. If someone else commits your work without the `Task:` line, add it with `tasks link <tag> <repo> <sha> --why "..."`.
   - **Outside git** (packages, services, files outside the repos): run `tasks track <tag> package|service [--user]|file ...` **before** the change. For anything else, use `tasks track <tag> custom --desc ... --undo ... --redo ...`, or `tasks track <tag> note "..."` if it cannot be undone.
   - **Big tasks** (package installs, boot or kernel changes): ask me, then take a snapshot first: `tasks snapshot --task <tag> "short note"`.
   - **End:** `tasks finish <tag>`, then add a short entry with the tag to `~/.agents/system-changes.md`.
   - Never run `undo-task` or `redo-task` yourself: I run them, so I can read the steps or the script first.
   - If the file you are changing isn't tracked, ask me before adding it or running `git init`. Never commit secrets or tokens.
2. **Tell me before any command that needs root** (`sudo`, `pkexec`, `omarchy pkg add`, `omarchy update`, anything that writes outside `$HOME`). Say what it does and why, then wait for my OK. For diagnostics, use `omarchy-debug --no-sudo --print`.
3. **Never print passwords, tokens or keys.** This includes API keys, `.env` files, SSH and GPG keys, keyring contents, and secrets in config files. To check that a secret is set, test whether it exists without showing its value, and filter or mask secrets out of any output you show.

# Claude Code only

<!-- 2026-12-11, Claude Code session, asked by kingof9x: Claude Code reads the file below (STE responses, questions through AskUserQuestion). Other agents ignore this line. -->
@~/.claude/claude-code.md
