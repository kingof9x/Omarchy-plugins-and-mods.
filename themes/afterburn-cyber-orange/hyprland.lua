-- Afterburn Cyber Orange: three-stop ember gradient on the focused window, plus a soft orange glow.
-- Local variant of the Cyber edition, recoloured to orange.
local active_border_color = { colors = { "rgba(f59145ee)", "rgba(ff5a1fee)", "rgba(ffc48aee)" }, angle = 45 }
local inactive_border_color = "rgba(2b2a28aa)"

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
      range = 14,
      render_power = 3,
      color = "rgba(f5914555)",
      color_inactive = "rgba(00000066)",
    },
  },
})
