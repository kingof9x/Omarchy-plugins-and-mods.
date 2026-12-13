import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "Model.js" as Model

// 2026-12-11, Claude Code session, asked by kingof9x: the Omarchy Dropbox
// plugin's service, changed for Google Drive with google-drive-ocamlfuse.
// "Running" means Drive is mounted at mountPath. Pause unmounts it and leaves a
// paused flag so the shell does not mount it again at the next start.
Item {
  id: root

  property var settings: ({})
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")

  property bool installed: false
  property bool running: false
  property bool authenticated: false

  // Optimistic sync state so the UI reacts the instant you click, rather than
  // waiting for dropboxd to actually settle. _desired is -1 while we just
  // follow the real state, or 0/1 while a pause/resume is still catching up.
  property int _desired: -1
  readonly property bool active: _desired === -1 ? running : (_desired === 1)
  property bool panelOpen: false
  // google-drive-ocamlfuse reads and writes on demand: there is no sync queue.
  readonly property bool syncing: false
  property int syncFileTotal: 0
  readonly property var syncDetails: Model.syncDetails(statusText)
  readonly property real syncProgress: syncFileTotal > 0 ? Math.max(0, Math.min(1, 1 - syncDetails.remaining / syncFileTotal)) : 0
  property bool _fullRefreshPending: false
  property bool refreshing: false
  // statusText answers the IPC status() call, so it stays English.
  property string statusText: "Checking…"  // i18n: ignore
  property string accountPath: ""
  property string plan: ""
  property double usedBytes: 0
  property double quotaBytes: 0
  property double usagePercent: 0
  property bool quotaKnown: false
  property var files: []
  property string actionStatus: ""
  property string lastError: ""

  readonly property int refreshIntervalSec: intSetting("refreshIntervalSec", 60, 10, 3600)
  readonly property bool busy: statusProcess.running || loginProcess.running || controlProcess.running
  readonly property string helperPath: String(Qt.resolvedUrl("status.py")).replace(/^file:\/\//, "")
  readonly property string home: Quickshell.env("HOME")
  readonly property string mountPath: {
    var path = String(setting("mountPath", "~/GoogleDrive") || "~/GoogleDrive")
    return path.indexOf("~") === 0 ? home + path.substring(1) : path
  }
  readonly property bool autoMount: setting("autoMount", true) !== false
  readonly property string pausedFlag: home + "/.local/state/kingof9x.google-drive/paused"
  property bool paused: false
  property bool _autoMountTried: false

  property string _statusOutput: ""
  property string _statusError: ""
  property string _loginOutput: ""
  property string _loginError: ""
  property bool _loginUrlOpened: false
  property string _controlOutput: ""
  property string _controlError: ""

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function intSetting(name, fallback, min, max) {
    var n = parseInt(String(setting(name, fallback)), 10)
    if (!isFinite(n)) n = fallback
    if (n < min) n = min
    if (n > max) n = max
    return n
  }

  function refresh(statusOnly) {
    if (statusProcess.running) {
      if (statusOnly !== true) _fullRefreshPending = true
      return
    }
    if (statusOnly !== true) _fullRefreshPending = false
    _statusOutput = ""
    _statusError = ""
    refreshing = true
    statusProcess.command = statusOnly === true ? ["python3", helperPath, mountPath, "25", "--status-only"] : ["python3", helperPath, mountPath, "25"]
    statusProcess.running = true
  }

  function applyStatus(raw) {
    var parsed = Model.parseStatus(raw)
    if (!parsed.ok) {
      lastError = "Could not read the Google Drive status"
      return
    }
    installed = parsed.installed === true
    running = parsed.running === true
    authenticated = parsed.authenticated === true
    paused = parsed.paused === true
    // Reality caught up to the pending pause/resume — stop overriding.
    if (_desired !== -1 && running === (_desired === 1)) _desired = -1
    statusText = String(parsed.statusText || (installed ? "Stopped" : "Not installed"))
    if (syncing) syncFileTotal = Math.max(syncFileTotal, syncDetails.remaining)
    else syncFileTotal = 0
    accountPath = String(parsed.accountPath || "")
    plan = String(parsed.plan || "")
    if (parsed.statusOnly !== true) {
      usedBytes = Number(parsed.usedBytes || 0)
      quotaBytes = Number(parsed.quotaBytes || 0)
      usagePercent = Number(parsed.usagePercent || 0)
      quotaKnown = parsed.quotaKnown === true
      files = parsed.files || []
    }
    lastError = ""
    // Mount once at shell start when signed in, not paused and not mounted.
    if (!_autoMountTried && parsed.statusOnly !== true) {
      _autoMountTried = true
      if (autoMount && authenticated && !running && !paused) resume()
    }
  }

  function elideStatus(text) {
    var value = String(text || "").replace(/\s+/g, " ").trim()
    return value.length > 140 ? value.substring(0, 137) + "…" : value
  }

  function login() {
    if (!installed || loginProcess.running) return
    _loginOutput = ""
    _loginError = ""
    _loginUrlOpened = false
    actionStatus = "Opening the Google sign-in page…"
    // The first mount asks for sign-in: google-drive-ocamlfuse opens the browser
    // (and prints the URL, which openAuthUrlFrom also catches), then mounts.
    loginProcess.command = ["bash", "-c", 'mkdir -p "$1" && rm -f "$2" && exec google-drive-ocamlfuse "$1"', "gdrive-login", mountPath, pausedFlag]
    loginProcess.running = true
  }

  function pause() {
    runControl(["bash", "-c", 'mkdir -p "$(dirname "$2")" && touch "$2" && { fusermount3 -u "$1" 2>/dev/null || fusermount -u "$1"; }', "gdrive-pause", mountPath, pausedFlag], 0)
  }

  function resume() {
    runControl(["bash", "-c", 'rm -f "$2"; mkdir -p "$1" && exec google-drive-ocamlfuse "$1"', "gdrive-mount", mountPath, pausedFlag], 1)
  }

  function toggleRunning() {
    if (active) pause()
    else resume()
  }

  function runControl(command, desired) {
    // No progress status here — the greyed icon and hero phrase already convey
    // the pause/resume; only surface a message if the command fails.
    if (!installed || !authenticated || controlProcess.running) return
    _desired = desired
    _controlOutput = ""
    _controlError = ""
    controlProcess.command = command
    controlProcess.running = true
  }

  function openFile(file) {
    if (!file || !file.path) return
    // Files opens a file's folder with the file selected.
    Quickshell.execDetached(["uwsm-app", "--", "folio", String(file.path)])
  }

  function fileUri(path) {
    var parts = String(path || "").split("/")
    for (var i = 0; i < parts.length; i++) parts[i] = encodeURIComponent(parts[i])
    return "file://" + parts.join("/")
  }

  function openAuthUrlFrom(text) {
    if (_loginUrlOpened) return true
    var match = String(text || "").match(/https?:\/\/\S+/)
    if (match && match[0]) {
      _loginUrlOpened = true
      Qt.openUrlExternally(match[0])
      actionStatus = "Opened the Google sign-in page in your browser"
      actionStatusTimer.restart()
      return true
    }
    return false
  }

  function handleLoginOutput(data, isError) {
    var text = String(data || "")
    if (isError) _loginError += text + "\n"
    else _loginOutput += text + "\n"
    openAuthUrlFrom(text)
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.panelOpen && root.authenticated && root.active
    onTriggered: root.refresh(true)
  }

  Timer {
    id: refreshTimer
    interval: root.refreshIntervalSec * 1000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Timer {
    // After a fresh boot the startup poll usually lands before the mount has
    // finished its respawn dance, which left the icon stale until the next
    // periodic refresh. Poll quickly until the daemon shows up, or give up
    // after ~30 seconds.
    id: startupRamp
    property int ticks: 0
    interval: 2000
    repeat: true
    running: true
    onTriggered: {
      ticks += 1
      if (root.running || ticks >= 15) startupRamp.running = false
      else root.refresh()
    }
  }

  Timer {
    id: delayedRefresh
    interval: 1000
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    id: actionStatusTimer
    interval: 2200
    repeat: false
    onTriggered: root.actionStatus = ""
  }

  Timer {
    // dropboxd takes a few (variable) seconds to settle after stop/start, so
    // re-poll a handful of times to reflect the new state without waiting for
    // the next periodic refresh.
    id: settleTimer
    property int ticks: 0
    interval: 1500
    repeat: true
    running: false
    onTriggered: {
      settleTimer.ticks += 1
      root.refresh()
      if (settleTimer.ticks >= 4) {
        settleTimer.ticks = 0
        settleTimer.running = false
        root._desired = -1
      }
    }
  }

  Process {
    id: statusProcess
    running: false
    command: []
    stdout: StdioCollector { id: statusStdout; waitForEnd: true; onStreamFinished: root._statusOutput = text }
    stderr: StdioCollector { id: statusStderr; waitForEnd: true; onStreamFinished: root._statusError = text }
    onExited: function(exitCode) {
      root.refreshing = false
      var stdout = String(statusStdout.text || root._statusOutput || "")
      var stderr = String(statusStderr.text || root._statusError || "")
      if (exitCode === 0) root.applyStatus(stdout)
      else root.lastError = root.elideStatus(stderr || stdout || "Could not read the Google Drive status")
      if (root._fullRefreshPending) root.refresh()
    }
  }

  Process {
    id: loginProcess
    running: false
    command: []
    stdout: SplitParser { onRead: function(data) { root.handleLoginOutput(data, false) } }
    stderr: SplitParser { onRead: function(data) { root.handleLoginOutput(data, true) } }
    onExited: function(exitCode) {
      var combined = String(root._loginOutput || "") + "\n" + String(root._loginError || "")
      var opened = root.openAuthUrlFrom(combined)
      if (exitCode !== 0 && !opened) {
        root.lastError = root.elideStatus(combined || "Google sign-in failed")
        root.actionStatus = root.lastError
      } else if (!opened) {
        root.actionStatus = ""
        root.lastError = ""
      }
      delayedRefresh.restart()
    }
  }

  Process {
    id: controlProcess
    running: false
    command: []
    stdout: StdioCollector { id: controlStdout; waitForEnd: true; onStreamFinished: root._controlOutput = text }
    stderr: StdioCollector { id: controlStderr; waitForEnd: true; onStreamFinished: root._controlError = text }
    onExited: function(exitCode) {
      var stdout = String(controlStdout.text || root._controlOutput || "")
      var stderr = String(controlStderr.text || root._controlError || "")
      if (exitCode !== 0) {
        root._desired = -1
        root.lastError = root.elideStatus(stderr || stdout || "The google-drive-ocamlfuse command failed")
        root.actionStatus = root.lastError
      } else {
        root.lastError = ""
        root.actionStatus = ""
      }
      settleTimer.ticks = 0
      settleTimer.restart()
      delayedRefresh.restart()
    }
  }
}
