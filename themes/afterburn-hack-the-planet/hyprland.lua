-- Afterburn Hack the Planet: orange, violet and light-orange gradient on the focused window, plus a soft orange glow.
-- Local Afterburn edition (2026-12-12, Claude Code, asked by kingof9x). The afterburn command rewrites the
-- applied copy of this file (glow template in the active theme's colours, plus the settings block).
local active_border_color = { colors = { "rgba(ff7a1aee)", "rgba(b44bffee)", "rgba(ffb070ee)" }, angle = 45 }
local inactive_border_color = "rgba(2a1d38aa)"

hl.config({
  general = {
    col = {
      active_border = active_border_color,
      inactive_border = inactive_border_color,
    },
  },

  group = {
    col = {
      border_active = active_border_color,
      border_inactive = inactive_border_color,
    },
  },

  decoration = {
    shadow = {
      enabled = true,
      range = 18,
      render_power = 3,
      color = "rgba(ff7a1a55)",
      color_inactive = "rgba(00000066)",
    },
  },
})
