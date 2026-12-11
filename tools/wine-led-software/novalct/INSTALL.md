# NovaStar NovaLCT 5.9.2 on Linux (Wine / Bottles)

> **In this repo:** written on the machine where it was first installed (Pixelbook Go, 2026-11-09), with
> home paths replaced by `$HOME` / `$USER`. Start with [../README.md](../README.md): it lists the prerequisites,
> the order to do things in and the files in this folder. The scripts from the appendices are in
> [`../shared/`](../shared/).

How NovaStar's **NovaLCT 5.9.2** (Windows LED screen configuration software, a .NET Framework app) was installed and made to launch cleanly on an Omarchy (Arch + Hyprland) laptop.

Date: 2026-11-09. Status: **the software runs** (main window shows "NovaLCT V5.9.2 (No Hardware)"). **Connecting to a NovaStar processor over the network has not been tested yet.**

---

## End result

- NovaLCT runs from the **dock** and from **Omarchy menu → LED Software → NovaLCT**.
- One clean main window opens centered; NovaLCT's background helper windows are hidden.
- The installer was used once; day to day you launch the installed `NovaLCT.exe`.

## The system

| Item | Value |
|---|---|
| OS | Omarchy (Arch Linux) with Hyprland (Lua config), Xwayland |
| Display | 3840×2160 laptop panel, Hyprland scale 2, `xwayland:force_zero_scaling = true` |
| Wine manager | Bottles 67.6 (native pacman package) |
| Bottle | **`NovaLCT 5.9.2`** (folder `~/.local/share/bottles/bottles/NovaLCT-5.9.2/`) — win64, Windows 10, Application environment |
| Runner | `soda-11.0-10` (Wine 11, Proton-based) |
| .NET | Microsoft .NET Framework **4.0 + 4.8** (4.8.03761), Wine Mono removed |
| Installer | `NovaLCT V5.9.2.exe` (Inno Setup 5.5, ~330 MB, from NovaStar, shipped as `NovaLCT V5.9.2.zip`). Below it is `$NOVALCT_EXE` |
| Installed to | `C:\users\<you>\AppData\Roaming\Nova Star\NovaLCT\Bin\NovaLCT.exe` (32-bit .NET) |
| Settings/logs | `C:\users\<you>\AppData\Roaming\NovaLCT 2012\Config\` (logs in `LogInfo\`) |

An older bottle, **`Nova LCT`** (folder `Nova-LCT`), is left over from a first attempt. It is half-converted and unused — safe to delete from the Bottles app.

---

## Short version (to redo it from scratch)

1. **Create a fresh bottle**, then **fix its corrupt window metrics**.
2. **Install .NET Framework 4.0, then 4.8** (Bottles' CLI/GUI can't do it here — use the patched script in the appendix).
3. **Install NovaLCT silently** with Inno Setup switches; ignore the USB driver popup.
4. **Register** `NovaLCT.exe` in the bottle.
5. **Unique window class**: env var `SteamAppId=novalct`.
6. **Hide Wine's tray boxes**: `ShowSystray = 0`.
7. **Hyprland rules**: hide helper windows (without letting them take focus) and exempt NovaLCT from floating-workspace mode.
8. **Desktop entry + icon + dock pin + menu entry.**

---

## What went wrong on the first attempt (old `Nova LCT` bottle)

1. NovaLCT was installed, but **crashed in Wine Mono** (Wine's built-in .NET replacement):
   ```
   * Assertion at .../wine-mono-11.2.0/mono/mono/metadata/image.c:2199, condition `m_image_is_module_handle (image)' not met
   err:mscoree:expect_no_runtimes Process exited with a Mono runtime loaded.
   ```
   → NovaLCT needs **Microsoft's real .NET Framework**.
2. Installing `dotnet48` failed (in the Bottles app and from the CLI) with **"Cannot determine the current Windows version."** — a Bottles bug (below).
3. After working around that, `dotnet48` was installed **without `dotnet40`**, so NovaLCT failed with:
   ```
   err:module:fixup_imports_ilonly mscoree.dll not found, IL-only binary L"NovaLCT.exe" cannot be loaded
   ```
   Bottles' `dotnet48` recipe depends on `dotnet40`, and it's the **.NET 4.0 installer that puts the real `mscoree.dll`** in `system32`/`syswow64`. 4.0 can't be added afterwards (it refuses when 4.8 is present), so a **fresh bottle** was built in the right order.

