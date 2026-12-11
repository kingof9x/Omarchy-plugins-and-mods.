# Tux ASCII Landscape Screensaver (`tux-landscape-screensaver`)

A minimal-resource terminal ASCII landscape screensaver for [Omarchy](https://omarchy.org/), inspired by the moving ASCII landscape in [Claude FM (`tRsQsTMvPNg`)](https://www.youtube.com/watch?v=tRsQsTMvPNg) and featuring a hiking **Linux Tux penguin** with a backpack and walking stick.

## Features

- **Multi-layered Parallax ASCII Terrain**:
  - Drifting wispy ASCII clouds (`_ - . ' : • / \ | ( ) < >`) at varying speeds
  - Rolling hills with coherent 2D stratified textures (`#`, `X`, `■`, `≡`, `/`, `\`, `<`, `>`) and deep ink shadow bands
  - Craggy foreground rock silhouettes and root crevices
- **Linux Tux Hiker**:
  - Rendered with 24-bit TrueColor Unicode half-blocks (`▀`, `▄`, `█`) for square pixel-art fidelity
  - 4-frame walking cycle with animated webbed feet, swinging wooden walking stick, strapped hiker's backpack with bedroll, and periodic eye blinks
  - Dynamically tracks the contour of the hill beneath his feet
- **Omarchy Theme Integration**:
  - Automatically reads `~/.local/state/omarchy/current/theme/colors.toml` (`--theme omarchy`, default)
  - Includes `--theme video` for the original warm parchment/ink aesthetic and `--theme dark` for pure black OLED displays
- **Ultra-Low Resource Usage**:
  - Pure C11 (~46 KB binary, zero external library dependencies)
  - Differential cell emitter (`~7 KB/frame`, `< 0.5%` single-core CPU at 20 FPS, `~2.8 MB` RSS)
  - Synchronized terminal updates (`DECSET 2026`) for tear-free rendering

## Usage

```bash
# Run with active Omarchy theme colors (default)
tux-landscape-screensaver

# Run with original video warm cream & ink palette
tux-landscape-screensaver --theme video

# Run with pure black OLED dark palette
tux-landscape-screensaver --theme dark

# Landscape only (hide the hiking Tux penguin)
tux-landscape-screensaver --no-tux

# Adjust frame rate and scroll speed
tux-landscape-screensaver --fps 20 --speed 1.0
```

## Build & Install

```bash
make
make install
```

## Omarchy Screensaver Manager Integration

Registered in `screensaver-manager`:
- `custom:tux-ascii-landscape` — **Tux ASCII Landscape** (matches active Omarchy theme)
- `custom:tux-ascii-landscape-video` — **Tux ASCII Landscape (Video)** (original cream/ink palette)

```bash
# Test fullscreen launch immediately
screensaver-manager launch

# Open live preview window
screensaver-manager preview custom:tux-ascii-landscape

# Switch between Omarchy theme match and original Video look
screensaver-manager select custom:tux-ascii-landscape
screensaver-manager select custom:tux-ascii-landscape-video
```
