import QtQuick
import Quickshell.Io
import "Model.js" as Model

// Runs every network change the plugin makes, one at a time and in order,
// on a single Process, each to completion. State lives in
// Model.queue*; a target ("wifi", "ethernet") with a change queued or
// running refuses another until it finishes. Each result is logged to the
// shell's journal and handed to the requester's callback.
Item {
  id: root

  property var queue: Model.queueEmpty()
  readonly property var busyTargets: Model.queueBusyTargets(queue)
  // id -> function(exitCode, output); dropped once called.
  property var callbacks: ({})
  property real startedAt: 0

  function isBusy(target) { return root.busyTargets.indexOf(target) !== -1 }

  // Returns the item id, or 0 when a target is already busy.
  function enqueue(targets, kind, label, command, onDone) {
    var r = Model.queueEnqueue(root.queue, { targets: targets, kind: kind, label: label, command: command })
    if (r.id === 0) {
      console.warn("simulnetdevice: refused " + kind + " (" + label + "): " + targets.join("+") + " busy")
      return 0
    }
    var next = Object.assign({}, root.callbacks)
    next[r.id] = onDone
    root.callbacks = next
    root.queue = r.state
    Qt.callLater(root.startNext)
    return r.id
  }

  function startNext() {
    if (proc.running || root.queue.current) return
    var next = Model.queueNext(root.queue)
    if (!next.current) return
    root.queue = next
    root.startedAt = Date.now()
    console.info("simulnetdevice: start " + next.current.kind + " (" + next.current.label + ")")
    proc.command = next.current.command
    proc.launch()
  }

  CommandProcess {
    id: proc
    stdout: StdioCollector { id: procOut; waitForEnd: true }
    onSettled: function(exitCode) {
      var item = root.queue.current
      if (!item) return
      var output = String(procOut.text || "")
      var ms = Date.now() - root.startedAt
      var line = "simulnetdevice: " + item.kind + " (" + item.label + ") exit " + exitCode + " in " + ms + " ms"
      if (exitCode === 0) console.info(line)
      else console.warn(line + ": " + Model.summarizeOutput(output))

      var callback = root.callbacks[item.id]
      var remaining = Object.assign({}, root.callbacks)
      delete remaining[item.id]
      root.callbacks = remaining
      root.queue = Model.queueFinish(root.queue, item.id)
      try {
        if (typeof callback === "function") callback(exitCode, output)
      } catch (error) {
        console.warn("simulnetdevice: change callback failed")
      } finally {
        Qt.callLater(root.startNext)
      }
    }
  }
}