---

## Step 1 — Create the bottle and fix the window metrics

```bash
bottles-cli new --bottle-name "NovaLCT 5.9.2" --environment application --arch win64 --runner soda-11.0-10
```

**Every bottle Bottles creates on this machine** gets garbage in `user.reg` under `[Control Panel\\Desktop\\WindowMetrics]`:

```
"CaptionHeight"="7274602"
"MenuHeight"="7274602"
"SmCaptionHeight"="7274602"
```

This makes all Wine windows invisible, ~7 million px off-screen, 1 px tall, blank, or unclickable. Fix before doing anything else:

```bash
B=~/.local/share/bottles/bottles/NovaLCT-5.9.2
bottles-cli stop -b "NovaLCT 5.9.2"
cp "$B/user.reg" "$B/user.reg.bak-captionfix"
sed -i -E '/^"(CaptionHeight|MenuHeight|SmCaptionHeight)"="7274602"$/d' "$B/user.reg"
grep -c 7274602 "$B/user.reg"   # → 0
```

(Edit `user.reg` only while no `wineserver` for the bottle is running.)

---

## Step 2 — Install .NET Framework 4.0 → 4.8

### The Bottles bug
Bottles' dependency installer runs `winecfg -v` to remember the current Windows version before switching to win7 for the .NET installer. With Wine 11 runners, `winecfg -v` prints the version (`win10`) to **stderr**, but Bottles 67.6 reads **stdout**, gets nothing, and aborts:

```
Cannot determine the current Windows version.
```

(Source: `/usr/share/bottles/bottles/backend/wine/winecfg.py`, `get_windows_version`.) This affects any dependency whose recipe has a `set_windows` step — including all the .NET Framework ones — in both the GUI and the CLI. `bottles-cli` also has no command to install dependencies at all.

### The workaround
`bottles_dep.py` (appendix) drives Bottles' own backend the same way the GUI does, but:
- answers the Windows version from the bottle's config instead of `winecfg -v`, and
- installs a dependency's own `Dependencies` first (so `dotnet48` pulls in `dotnet40`).

```bash
python3 -I ../shared/bottles_dep.py "NovaLCT 5.9.2" dotnet48
```

Output (abridged, ~15–25 min total):

```
installing dotnet40 - Microsoft .NET Framework 4
  [dotnet40] step: Running uninstaller (Wine Mono)...
  [dotnet40] step: Running dotnet40.exe…
  [dotnet40] result ok: True
installing dotnet48 - Microsoft .NET Framework 4.8
  [dotnet48] step: Running dotnet48.exe…
  [dotnet48] result ok: True
```

`err:winediag:CorIsLatestSvc ... broken .NET installation` lines during the 4.8 install are normal.

### Verify

```bash
B=~/.local/share/bottles/bottles/NovaLCT-5.9.2
strings "$B/drive_c/windows/syswow64/mscoree.dll" | grep -c 'Wine builtin'   # → 0 (real Microsoft file)
grep -A12 'NDP\\\\v4\\\\Full\]' "$B/system.reg" | grep Version              # → "4.8.03761"
```

Bottles' recipes also set the DLL override `mscoree=native`.

---

## Step 3 — Install NovaLCT (silent Inno Setup)

The installer is Inno Setup 5.5, so it supports unattended mode. Writing a log helps:

```bash
bottles-cli run -b "NovaLCT 5.9.2" \
  -e "$NOVALCT_EXE" \
  -- /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- '/LOG=C:\novalct-install.log'
```

- Use an **absolute path** — `~` inside quotes isn't expanded (*"Executable file path does not exist"*).
- The log is in Chinese (GBK): `iconv -f GBK -t UTF-8 < .../drive_c/novalct-install.log`. **`安装成功`** = "installation successful".
- After installing, it runs extras: `vc_redist.x86.exe /q` (fine), registers NovaMonitorManager, and offers the **USB-to-serial driver** ("你的电脑未安装USB转串口的驱动" — "USB-serial driver not installed, click OK to install"). That launches **DPInst**, which shows **"DPInst.exe does not execute on your current operating system"**. Windows kernel drivers can't run under Wine; just click OK. NovaLCT itself doesn't need it, and network-connected processors don't use it.

