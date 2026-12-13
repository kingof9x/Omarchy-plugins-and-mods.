// Claude Terminal Touch: the Omarchy side of claude-terminal-touch.
//
// 2026-12-11, Claude Code session, asked by kingof9x: claude-terminal-touch
// must be listed as a plugin and be quick to turn off. Its work happens in Claude
// Code hooks (the Claude Code plugin in ~/Work/claude-terminal-touch), which
// Omarchy cannot hold. This plugin is the switch: touch.py reads shell.json and
// shows touch cards only while this plugin is enabled there
// (omarchy plugin enable|disable kingof9x.claude-touch, or the Plugin Manager).
//
//   omarchy-shell claude-touch status   -> "on" while this plugin is loaded
import QtQuick
import Quickshell.Io

Item {
  id: root

  property var shell: null
  property var manifest: null

  IpcHandler {
    target: "claude-touch"
    function status(): string { return "on" }
  }
}
