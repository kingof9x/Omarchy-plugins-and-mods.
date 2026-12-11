# HDMI Capture

**Kind:** own app. It has its own repo: **<https://github.com/kingof9x/omarchy-capture-card>**.

A C++ / Qt Quick app that shows a USB HDMI capture card in a floating window, with full screen, recording and a
"Stats for nerds" sidebar. Only the desktop glue for it is here:

- `60-hdmi-capture-icon`: theme-set hook; redraws the app icon in the new theme's colours. Goes in
  `~/.config/omarchy/hooks/theme-set.d/`.
- [config/hyprland/looknfeel.lua](../../config/hyprland/looknfeel.lua): the window floats and is centred.
- [config/hyprland/bindings.lua](../../config/hyprland/bindings.lua): **Super+Esc** leaves full screen in HDMI Capture,
  and opens the System menu everywhere else.

**Update risk:** check `omarchy menu keybindings --print | grep -i escape` still shows one Super+Esc.