---

## Step 4 — Register the program

```bash
bottles-cli add -b "NovaLCT 5.9.2" -n "NovaLCT" \
  -p "$HOME/.local/share/bottles/bottles/NovaLCT-5.9.2/drive_c/users/$USER/AppData/Roaming/Nova Star/NovaLCT/Bin/NovaLCT.exe"

bottles-cli run -b "NovaLCT 5.9.2" -p "NovaLCT"
```

First launch is slow (≈20–40 s — .NET compiles on first run). NovaLCT starts several processes: `NovaLCT.exe`, `MarsServerProvider.exe`, `NovaMonitorManager.exe`, `MonitorDaemon`, an auto-upgrade checker.

---

## Step 5 — Unique window class

Proton-based runners give every app the X11 class `steam_proton`. Setting **`SteamAppId`** changes it to `steam_app_<value>` (`SteamGameId` does *not*). In the bottle's `bottle.yml`:

```yaml
Environment_Variables:
    SteamAppId: novalct
```

NovaLCT's windows then have class **`steam_app_novalct`** — used by the dock (`StartupWMClass`) and the Hyprland rules.

---

## Step 6 — Hide Wine's stand-in system tray

NovaLCT creates a tray icon. With no XEmbed tray on the desktop, Wine shows its own tiny tray boxes (blank 80×10 and 39×10 windows from `explorer.exe` and `NovaLCT.exe`). Turn that off:

```bash
for k in 'HKEY_CURRENT_USER\Software\Wine\Explorer' 'HKEY_CURRENT_USER\Software\Wine\Explorer\Desktops\Default'; do
  bottles-cli reg add -b "NovaLCT 5.9.2" -k "$k" -v ShowSystray -d 0 -t REG_DWORD
done
```

---

## Step 7 — Hyprland window rules

File: `~/.config/hypr/led-software.lua`, loaded from the end of `~/.config/hypr/hyprland.lua`:

```lua
-- LED processor software (NovaLCT / Tessera under Wine) window rules.
require("hypr.led-software")
```

Contents:

```lua
-- LED processor software running under Wine/Bottles.
-- Each bottle sets SteamAppId, so its windows get class steam_app_<id>.
--
-- Don't float/center/move NovaLCT's real windows here: moving a Wine window
-- after it maps made clicks fall through to the desktop.

-- Float our own way, so Omarchy's floating-workspace mode leaves these windows
-- at the size Wine gives them (its 1100x760 resize left NovaLCT half black).
-- Floating alone doesn't move or resize them.
o.window({ class = "^steam_app_(novalct|tessera)$" }, { float = true })

-- NovaLCT background helpers are hidden windows on Windows; park them on a
-- special workspace so they don't cover the desktop or fill the dock.
-- (Don't match an empty title: the main window maps with one briefly.)
-- They must never take focus or honour activation: a helper asking to be
-- activated pulls the special workspace open over the desktop, and then
-- clicks land on it instead of NovaLCT.
o.window({
  class = "^steam_app_novalct$",
  title = "^(MarsServerProvider|MonitorDaemon|监控终端|CustomToolTip|[0-9A-F-]{36})$",
}, {
  workspace = "special:led-helpers silent",
  no_focus = true,
  no_initial_focus = true,
  focus_on_activate = false,
})
```

After editing: `hyprctl reload` then `hyprctl configerrors` (must be empty).

### Why each rule exists (lessons learned)

