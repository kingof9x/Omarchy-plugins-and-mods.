-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- 60 Hz and no blur or animations while the power profile is power-saver.
o.launch_on_start("/home/kingof9x/.config/hypr/power-saver-look.py")

-- kitty cursor trail on mains power, off on battery (2026-12-19, Claude Code, asked by kingof9x).
o.launch_on_start("/home/kingof9x/.config/kitty/cursor-trail-power")
