# Afterburn Cyber Orange (theme)

**Kind:** edition of [SilverWulf's Afterburn theme](https://github.com/silverwulf212/omarchy-afterburn-theme)
(MIT, base commit `1be4011`). Made 2026-12-09.

A copy of the `afterburn-cyber` edition turned back to orange:

- Palette = the base Afterburn orange (`afterburn_cool = #e8703a`); red, yellow, green and magenta as in Cyber.
- Cyber's settings kept: slow turn, dim 0.12, glow 17, falling lock-screen embers; Yaru-dark icons.
- Cyber's still images, heat variants and `unlock.png` turned orange with `magick -modulate 100,100,56`
  (unlock: 50.5). The live wallpaper `live-amber-path.mp4` is Cyber's `live-phosphor-path.mp4` through
  ffmpeg `hue=h=-89`. Stills 2-6 are the base theme's originals.

## Needs

1. The Afterburn base theme and its extras installed (`extras/install.sh`).
2. **Two small patches to the Afterburn theme** (`afterburn-patches/`), or the edition falls back to the
   default cursor effect:
   - `cyber-orange` is added to the list of cursor effects.
   - edition names with a hyphen (`afterburn-cyber-orange`) can read their `edition.conf`.
   ```bash
   cd ~/.config/omarchy/themes/afterburn && git am /path/to/afterburn-patches/*.patch
   ```
3. The Ghostty cursor effect (`cursor-effect/`): `cyber-orange.conf` goes in `~/.config/ghostty/cursor-effects/`,
   `cyber-orange-cursor.glsl` in `~/.config/ghostty/shaders/`. It is Cyber's shader with orange rain and trail.

## Install

```bash
cp -r afterburn-cyber-orange ~/.config/omarchy/themes/   # without the README, patches and cursor-effect folders if you like
omarchy theme set afterburn-cyber-orange
```
Check: `afterburn status` shows `CURSOR_FX cyber-orange (edition)`.