- **Helper windows** (`MarsServerProvider`, `MonitorDaemon`, `监控终端` = "monitoring terminal", `CustomToolTip`, GUID-titled windows) are hidden on Windows but show up under Wine — `MarsServerProvider` even tiled itself over half the screen.
- **Don't match empty titles**: the update dialog and some windows map with an empty title for a moment; a `^$` match sent the main window into the hidden workspace too.
- **`no_focus` / `focus_on_activate = false` are essential.** Without them a helper requested activation, Hyprland **opened the hidden special workspace over the whole screen**, and clicks hit that overlay instead of NovaLCT. Clicking its empty area fell through to the desktop — a double-click there opens **Omarchy's wallpaper chooser**, which is what the user saw. If it ever happens again, close it with:
  ```bash
  hyprctl dispatch 'hl.dsp.workspace.toggle_special("led-helpers")'
  ```
  and check `hyprctl monitors | grep 'special workspace'` (should be `0 ()`).
- **Don't `center`/`move`/`size` NovaLCT's real windows.** Wine already opens the main window centered; moving Wine windows after they map makes Wine and Hyprland disagree.
- **Floating-workspace mode**: Omarchy can put a workspace into a floating mode that resizes every new window to ~1100×760. Wine didn't redraw, leaving NovaLCT half black. Any app with its own `float = true` rule (registered through `o.window`) is exempt, hence the first rule.

---

## Step 8 — Shortcut: icon, desktop entry, dock, menu

### Icon
`NovaLCT.exe` only contains icons up to **48×48**. Extracted with `exeicon.py` (see the Tessera doc's appendix, or the copy in this doc's appendix):

```bash
python3 -I ../shared/exeicon.py ".../NovaLCT/Bin/NovaLCT.exe" novalct.ico
mkdir -p ~/.local/share/icons/hicolor/48x48/apps
magick "novalct.ico[5]" ~/.local/share/icons/hicolor/48x48/apps/novalct.png
gtk-update-icon-cache -f -t ~/.local/share/icons/hicolor
```

### Desktop entry — `~/.local/share/applications/novalct.desktop`

```ini
[Desktop Entry]
Type=Application
Name=NovaLCT
GenericName=LED Display Configuration
Comment=NovaStar NovaLCT 5.9.2 (Windows, via Bottles)
Exec=bottles-cli run -b "NovaLCT 5.9.2" -p "NovaLCT"
Icon=novalct
Categories=AudioVideo;Video;
Keywords=novastar;nova;lct;led;processor;
StartupWMClass=steam_app_novalct
Terminal=false
```

### Dock — `~/.config/omarchy/shell.json` → `dock.pinned` gets `"novalct"`.

### Menu — `~/.config/omarchy/extensions/omarchy-menu.jsonc` (in the **LED Software** submenu with Tessera):

```jsonc
"led": {"icon":"󰕮","label":"LED Software","description":"LED processor and wall tools"},
"led.tessera": {"icon":"󰍹","label":"Tessera Remote","description":"Brompton Tessera Remote 3.5.2 (Windows, via Bottles)","action":"uwsm-app -- tessera-remote.desktop"},
"led.novalct": {"icon":"󰍹","label":"NovaLCT","description":"NovaStar NovaLCT 5.9.2 (Windows, via Bottles)","action":"uwsm-app -- novalct.desktop"},
```

---

## Everyday notes and troubleshooting

