# Brompton Tessera Remote 3.5.2 on Linux (Wine / Bottles)

> **In this repo:** written on the machine where it was first installed (Pixelbook Go, 2026-11-09), with
> home paths replaced by `$HOME` / `$USER`. Start with [../README.md](../README.md): it lists the prerequisites,
> the order to do things in and the files in this folder. The scripts from the appendices are in
> [`../shared/`](../shared/).

How Brompton's **Tessera Remote 3.5.2** (Windows LED processor control software) was installed and made fully usable on an Omarchy (Arch + Hyprland) laptop, including discovery of processors on a wired show network.

Date: 2026-11-09

---

## End result

- Tessera Remote runs from the **dock** and from **Omarchy menu → LED Software → Tessera Remote**.
- It **discovers and controls** the four Brompton processors on the wired show network (192.168.0.61–.64, port 37564).
- The Windows installer was only used once; day to day you launch the installed program.

## The system

| Item | Value |
|---|---|
| OS | Omarchy (Arch Linux) with Hyprland (Lua config), Xwayland |
| Display | 3840×2160 laptop panel, Hyprland scale 2, `xwayland:force_zero_scaling = true` |
| Wine manager | Bottles 67.6 (native pacman package, not Flatpak) |
| Bottle | `brompton` — win64, Windows 10, Application environment |
| Runner | `protosoda-11.0-3` (originally `soda-11.0-10`; both work after the fixes below) |
| Installer | `Tessera_Remote_v3.5.2_installer.exe` (NSIS installer, ~408 MB, from Brompton). Below it is `$TESSERA_EXE` |
| Installed to | `C:\Program Files (x86)\Brompton Technology\Tessera Remote\tessera_remote.exe` |
| Bottle folder | `~/.local/share/bottles/bottles/brompton/` |
| Show-network NIC | USB ethernet `enp0s20f0u2u1u1`, 192.168.0.171/24 (Wi-Fi `wlp1s0` also up on 10.35.0.0/16) |

Brompton also ships the macOS `.dmg` of the same installer and `Tessera_3.5_Public_3.5.3_IssueM.tfpz` (firmware/processor package) — not needed for the Linux setup.

---

## Short version (to redo it from scratch)

1. **Create a bottle** (win64, Application) and **fix its corrupt window metrics** (step 1 below). This is the single most important fix.
2. **Install silently**: run the installer with `/S`.
3. **Register** `tessera_remote.exe` as a program in the bottle.
4. **Give the bottle a unique window class**: env var `SteamAppId=tessera`.
5. **Desktop entry + icon + dock pin + menu entry.**
6. **Firewall**: allow SLP discovery replies (UDP source port 427) from the show network.

Details for each step follow.

---

## Step 1 — Fix the corrupt window metrics (root cause of the "invisible window" problem)

### Symptom
- The installer window never appeared. Later, Tessera's window appeared but **nothing was clickable**. A virtual desktop showed only **blank blue windows**. Even Wine's Notepad didn't show.
- Wine thought windows were at y ≈ **7,241,839** pixels and/or 1 pixel tall (`xprop` → `WM_NORMAL_HINTS` showed `program specified location: …, 7241839`).

### Cause
Every bottle Bottles creates on this machine gets garbage values in the bottle's `user.reg`, under `[Control Panel\\Desktop\\WindowMetrics]`:

```
"CaptionHeight"="7274602"
"MenuHeight"="7274602"
"SmCaptionHeight"="7274602"
```

Normal values are around 18–20. Wine adds the caption height to every window, so all window geometry becomes nonsense.

### Fix
Stop the bottle, back up, and delete those three lines so Wine uses its defaults:

```bash
B=~/.local/share/bottles/bottles/brompton
bottles-cli stop -b brompton
cp "$B/user.reg" "$B/user.reg.bak-captionfix"
sed -i -E '/^"(CaptionHeight|MenuHeight|SmCaptionHeight)"="7274602"$/d' "$B/user.reg"
grep -c 7274602 "$B/user.reg"   # should print 0
```

Make sure no `wineserver` for that bottle is running when you edit `user.reg`, or it may write the old values back on exit.

> **Red herrings investigated along the way** (not the cause): Claude Code's sandbox blocking the display (real but separate — see "Notes"), Xwayland's RandR "primary output" (Wine logged *"Primary is set to a disconnected XRandR output"*; setting `xrandr --output eDP-1 --primary` silenced it but didn't fix anything; it doesn't persist across Xwayland restarts), the Wine Wayland driver (crashed `explorer.exe` on a `zwlr_data_control_device_v1` clipboard error), Wine virtual desktop, `Managed=N`, DPI. The metrics fix alone is what made windows work.

---

## Step 2 — Install Tessera Remote silently

The installer's own GUI was broken by step 1's bug before it was found, so it was installed with NSIS's silent switch (default location, default options — this accepts the licence):

```bash
export WINEPREFIX=~/.local/share/bottles/bottles/brompton
~/.local/share/bottles/runners/soda-11.0-10/bin/wine \
  "$TESSERA_EXE" /S
~/.local/share/bottles/runners/soda-11.0-10/bin/wineserver -w
```

