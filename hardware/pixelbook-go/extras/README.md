# Pixelbook Go: personal extras

Copied from the Pixelbook Go (NYNEX) on 2026-12-11. These are personal look-and-feel pieces that existed only on
this laptop, saved here so a rebuild can bring them back.

| Folder | Goes to | What it is |
|---|---|---|
| `themes/hack-the-planet/` | `~/.config/omarchy/themes/hack-the-planet/` | Own Omarchy theme (Hackers film look): `colors.toml`, `icons.theme`, background. Select it with `omarchy theme set hack-the-planet` (or the Style menu) |
| `branding-logo/nynex-os-orange.png` | anywhere | Boot splash logo. Applied with `omarchy plymouth set '#0d0a14' '#ff7a1a' /path/to/nynex-os-orange.png` (the command used, from shell history) |
| `tux-landscape-screensaver/` | build, then `~/.local/bin/` | Own ASCII-landscape screensaver in C (source only; no other copy exists). `make`, then `install -Dm755 tux-landscape-screensaver ~/.local/bin/`. Used by two custom entries in `../config/omarchy/screensaver-manager.json` |
| `hackers-desktop/hackers-desktop` | `~/.local/bin/` | Opens the Hackers-themed herdr desktop in its own Ghostty window (needs `herdr-app-desktop-bin`, `ghostty`). Launcher: `../config/applications/hackers-desktop.desktop`; also offered as a default terminal in `../config/omarchy/omarchy-menu.jsonc` |
| `hackers-desktop/config/` | `~/.config/hackers-desktop/` | That desktop's herdr, Ghostty (CRT shader), btop, starship and bash config |
| `hackers-desktop/herdr-screensaver-managed` | `~/.local/bin/` | Runs the Herdr screensaver inside Screensaver Manager. **Currently broken:** it calls the `io.github.minyona.herdr-screensaver` plugin, which was removed (`omarchy plugin remove` in shell history). Reinstall it with `omarchy plugin add https://github.com/minyona/herdr-screensaver-omarchy.git --enable` if you want the "Herdr" screensaver entry to work, or drop that entry |

The large work folder `~/Work/hack-the-planet-build/` (331 MB of image sources and build scripts for the logo
and theme art) is **not** copied; only its finished outputs above are.
