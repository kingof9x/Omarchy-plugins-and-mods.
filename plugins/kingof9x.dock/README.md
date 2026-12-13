# My Dock (GPD, not in use)

<!-- 2026-12-12, Claude Code session, asked by kingof9x: kept because it holds the dock's touch scrolling. -->

**Kind:** clone of Omarchy's `omarchy.dock` (made 2026-12-11 on the GPD). **Not in use:** a cloned dock gets no
pinned list and no app library from the shell, so it lost its pinned apps and theme icons, and the GPD went back to
the built-in dock the same day. The Pixelbook Go's clone, which works around this, is in
[hardware/pixelbook-go/plugins/kingof9x.dock](../../hardware/pixelbook-go/plugins/kingof9x.dock/).

Kept for one change: **touch scrolling in the app grid** (`AppGrid.qml`, the far-left dock button): drag a finger to
scroll the app list. To use it, port that change to a working dock (for example the Pixelbook's clone). Do not
enable this folder as it is. **Hardware-specific:** no.