Result: ~398 MB in `C:\Program Files (x86)\Brompton Technology\Tessera Remote\` (Qt5 app, `tessera_remote.exe`, crash monitor/reporter, M2/SX40 firmware files, `slp.conf`).

With the metrics fix in place, running the installer normally (with its GUI) should also work now:

```bash
bottles-cli run -b brompton -e "$TESSERA_EXE"
```

> Use **absolute paths** with `bottles-cli`. `~` inside quotes is not expanded and Bottles reports *"Executable file path does not exist"*.

---

## Step 3 — Register the program in the bottle

```bash
bottles-cli add -b brompton -n "Tessera Remote" \
  -p "$HOME/.local/share/bottles/bottles/brompton/drive_c/Program Files (x86)/Brompton Technology/Tessera Remote/tessera_remote.exe"

# launch it
bottles-cli run -b brompton -p "Tessera Remote"
```

---

## Step 4 — Runner and window class

- The bottle was switched to `protosoda-11.0-3` during troubleshooting (`bottles-cli edit -b brompton --runner protosoda-11.0-3`). It works; it was left that way.
- Proton-based runners give **every** Windows app the same X11 class `steam_proton`, so the dock can't tell apps apart. Setting the env var **`SteamAppId`** changes the class to `steam_app_<value>`. (`SteamGameId` does *not* work.)

In `~/.local/share/bottles/bottles/brompton/bottle.yml`:

```yaml
Environment_Variables:
    SteamAppId: tessera
```

(or `bottles-cli edit -b brompton --env-var SteamAppId=tessera`). Tessera's windows then have class **`steam_app_tessera`**.

---

## Step 5 — Shortcut: icon, desktop entry, dock, Omarchy menu

### Icon
No icon tools were installed, so a small Python script (`exeicon.py`, in the appendix) pulled the icon group out of the `.exe`, then ImageMagick converted the 256 px frame:

```bash
python3 -I ../shared/exeicon.py ".../Tessera Remote/tessera_remote.exe" tessera.ico
mkdir -p ~/.local/share/icons/hicolor/256x256/apps
magick "tessera.ico[4]" ~/.local/share/icons/hicolor/256x256/apps/tessera-remote.png
gtk-update-icon-cache -f -t ~/.local/share/icons/hicolor
```

### Desktop entry — `~/.local/share/applications/tessera-remote.desktop`

```ini
[Desktop Entry]
Type=Application
Name=Tessera Remote
GenericName=LED Processor Control
Comment=Brompton Tessera Remote 3.5.2 (Windows, via Bottles)
Exec=bottles-cli run -b brompton -p "Tessera Remote"
Icon=tessera-remote
Categories=AudioVideo;Video;
Keywords=brompton;tessera;led;processor;
StartupWMClass=steam_app_tessera
Terminal=false
```

Then `update-desktop-database ~/.local/share/applications`.

### Dock — `~/.config/omarchy/shell.json`
Add the desktop-file id to `dock.pinned`:

```json
"dock": {
  "pinned": [ "...", "tessera-remote", "novalct" ],
  "position": "bottom"
}
```

### Omarchy menu — `~/.config/omarchy/extensions/omarchy-menu.jsonc`
A new top-level submenu **LED Software** (ids are dotted; `led.*` lands under `led`):

```jsonc
"led": {"icon":"󰕮","label":"LED Software","description":"LED processor and wall tools"},
"led.tessera": {"icon":"󰍹","label":"Tessera Remote","description":"Brompton Tessera Remote 3.5.2 (Windows, via Bottles)","action":"uwsm-app -- tessera-remote.desktop"},
```

The menu hot-reloads; `omarchy menu refresh` forces it. Backups were made as `*.bak.<timestamp>` next to each file.

### Hyprland rule — `~/.config/hypr/led-software.lua`
Loaded from the end of `~/.config/hypr/hyprland.lua` with `require("hypr.led-software")`. For Tessera the only rule needed is:

```lua
o.window({ class = "^steam_app_(novalct|tessera)$" }, { float = true })
```

This exempts the window from Omarchy's **floating-workspace mode**, which otherwise resizes new windows to 1100×760 (Wine doesn't follow the resize and part of the window goes black). `float = true` alone doesn't move or resize the window. Validate with `hyprctl reload` then `hyprctl configerrors`.

---

## Step 6 — Network: make processor discovery work

### What Tessera needs
- **Discovery** uses **SLP** (Service Location Protocol; see `slp.conf` in the install folder): a multicast query to UDP **427**, and each processor **replies unicast from UDP source port 427** to a random high port.
- **Control** is a TCP connection to the processor (port **37564** here) — outgoing, so the firewall allows it.

Wine does not virtualise networking — Tessera uses the host's interfaces directly.

### Symptom and proof
Tessera saw no processors, but from Linux all four answered:

```bash
for h in 61 62 63 64; do timeout 2 bash -c "</dev/tcp/192.168.0.$h/37564" && echo "$h open"; done
```

The kernel log showed **ufw dropping the SLP replies**:

```bash
journalctl -k --since -2h | grep 'UFW BLOCK' | grep 'SRC=192.168.0.6'
# IN=enp0s20f0u2u1u1 SRC=192.168.0.61 DST=192.168.0.171 PROTO=UDP SPT=427 DPT=51840 ...
```

(A stateful firewall can't match a unicast reply to a multicast query, so it treats replies as unsolicited.)

### Fix (run by the user; needs sudo)

```bash
sudo ufw allow in on enp0s20f0u2u1u1 proto udp from 192.168.0.0/24 port 427 comment 'Brompton Tessera SLP discovery'
```

Processors appeared immediately. If control ever fails after discovery, the broader fallback is:

```bash
sudo ufw allow in on enp0s20f0u2u1u1 from 192.168.0.0/24 comment 'Brompton show network'
```

**Note:** the rule is tied to the interface name. A USB ethernet adapter's name (`enp0s20f0u2u1u1`) depends on the USB port/hub; if you plug in elsewhere, check `ip -br addr` and add the rule for the new name. Wi-Fi didn't need to be turned off — queries reached the wired network fine.

---

## Troubleshooting quick reference

| Symptom | Cause / fix |
|---|---|
| No Wine window at all, or window not clickable / blank | Corrupt `CaptionHeight`/`MenuHeight`/`SmCaptionHeight` in `user.reg` → Step 1 |
| Window half black | Omarchy floating-workspace mode resized it → `float = true` rule (Step 5) |
| Dock groups Tessera with other Wine apps | Missing `SteamAppId` env var / `StartupWMClass` mismatch (Step 4/5) |
| No processors listed | ufw blocking UDP src 427 replies → Step 6; check `journalctl -k \| grep 'UFW BLOCK'` |
| `Executable file path does not exist` | Used `~` inside quotes — use an absolute path |
| Find window class / title | `hyprctl clients -j` |
| Check what Wine thinks a window's geometry is | `DISPLAY=:0 xprop -id <id> WM_NORMAL_HINTS` |

## Notes

- Launching Wine from **Claude Code's sandboxed shell** can't reach the display (the installer sat idle with no window). Commands that open windows have to run outside the sandbox — a normal terminal is fine.
- `bottles-cli` ignores the bottle's `virtual_desktop` setting when running a program; not needed anyway after Step 1.
- Text is small because Wine renders at 1× on the 4K panel (Xwayland zero-scaling). Optional fix: set the bottle's DPI to 192 (`LogPixels`), not applied.

---

## Appendix — `exeicon.py` (extract an icon from a Windows .exe)

```python
"""Extract the first icon group from a Windows PE file into a .ico file.
Usage: exeicon.py <file.exe> <out.ico>"""
import struct, sys

