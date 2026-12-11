-- LED processor software running under Wine/Bottles.
-- Each bottle sets SteamAppId, so its windows get class steam_app_<id>.
--
-- Don't float/center/move NovaLCT's real windows here: moving a Wine window
-- after it maps made clicks fall through to the desktop.

-- Float our own way, so Omarchy's floating-workspace mode leaves these windows
-- at the size Wine gives them (its 1100x760 resize left NovaLCT half black).
-- Floating alone doesn't move or resize them.
o.window({ class = "^steam_app_(novalct|tessera)$" }, { float = true })

-- NovaLCT background helpers are hidden windows on Windows; park them on a
-- special workspace so they don't cover the desktop or fill the dock.
-- (Don't match an empty title: the main window maps with one briefly.)
-- They must never take focus or honour activation: a helper asking to be
-- activated pulls the special workspace open over the desktop, and then
-- clicks land on it instead of NovaLCT.
o.window({
  class = "^steam_app_novalct$",
  title = "^(MarsServerProvider|MonitorDaemon|监控终端|CustomToolTip|[0-9A-F-]{36})$",
}, {
  workspace = "special:led-helpers silent",
  no_focus = true,
  no_initial_focus = true,
  focus_on_activate = false,
})
