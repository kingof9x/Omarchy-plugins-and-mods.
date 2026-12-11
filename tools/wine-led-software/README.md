# Windows LED-processor software under Wine (Bottles)

**Kind:** own setup guide + small helper scripts. Made 2026-11-04 → 2026-11-09 on the Pixelbook Go; works on
any Omarchy machine (Arch + Hyprland, Xwayland).

Two Windows-only apps for LED video walls, each in its own Bottles "bottle":

| App | Vendor | Bottle name (folder) | Runner | Status |
|---|---|---|---|---|
| **Tessera Remote 3.5.2** | Brompton Technology | `brompton` (`brompton`) | `protosoda-11.0-3` | Runs, discovers and controls processors on the show network |
| **NovaLCT 5.9.2** | NovaStar | `NovaLCT 5.9.2` (`NovaLCT-5.9.2`) | `soda-11.0-10` | Runs ("No Hardware"); connecting to a processor not tested yet |

Full step-by-step guides with the reasons behind each step and troubleshooting tables:
**[tessera-remote/INSTALL.md](tessera-remote/INSTALL.md)** and **[novalct/INSTALL.md](novalct/INSTALL.md)**.
This page is the short path through them, written so a person or an AI agent can follow it in order.

## Files

| File | Goes to |
|---|---|
| `tessera-remote/tessera-remote.desktop` | `~/.local/share/applications/` |
| `novalct/novalct.desktop` | `~/.local/share/applications/` |
| `shared/led-software.lua` | `~/.config/hypr/led-software.lua`, loaded with `require("hypr.led-software")` at the end of `~/.config/hypr/hyprland.lua` |
| `shared/omarchy-menu-led.jsonc` | rows to paste into `~/.config/omarchy/extensions/omarchy-menu.jsonc` (menu → **LED Software**) |
| `shared/bottles_dep.py` | run from here; installs a Bottles dependency (.NET) working around a Bottles 67.6 bug |
| `shared/exeicon.py` | run from here; pulls the icon out of a Windows `.exe` |

**Not in this repo:** the installers (vendor software, 330–440 MB). Get them from the vendors:
`Tessera_Remote_v3.5.2_installer.exe` (Brompton) and `NovaLCT V5.9.2.zip` → `NovaLCT V5.9.2.exe` (NovaStar).

## Prerequisites

```bash
sudo pacman -S --needed bottles imagemagick   # Bottles 67.6 was used (native package, not Flatpak)
```

Open the Bottles app once so it downloads its components, and make sure the runners `soda-11.0-10` and
`protosoda-11.0-3` are installed (Bottles → Preferences → Runners). Check with `ls ~/.local/share/bottles/runners`.

```bash
export TESSERA_EXE="/absolute/path/to/Tessera_Remote_v3.5.2_installer.exe"
export NOVALCT_EXE="/absolute/path/to/NovaLCT V5.9.2/NovaLCT V5.9.2.exe"
```

## Rules for whoever runs this (especially an agent)

- **Use absolute paths** with `bottles-cli`. A `~` inside quotes is not expanded and Bottles says
  *"Executable file path does not exist"*.
- **Fix the window metrics in every new bottle before running anything in it** (step 2 below). Skipping it
  makes every Wine window invisible, 1 px tall or unclickable, which looks like a dozen other problems.
- Edit a bottle's `user.reg` / `bottle.yml` **only while the bottle is stopped** (`bottles-cli stop -b <name>`),
  or `wineserver` writes the old values back.
- **Commands that open windows must run with access to the display.** Claude Code's sandboxed shell can't reach
  it (the installer just sits there with no window); run those outside the sandbox or in a normal terminal.
- The ufw rules need `sudo`; let the user run them.

## Short path

Bottle names below: `brompton` for Tessera, `"NovaLCT 5.9.2"` for NovaLCT.

1. **Create the bottles**
   ```bash
   bottles-cli new --bottle-name brompton --environment application --arch win64 --runner protosoda-11.0-3
   bottles-cli new --bottle-name "NovaLCT 5.9.2" --environment application --arch win64 --runner soda-11.0-10
   ```
2. **Fix the corrupt window metrics** in each (Bottles writes `CaptionHeight`/`MenuHeight`/`SmCaptionHeight`
   = `7274602` into `user.reg`):
   ```bash
   for b in brompton "NovaLCT 5.9.2"; do bottles-cli stop -b "$b"; done
   for d in brompton NovaLCT-5.9.2; do
     f=~/.local/share/bottles/bottles/$d/user.reg
     cp "$f" "$f.bak-captionfix"
     sed -i -E '/^"(CaptionHeight|MenuHeight|SmCaptionHeight)"="7274602"$/d' "$f"
     grep -c 7274602 "$f"   # must print 0
   done
   ```
   If `grep` already printed 0 before the edit, a newer Bottles has fixed this; nothing to do.
3. **NovaLCT only: install .NET Framework 4.0 then 4.8** (Wine Mono can't run NovaLCT; Bottles 67.6's own
   installer fails with *"Cannot determine the current Windows version"*). Takes 15–25 min:
   ```bash
   python3 -I shared/bottles_dep.py "NovaLCT 5.9.2" dotnet48   # installs dotnet40 first by itself
   ```