| Symptom | Cause / fix |
|---|---|
| Clicking the dock icon shows **"program has started"** but no window | NovaLCT is single-instance and an old copy is still running windowless. `bottles-cli stop -b "NovaLCT 5.9.2"`, then launch again. |
| **"Online Update — A new version is available"** prompt at launch | Click **Close** (tick "Do not show again"). Updating under Wine is not recommended. Clicking **OK** starts an update that closes NovaLCT (it did not install anything when tried). `Config\UpgradeInfo.txt` just records "update available" — NovaLCT rewrites it, so editing it doesn't suppress the prompt. |
| Clicks fall through to the desktop / wallpaper chooser opens | Hidden helper workspace got opened over the screen — see Step 7 (toggle it closed). |
| Window half black | Floating-workspace mode resized it — needs the `float = true` rule. |
| Tiny blank boxes in a corner | Wine tray — `ShowSystray = 0` (Step 6). |
| `mscoree.dll not found` | .NET 4.0 missing — must be installed before 4.8 (Step 2). |
| Mono assertion crash | .NET Framework not installed (Wine Mono can't run NovaLCT). |
| Text is small | Wine renders at 1× on the 4K panel; optional DPI tweak not applied. |

---

## Next: connecting to a processor (not done yet)

NovaLCT normally talks to sending cards over **USB** (a CP210x USB-serial chip) or to processors over **Ethernet**. The user connects over the network.

- Wine uses the host network directly (as with Tessera).
- NovaLCT's log already shows its monitoring service (WCF `AnnouncementServiceInitialize`, UDP multicast/broadcast) erroring at startup — worth watching once a processor is present: `C:\users\<you>\AppData\Roaming\NovaLCT 2012\Config\LogInfo\LCT\LCT.log`.
- Expect the host **ufw** firewall to block NovaLCT's discovery replies, like it did Tessera's SLP replies. Diagnose with:
  ```bash
  journalctl -k --since -10min | grep 'UFW BLOCK'
  ```
  then allow the show network on the ethernet interface, e.g.:
  ```bash
  sudo ufw allow in on <iface> from <processor-subnet> comment 'NovaStar show network'
  ```
- NovaLCT's bundled **WinPcap** (`Source\Driver\WinPcap_4_1_3.exe`) is a Windows kernel driver and cannot work under Wine; features that depend on raw packet capture may not work.
- USB sending cards: the Windows driver can't load, but Linux has a native `cp210x` driver and Wine maps `/dev/ttyUSB*` to `COM` ports, so it may still work.

---

## Appendix A — `bottles_dep.py` (install a Bottles dependency, with the winecfg fix)

```python
"""Install a Bottles catalog dependency into a bottle, the way the GUI does.
Usage: bottles_dep.py <bottle name> <dependency>"""
import os, sys, warnings
os.environ.setdefault("CPAK_CONTAINER_ID", "1")
warnings.filterwarnings("ignore")
import gi
gi.require_version("Gtk", "4.0")
sys.path.insert(1, "/usr/share/bottles")
from gi.repository import Gio
from bottles.backend.managers.manager import Manager
from bottles.frontend.params import APP_ID
from bottles.backend.models.result import Result
from bottles.backend.wine import winecfg as _winecfg

# Wine 11 runners print `winecfg -v` to stderr, which Bottles 67.6 does not
# read, so it fails with "Cannot determine the current Windows version".
# Answer from the bottle's own config instead.
def _get_windows_version(self):
    return Result(True, data=self.config.Windows)
_winecfg.WineCfg.get_windows_version = _get_windows_version

bottle_name, dep = sys.argv[1], sys.argv[2]
mng = Manager(g_settings=Gio.Settings.new(APP_ID), is_cli=True)
mng.check_bottles()
catalog = mng.dependency_manager.fetch_catalog()
if dep not in catalog:
    sys.exit(f"dependency {dep!r} not in catalog ({len(catalog)} known)")


def install(name, done):
    """Install name's own dependencies first, as the Bottles GUI does."""
    if name in done:
        return True
    manifest = mng.dependency_manager.get_dependency(name)
    for sub in manifest.get("Dependencies", []):
        if not install(sub, done):
            return False
    config = mng.local_bottles[bottle_name]
    if name in config.Installed_Dependencies:
        print("already installed:", name, flush=True)
        done.add(name)
        return True
    print("installing", name, "-", catalog.get(name, {}).get("Description"), flush=True)
    res = mng.dependency_manager.install(
        config, [name, catalog.get(name, manifest)],
        progress_cb=lambda m: print(f"  [{name}] step:", m, flush=True),
    )
    print(f"  [{name}] result ok:", res.ok, "message:", getattr(res, "message", None), flush=True)
    mng.check_bottles()
    done.add(name)
    return res.ok


sys.exit(0 if install(dep, set()) else 1)
```

Notes: run it with the bottle stopped; it takes the bottle's **name** (e.g. `"NovaLCT 5.9.2"`), not the folder name. Don't wait on Bottles' `DependenciesOrganizing` event in CLI mode — it never fires; `fetch_catalog()` is called directly instead.

## Appendix B — `exeicon.py`

Same script as in the Tessera guide's appendix; the file is [`../shared/exeicon.py`](../shared/exeicon.py). It reads the PE resource table and writes the first icon group to a `.ico`; `magick identify file.ico` lists the frames.