data = open(sys.argv[1], "rb").read()
pe = struct.unpack_from("<I", data, 0x3C)[0]
assert data[pe:pe + 4] == b"PE\0\0"
nsec = struct.unpack_from("<H", data, pe + 6)[0]
optsize = struct.unpack_from("<H", data, pe + 20)[0]
opt = pe + 24
magic = struct.unpack_from("<H", data, opt)[0]
ddir = opt + (96 if magic == 0x10B else 112)
rsrc_rva = struct.unpack_from("<I", data, ddir + 2 * 8)[0]
secs = []
for i in range(nsec):
    s = opt + optsize + i * 40
    vsize, va, rawsize, rawptr = struct.unpack_from("<IIII", data, s + 8)
    secs.append((va, max(vsize, rawsize), rawptr))

def off(rva):
    for va, size, raw in secs:
        if va <= rva < va + size:
            return rva - va + raw
    raise ValueError(hex(rva))

base = off(rsrc_rva)

def entries(dir_off):
    named, ids = struct.unpack_from("<HH", data, dir_off + 12)
    for i in range(named + ids):
        name, target = struct.unpack_from("<II", data, dir_off + 16 + i * 8)
        yield name, target

def first_leaf(target):
    while target & 0x80000000:
        target = next(entries(base + (target & 0x7FFFFFFF)))[1]
    rva, size = struct.unpack_from("<II", data, base + target)
    return data[off(rva):off(rva) + size]

types = {name: t for name, t in entries(base)}
icons = {name: first_leaf(t) for name, t in entries(base + (types[3] & 0x7FFFFFFF))}
group = first_leaf(next(entries(base + (types[14] & 0x7FFFFFFF)))[1])
count = struct.unpack_from("<HHH", group, 0)[2]
dirents, blobs, offset = [], [], 6 + 16 * count
for i in range(count):
    w, h, cc, r, planes, bpp, size, iid = struct.unpack_from("<BBBBHHIH", group, 6 + i * 14)
    blob = icons[iid]
    dirents.append(struct.pack("<BBBBHHII", w, h, cc, r, planes, bpp, len(blob), offset))
    blobs.append(blob)
    offset += len(blob)
with open(sys.argv[2], "wb") as f:
    f.write(struct.pack("<HHH", 0, 1, count) + b"".join(dirents) + b"".join(blobs))
print("icons:", count)
```

`magick identify out.ico` lists the frames; pick the largest index.