4. **Install the apps silently**
   ```bash
   bottles-cli run -b brompton -e "$TESSERA_EXE" -- /S
   bottles-cli run -b "NovaLCT 5.9.2" -e "$NOVALCT_EXE" -- /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- '/LOG=C:\novalct-install.log'
   ```
   NovaLCT then offers a USB-serial driver and DPInst says it can't run: click **OK**, it isn't needed.
   (The Tessera guide shows the `wine … /S` form that was actually used; the GUI installer also works once
   step 2 is done.)
5. **Register the programs**
   ```bash
   bottles-cli add -b brompton -n "Tessera Remote" \
     -p "$HOME/.local/share/bottles/bottles/brompton/drive_c/Program Files (x86)/Brompton Technology/Tessera Remote/tessera_remote.exe"
   bottles-cli add -b "NovaLCT 5.9.2" -n "NovaLCT" \
     -p "$HOME/.local/share/bottles/bottles/NovaLCT-5.9.2/drive_c/users/$USER/AppData/Roaming/Nova Star/NovaLCT/Bin/NovaLCT.exe"
   ```
6. **Give each bottle its own window class** (Proton runners call every app `steam_proton`; `SteamAppId=x`
   makes it `steam_app_x`, which the dock, desktop files and Hyprland rules use):
   ```bash
   bottles-cli edit -b brompton --env-var SteamAppId=tessera
   bottles-cli edit -b "NovaLCT 5.9.2" --env-var SteamAppId=novalct
   ```
   Check `Environment_Variables:` in each `bottle.yml`; add it by hand there if the command didn't.
7. **NovaLCT only: hide Wine's stand-in tray boxes**
   ```bash
   for k in 'HKEY_CURRENT_USER\Software\Wine\Explorer' 'HKEY_CURRENT_USER\Software\Wine\Explorer\Desktops\Default'; do
     bottles-cli reg add -b "NovaLCT 5.9.2" -k "$k" -v ShowSystray -d 0 -t REG_DWORD
   done
   ```
8. **Hyprland rules** (float both apps so Omarchy's floating-workspace mode doesn't resize them half black;
   park NovaLCT's helper windows on a hidden workspace without letting them take focus):
   ```bash
   install -Dm644 shared/led-software.lua ~/.config/hypr/led-software.lua
   grep -q 'hypr.led-software' ~/.config/hypr/hyprland.lua || \
     printf '\n-- LED processor software (NovaLCT / Tessera under Wine) window rules.\nrequire("hypr.led-software")\n' >> ~/.config/hypr/hyprland.lua
   hyprctl reload && hyprctl configerrors   # must print nothing
   ```
9. **Icons, launchers, menu, dock**
   ```bash
   B=~/.local/share/bottles/bottles
   python3 -I shared/exeicon.py "$B/brompton/drive_c/Program Files (x86)/Brompton Technology/Tessera Remote/tessera_remote.exe" /tmp/tessera.ico
   python3 -I shared/exeicon.py "$B/NovaLCT-5.9.2/drive_c/users/$USER/AppData/Roaming/Nova Star/NovaLCT/Bin/NovaLCT.exe" /tmp/novalct.ico
   magick identify /tmp/tessera.ico /tmp/novalct.ico   # pick the largest frame index of each
   mkdir -p ~/.local/share/icons/hicolor/{256x256,48x48}/apps
   magick "/tmp/tessera.ico[4]" ~/.local/share/icons/hicolor/256x256/apps/tessera-remote.png
   magick "/tmp/novalct.ico[5]"  ~/.local/share/icons/hicolor/48x48/apps/novalct.png
   gtk-update-icon-cache -f -t ~/.local/share/icons/hicolor
   install -Dm644 tessera-remote/tessera-remote.desktop novalct/novalct.desktop -t ~/.local/share/applications/
   update-desktop-database ~/.local/share/applications
   ```
   Then paste `shared/omarchy-menu-led.jsonc` into `~/.config/omarchy/extensions/omarchy-menu.jsonc`
   (`omarchy menu refresh`), and add `"tessera-remote"` and `"novalct"` to `dock.pinned` in
   `~/.config/omarchy/shell.json`.
10. **Firewall for Tessera discovery** (ufw drops the processors' SLP replies from UDP port 427). Find the
    show-network interface with `ip -br addr`, then (user runs, needs sudo):
    ```bash
    sudo ufw allow in on <iface> proto udp from <show-subnet> port 427 comment 'Brompton Tessera SLP discovery'
    ```
    NovaLCT will likely need a similar rule; see "Next: connecting to a processor" in its guide.

## Check it worked

```bash
bottles-cli run -b brompton -p "Tessera Remote"
bottles-cli run -b "NovaLCT 5.9.2" -p "NovaLCT"     # first start takes 20–40 s
hyprctl clients -j | jq -r '.[].class' | grep steam_app_   # steam_app_tessera / steam_app_novalct
```

NovaLCT's title should read **"NovaLCT V5.9.2 (No Hardware)"** with nothing connected. If a window is missing,
blank or unclickable, recheck step 2 first. Troubleshooting tables are at the end of each guide.
