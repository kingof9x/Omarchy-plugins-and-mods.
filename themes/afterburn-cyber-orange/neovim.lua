-- Afterburn Cyber Orange: tokyonight-night, retuned to an amber-phosphor CRT.
-- Keywords and functions take the acid accent, strings glow pale amber,
-- comments sit in a dim amber so the code reads like a terminal log.
return {
  {
    "folke/tokyonight.nvim",
    name = "tokyonight",
    priority = 1000,
    opts = {
      style = "night",
      transparent = false,
      on_colors = function(c)
        c.bg = "#0c0d0b"
        c.bg_dark = "#090a08"
        c.bg_highlight = "#181917"
        c.bg_visual = "#3d2614"
        c.fg = "#e8e4dc"
        c.comment = "#7a5e4a"
        c.blue = "#f59145"       -- keywords and functions: the cyber accent
        c.cyan = "#ffc48a"       -- types and builtins
        c.green = "#ffd2a6"      -- strings: pale amber
        c.orange = "#ffdc70"     -- constants and numbers
        c.magenta = "#c678dd"
        c.red = "#ff6467"
        c.yellow = "#f3ca3e"
      end,
      on_highlights = function(hl, c)
        hl.Comment = { fg = c.comment, italic = true }
        hl.CursorLine = { bg = "#131512" }
        hl.CursorLineNr = { fg = "#f59145", bold = true }
        hl.LineNr = { fg = "#2b2a28" }
        hl.Visual = { bg = "#3d2614" }
        hl.Search = { bg = "#ff7a1a", fg = "#0c0d0b" }
        hl.IncSearch = { bg = "#ffe5d8", fg = "#0c0d0b" }
        hl.Pmenu = { bg = "#090a08", fg = "#e8e4dc" }
        hl.PmenuSel = { bg = "#3d2614", fg = "#f59145" }
        hl.FloatBorder = { fg = "#f59145", bg = "#090a08" }
      end,
    },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "tokyonight-night",
    },
  },
}
