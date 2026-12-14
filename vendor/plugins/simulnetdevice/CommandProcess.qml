import QtQuick
import Quickshell.Io

// Completes each launch once, including executables that fail to start.
Process {
  id: root

  property bool completionPending: false
  property int requestGeneration: 0
  signal settled(int exitCode)

  function finish(code) {
    if (!completionPending) return
    completionPending = false
    settled(code)
  }

  function launch() {
    if (running || completionPending) return false
    completionPending = true
    requestGeneration++
    if (command.length === 0) { Qt.callLater(function() { root.finish(127) }); return true }
    running = true
    return true
  }

  property Connections lifecycle: Connections {
    target: root
    function onExited(exitCode, exitStatus) { root.finish(exitCode) }
    function onRunningChanged() {
      if (root.running || !root.completionPending) return
      var generation = root.requestGeneration
      Qt.callLater(function() {
        if (!root.running && root.completionPending && generation === root.requestGeneration) root.finish(127)
      })
    }
  }
}
