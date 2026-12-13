import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// 2026-12-11, Claude Code session, asked by kingof9x: VJ mode for the lock.
// Why: kingof9x is a VJ and must leave visuals running on displays 2-4 while
// the laptop is locked. Hyprland draws only lock surfaces while locked, so on
// an external display (when the Display panel's "Keep on while locked" toggle,
// ~/.local/state/omarchy/toggles/lock-keep-external, is on) the lock surface
// shows a live copy of the fullscreen window on that display's active
// workspace. Nothing else is shown: no other window, no notification, and
// black when no window there is fullscreen.
//
// The session stays locked: this is still a lock surface, so the compositor
// gives all input to it. Touch and clicks here do nothing. Keys typed while
// this surface has the keyboard go to the password field on the built-in
// display (as hidden dots there), so the user can always unlock.
Item {
  id: vj

  property string screenName: ""
  property string passwordText: ""
  property bool inputEnabled: false

  signal passwordTextEdited(string password)
  signal submitPassword(string password)
  signal wakeRequested()

  // The fullscreen window on this display's active workspace, if any.
  readonly property var source: {
    var list = Hyprland.toplevels.values
    for (var i = 0; i < list.length; i++) {
      var t = list[i]
      var ipc = t.lastIpcObject || {}
      if (!t.wayland || !t.monitor || t.monitor.name !== vj.screenName) continue
      var active = t.monitor.activeWorkspace
      if (!active || !t.workspace || t.workspace.id !== active.id) continue
      if (Number(ipc.fullscreen || 0) > 0) return t.wayland
    }
    return null
  }

  // lastIpcObject (and so the fullscreen state) only updates on a refresh.
  Timer {
    interval: 2000
    repeat: true
    running: vj.visible
    triggeredOnStart: true
    onTriggered: Hyprland.refreshToplevels()
  }

  Rectangle {
    anchors.fill: parent
    color: "#000000"
  }

  ScreencopyView {
    anchors.fill: parent
    captureSource: vj.source
    live: true
    paintCursor: false
    visible: vj.source !== null && hasContent
  }

  // No cursor over the visuals; buttons are not taken.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.NoButton
    hoverEnabled: true
    cursorShape: Qt.BlankCursor
  }

  focus: visible
  Keys.onPressed: function(event) {
    event.accepted = true
    if (!vj.inputEnabled) return
    vj.wakeRequested()
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      var submitted = vj.passwordText
      vj.passwordTextEdited("")
      if (submitted.length > 0) vj.submitPassword(submitted)
    } else if (event.key === Qt.Key_Backspace) {
      vj.passwordTextEdited(vj.passwordText.slice(0, -1))
    } else if (event.key === Qt.Key_Escape || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_U)) {
      vj.passwordTextEdited("")
    } else if (event.text.length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
      var c = event.text.charCodeAt(0)
      if (c >= 32 && c !== 127) vj.passwordTextEdited(vj.passwordText + event.text)
    }
  }
}
