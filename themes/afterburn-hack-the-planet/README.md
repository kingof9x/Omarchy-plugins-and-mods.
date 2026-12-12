# Afterburn Hack the Planet (theme)

**Kind:** edition of [SilverWulf's Afterburn theme](https://github.com/silverwulf212/omarchy-afterburn-theme)
(MIT, base commit `1be4011`). Made 2026-12-12 from [hack-the-planet](../hack-the-planet/).

The Hack the Planet palette (neon orange and violet, *Hackers*, 1995) with every Afterburn effect: glow, heat
levels, dimmed unfocused windows, the error flash, the colour picker and lock-screen embers.

- **Border:** orange `#ff7a1a` → violet `#b44bff` → light orange `#ffb070`. Afterburn needs three stops, so the
  light orange was added to the original orange-to-violet pair. Cool heat level middle stop: `#c4502a`.
- **Settings (`edition.conf`):** cursor `hack-the-planet`, slow turn (10 s), `ROTATE_EASE=1.5`, dim 0.10,
  glow 18, `spark` lock embers.
- **Eased border turn (new):** the border turns while the saver is off (plugged in) and stands still while it is
  on (battery, power-saver profile). Between the two it slows to a stop, or speeds up, in 1.5 s, and the glow
  fades with it. See patch 0003.
- **Cursor:** `hack-the-planet`, the glitch effect with violet and light-orange slices (`cursor-effect/`).
- **Wallpapers:** the PCB city still, and `live-pcb-city.mp4`: a 12 s seamless loop of the same image where
  light pulses run along the circuit traces (mostly out from the CPU, some violet) and some building windows go
  dark, flare or flicker now and then. Made with `tools/render-live.py` (numpy, scipy, Pillow, ffmpeg). No cool
  or hot heat wallpapers.

## Needs

1. The Afterburn base theme and its extras installed (`extras/install.sh`).
2. **Three patches to the Afterburn theme** (`afterburn-patches/`). 0001 and 0002 are the same as in
   [afterburn-cyber-orange](../afterburn-cyber-orange/); skip them if you have them.
   - 0001: `cyber-orange` in the list of cursor effects.
   - 0002: edition names with a hyphen can read their `edition.conf`.
   - 0003: the new edition key `ROTATE_EASE` (off, or 0.3 to 5 seconds; base: off) and `hack-the-planet` in
     the list of cursor effects. With `ROTATE_EASE` set, `afterburn apply` turns Hyprland's own `borderangle`
     loop off and adds `extras/hyprland-spin.lua` to the generated `hyprland.lua`: an `hl.timer` turns the
     gradient, so the turn can ease. A saver or quiet change then needs no Hyprland reload. The phase is kept
     in `~/.local/state/afterburn/spin`. `afterburn status` gets a `turn:` line. Tests included.
   ```bash
   cd ~/.config/omarchy/themes/afterburn && git am /path/to/afterburn-patches/*.patch
   ```
3. The Ghostty cursor effect (`cursor-effect/`): `hack-the-planet.conf` goes in `~/.config/ghostty/cursor-effects/`,
   `hack-the-planet-cursor.glsl` in `~/.config/ghostty/shaders/`.

## Install

```bash
cp -r afterburn-hack-the-planet ~/.config/omarchy/themes/   # without the README, patches and cursor-effect folders if you like
omarchy theme set afterburn-hack-the-planet
omarchy theme bg set ~/.local/state/omarchy/current/theme/backgrounds/live-pcb-city.mp4   # the live wallpaper
```
Check: `afterburn status` shows `ROTATE_EASE 1.5 (edition)`, `CURSOR_FX hack-the-planet (edition)` and a
`turn:` line.

## Cost and notes

- While the border turns, the Lua timer costs about 9% of one CPU core (GPD Pocket 4, 30 frames a second).
  A still border costs nothing. Hyprland's own turn costs less but cannot ease.
- "Plugged in" means Afterburn's saver is off. The saver follows the power-saver profile, which Omarchy picks
  on battery. Balanced or performance on battery also turns the border.
- Grouped windows keep a still gradient: setting the group border every frame costs about a third of a core.
- The cursor effect is off while the saver is on (normal Afterburn behaviour).
- After a `git pull` of Afterburn, check that the patches are still there (`git log --oneline -4`).
