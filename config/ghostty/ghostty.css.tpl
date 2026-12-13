/* Ghostty window chrome in the current Omarchy theme's colours (kingof9x, 2026-12-09).
 * Rendered by omarchy-theme-set-templates into ~/.local/state/omarchy/current/theme/ghostty.css
 * and loaded by `gtk-custom-css` in ~/.config/ghostty/config. */

@define-color omarchy_accent {{ accent }};
@define-color omarchy_bg {{ background }};
@define-color omarchy_fg {{ foreground }};
@define-color omarchy_glow {{ bright_blue }};

/* The progress bar Claude Code (and others, OSC 9;4) shows while working:
 * thicker, rounded, inset from the window edges so it floats, and in the accent. */
progressbar.osd {
  margin: 8px 16px 0 16px;
}
progressbar.osd > trough {
  min-height: 7px;
  border-radius: 99px;
  background-color: alpha(@omarchy_bg, 0.55);
  box-shadow: 0 0 0 1px alpha(@omarchy_accent, 0.25);
}
progressbar.osd > trough > progress {
  min-height: 7px;
  border-radius: 99px;
  background-color: @omarchy_accent;
  box-shadow: 0 0 10px 1px alpha(@omarchy_glow, 0.7);
}
progressbar.osd.error > trough > progress {
  background-color: {{ red }};
}
progressbar.osd.paused > trough > progress {
  background-color: {{ yellow }};
}

/* The title bar (window-decoration = client): the window title, which Claude Code sets to
 * the session name, large and bold in the accent. */
headerbar {
  background: @omarchy_bg;
  box-shadow: none;
  border-bottom: 2px solid alpha(@omarchy_accent, 0.6);
  min-height: 46px;
}
headerbar .title {
  font-family: monospace;
  font-size: 18pt;
  font-weight: 800;
  color: @omarchy_accent;
}
headerbar button {
  color: alpha(@omarchy_fg, 0.6);
}
