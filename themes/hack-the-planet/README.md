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
cp -r colors.toml icons.theme CREDITS.txt backgrounds ~/.config/omarchy/themes/hack-the-planet/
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
