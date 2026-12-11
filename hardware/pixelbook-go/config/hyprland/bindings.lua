-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

-- Keyboard backlight follows screen brightness (Pixelbook Go).
-- Replaces Omarchy's defaults, which only change the screen.
for _, k in ipairs({ "XF86MonBrightnessUp", "XF86MonBrightnessDown", "SHIFT + XF86MonBrightnessUp",
  "SHIFT + XF86MonBrightnessDown", "ALT + XF86MonBrightnessUp", "ALT + XF86MonBrightnessDown" }) do
  hl.unbind(k)
end
local b = os.getenv("HOME") .. "/.local/bin/brightness-with-keyboard"
local opts = { locked = true, repeating = true }
o.bind("XF86MonBrightnessUp", "Brightness up", b .. " +5%", opts)
o.bind("XF86MonBrightnessDown", "Brightness down", b .. " 5%-", opts)
o.bind("SHIFT + XF86MonBrightnessUp", "Brightness maximum", b .. " 100%", opts)
o.bind("SHIFT + XF86MonBrightnessDown", "Brightness minimum", b .. " 1%", opts)
o.bind("ALT + XF86MonBrightnessUp", "Brightness up precise", b .. " +1%", opts)
o.bind("ALT + XF86MonBrightnessDown", "Brightness down precise", b .. " 1%-", opts)

-- Nautilus (Files): the refresh key (2nd top-row key) / F2 = forward is handled
-- inside Nautilus: ~/.local/share/nautilus-python/extensions/forward_key.py

-- Birdseye window overview: the Pixelbook Go's 4th top-row key (Overview, F4 position).
-- It sends XF86LaunchA; plain F4 covers an external keyboard.
o.bind("XF86LaunchA", "Birdseye window overview", "omarchy-shell shell toggle erasmus.birdseye")
o.bind("F4", "Birdseye window overview", "omarchy-shell shell toggle erasmus.birdseye")
hl.gesture({ fingers = 3, direction = "up",   action = function() hl.exec_cmd("omarchy-shell shell summon erasmus.birdseye '{}'") end })
hl.gesture({ fingers = 3, direction = "down", action = function() hl.exec_cmd("omarchy-shell shell hide erasmus.birdseye") end })

-- flea --default: begin. Written by `flea --default`; `flea --default off` removes the block whole.
hl.unbind("SUPER + SHIFT + F")
o.bind("SUPER + SHIFT + F", "File manager", { launch = 'flea --gui' })
hl.unbind("SUPER + ALT + SHIFT + F")
o.bind("SUPER + ALT + SHIFT + F", "File manager (cwd)", { launch = 'flea --gui "$(omarchy-cmd-terminal-cwd)"' })
-- flea --default: end.

-- flea --picker: begin. Written by `flea --picker`; `flea --picker off` removes the block whole.
o.window("com.thisisgm.flea.picker", { tag = "+floating-window" })
-- flea --picker: end.
