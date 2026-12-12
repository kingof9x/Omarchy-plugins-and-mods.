# Hack The Planet (theme)

**Kind:** own. Made 2026-11-06 on the Pixelbook Go; login screen and NYNEX.OS logo added 2026-11-16.

Neon orange with a little purple, after the film *Hackers* (1995). The whole look in one folder:

| Part | Folder | Where it goes |
|---|---|---|
| Theme (colours, icons) | `colors.toml`, `icons.theme` | `~/.config/omarchy/themes/hack-the-planet/` |
| Wallpaper | `backgrounds/1-pcb-city-anime.webp` | same, in `backgrounds/` |
| Login screen (SDDM) | `login-screen/sddm/` | `/usr/share/sddm/themes/omarchy/` (root) |
| Boot and disk-unlock screen (Plymouth) | `login-screen/plymouth/` | `/usr/share/plymouth/themes/omarchy/` (root) |
| Screensaver | `screensaver/screensaver.txt` | `~/.config/omarchy/branding/screensaver.txt` |

Only `colors.toml` is needed for the theme: Omarchy makes the terminal, Hyprland, btop, Neovim and other app
colours from it. Where the wallpaper and title come from is in [CREDITS.txt](CREDITS.txt).

## Install

From this folder:

```bash
# Theme and wallpaper
mkdir -p ~/.config/omarchy/themes/hack-the-planet
cp -r colors.toml icons.theme chromium.theme CREDITS.txt backgrounds ~/.config/omarchy/themes/hack-the-planet/
omarchy theme set hack-the-planet

# Screensaver (keeps your old one)
cp ~/.config/omarchy/branding/screensaver.txt ~/.config/omarchy/branding/screensaver.txt.bak
cp screensaver/screensaver.txt ~/.config/omarchy/branding/screensaver.txt
```

The screensaver is Omarchy's own (`omarchy-screensaver`), which draws `screensaver.txt` in the theme's
colours. With the Screensaver Manager plugin, choose **Omarchy (Theme Match)**.

### Login screen (needs root)

The folders hold only the files that differ from Omarchy's own login screen: the NYNEX.OS logo, the
password box, lock and dot images in orange, and the background colour `#0d0a14` in `Main.qml` and
`omarchy.script`. Copy them over the originals:

```bash
sudo cp /usr/share/sddm/themes/omarchy -r /usr/share/sddm/themes/omarchy.bak
sudo cp /usr/share/plymouth/themes/omarchy -r /usr/share/plymouth/themes/omarchy.bak
sudo cp login-screen/sddm/* /usr/share/sddm/themes/omarchy/
sudo cp login-screen/plymouth/* /usr/share/plymouth/themes/omarchy/
sudo limine-update      # puts the new Plymouth screen into the boot image
```

With automatic login turned on, the Plymouth disk-unlock prompt is the only password screen you see. SDDM
shows after you log out.

> **Updates undo the login screen.** Both folders belong to the `omarchy-settings` package, so an
> `omarchy update` that ships a new version puts the originals back. Copy the files again (and run
> `sudo limine-update`) afterwards.

## Undo

```bash
omarchy theme set "Tokyo Night"   # or any other theme
cp ~/.config/omarchy/branding/screensaver.txt.bak ~/.config/omarchy/branding/screensaver.txt
sudo pacman -S omarchy-settings   # puts back the original login screens
sudo limine-update
```

## Fastfetch logo

Added 2026-12-11. [`fastfetch/`](fastfetch/) holds the NYNEX.OS floppy logo that fastfetch shows
(`~/.config/omarchy/branding/about.txt`), and the fastfetch config that draws it in the theme's orange and
names the OS **NYNEX.OS**. Install steps are in [fastfetch/README.md](fastfetch/README.md).

## Notes from the GPD Pocket 4 (Omarchy 4.6.1, 2026-12-12)

- **Chrome turned purple.** Omarchy writes the browser colour policy (`BrowserThemeColor` in
  `/etc/opt/chrome/policies/managed/color.json`) from the theme's background, `#0d0a14`. Chrome makes its
  whole tab and toolbar palette from that one colour and keeps its hue, and `#0d0a14` is a very dark
  purple, so Chrome showed clear purple. On the Pixelbook Go, where the theme was made, Chrome was not
  purple. `chromium.theme` (`13,13,13`, a neutral near-black) is used in place of the background, so Chrome
  stays grey. Delete the file to get the old behaviour back.
- **Boot and disk-unlock screen.** Since Omarchy 4.6 the boot splash is Omarchy's own screen, not
  Plymouth, and it takes its colours from `colors.toml` when you set the theme. The background and orange
  accent need no extra step. Its logo is the built-in Omarchy wordmark and cannot be changed without
  editing package files. The files in `login-screen/plymouth/` apply only to older Omarchy versions;
  do not copy the old `omarchy.script` over a newer one. The NYNEX logo on the Pixelbook Go's firmware
  screen is a coreboot change, so it applies only to that machine.
- **Fastfetch without root.** Fastfetch reads `~/.config/fastfetch/config.jsonc` before
  `/etc/fastfetch/config.jsonc`. Copy the current `/etc` file there and make the two edits in
  `fastfetch/changes-from-omarchy.patch`. Omarchy updates to the `/etc` file do not reach that copy.
