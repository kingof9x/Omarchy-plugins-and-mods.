import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Commons
import "TouchTools.js" as T

Item {
  id: root

  property var shell: null
  property var manifest: null

  // 2026-12-11, Claude Code session, asked by kingof9x: renamed from
  // kingof9x.tomb-stone to kingof9x.touch-tools, because the plugin is now
  // kingof9x's own. Its state folder is now ~/.local/state/kingof9x.touch-tools.
  readonly property string pluginId: manifest && manifest.id ? String(manifest.id) : "kingof9x.touch-tools"

  readonly property var pluginEntry: T.pluginEntry(effectiveShell, pluginId)
  readonly property string detector: T.configStr(pluginEntry, "detector", "auto")
  readonly property int sensorPollSeconds: T.configInt(pluginEntry, "pollSeconds", 1)
  readonly property bool autoRotate: T.configBool(pluginEntry, "autoRotate", true)
  property bool autoRotateEnabled: autoRotate
  readonly property bool landscapeOnly: T.configBool(pluginEntry, "landscapeOnly", false)
  readonly property string output: T.configStr(pluginEntry, "output", "eDP-1")
  readonly property string tabletModeOverride: T.configStr(pluginEntry, "tabletModeOverride", "auto")
  readonly property string incliRawPath: T.configStr(pluginEntry, "incliRawPath", "/sys/bus/iio/devices/iio:device0/in_incli_x_raw")
  readonly property string accelYRawPath: T.configStr(pluginEntry, "accelYRawPath", "/sys/bus/iio/devices/iio:device3/in_accel_y_raw")
  readonly property string accelZRawPath: T.configStr(pluginEntry, "accelZRawPath", "/sys/bus/iio/devices/iio:device3/in_accel_z_raw")
  readonly property string accelXRawPath: T.configStr(pluginEntry, "accelXRawPath", "/sys/bus/iio/devices/iio:device3/in_accel_x_raw")
  property string resolvedIncliPath: ""
  property string resolvedAccelXPath: ""
  property string resolvedAccelYPath: ""
  property string resolvedAccelZPath: ""
  readonly property string effectiveIncliPath: resolvedIncliPath !== "" ? resolvedIncliPath : incliRawPath
  readonly property string effectiveAccelXPath: resolvedAccelXPath !== "" ? resolvedAccelXPath : accelXRawPath
  readonly property string effectiveAccelYPath: resolvedAccelYPath !== "" ? resolvedAccelYPath : accelYRawPath
  readonly property string effectiveAccelZPath: resolvedAccelZPath !== "" ? resolvedAccelZPath : accelZRawPath
  readonly property int tabletEnterMG: T.configInt(pluginEntry, "tabletEnterMG", 350)
  readonly property int tabletExitMG: T.configInt(pluginEntry, "tabletExitMG", -250)
  readonly property int tabletExitAZ: T.configInt(pluginEntry, "tabletExitAZ", -550)
  readonly property var buttons: T.configList(pluginEntry, "buttons", ["voice", "launcher", "workspaces", "rotate", "layout", "tablet", "lock", "battery"])

  readonly property string homeDir: Quickshell.env("HOME") || "~"
  readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || ""
  readonly property string rotationFile: homeDir + "/.config/hypr/tombstone-devices.lua"
  readonly property string voxtypeStateFile: runtimeDir + "/voxtype/state"

  // Helper for secure rotation file writing - argv-based, validated, atomic nofollow replace
  readonly property string helperRotation: {
    var u = Qt.resolvedUrl("./helpers/rotate.sh")
    var s = String(u)
    if (s.indexOf("file://") === 0) s = s.slice(7)
    return s
  }

  FileView {
    id: shellConfigFile
    path: homeDir + "/.config/omarchy/shell.json"
    watchChanges: true
    printErrors: false
  }
  property var fileConfig: {
    try { var t = shellConfigFile.text(); return t ? JSON.parse(t) : null } catch(e) { return null }
  }
  readonly property var effectiveShell: shell && shell.shellConfig ? shell : (fileConfig ? { shellConfig: fileConfig } : null)

  property bool sensorTablet: false
  property bool tabletMode: false
  property string detectorUsed: "off"
  property real hingeDeg: -1
  property int accelX: 0
  property int accelY: 0
  property int accelZ: 0
  property int exitStreak: 0
  property int enterStreak: 0
  property int rotStreak: 0
  property real lastAzimuth: -1
  property string orientation: "normal"
  property int rotateDirection: T.configInt(pluginEntry, "rotateDirection", -1)
  property bool rotationLocked: false
  property string runtimeOverride: ""
  property bool iioSucceeding: false
  property bool iioStartTried: false
  property int screenTransform: 0
  property int pendingTransform: -1
  property bool dockLocked: false
  // Shown or hidden from the bar widget and the dock's Hide button.
  property bool dockShown: false
  function toggleDock() { root.dockShown = !root.dockShown }
  function hideDock() { root.dockShown = false }

  // 2026-12-11, Claude Code session, asked by kingof9x: while the touch dock
  // is pinned (and shown), pin the Omarchy app dock too. Its visibility goes to
  // "always" and tiled windows get more gap on the dock's edge, so they are not
  // under it. helpers/dock-pin.sh does the work and puts both back on unpin.
  readonly property bool dockReserving: dockLocked && dockShown
  readonly property string appDockSide: {
    var c = effectiveShell ? effectiveShell.shellConfig : null
    var p = c && c.dock && c.dock.position ? String(c.dock.position) : "bottom"
    return ["top", "bottom", "left", "right"].indexOf(p) >= 0 ? p : "bottom"
  }
  // The space the stock dock fills from the screen edge (DockWindow.qml: gap + slotSize).
  readonly property int appDockBand: Style.spacing.xs + Math.round(36 * Style.fontScale) + Style.spacing.md * 2
  readonly property string helperDockPin: {
    var s = String(Qt.resolvedUrl("./helpers/dock-pin.sh"))
    return s.indexOf("file://") === 0 ? s.slice(7) : s
  }
  property string appDockPending: ""
  function syncAppDock(mode) {
    if (appDockProc.running) { root.appDockPending = mode; return }
    appDockProc.command = mode === "off"
      ? ["/usr/bin/bash", root.helperDockPin, "off"]
      : ["/usr/bin/bash", root.helperDockPin, mode, root.appDockSide, String(root.appDockBand)]
    appDockProc.running = true
  }
  onDockReservingChanged: {
    syncAppDock(dockReserving ? "on" : "off")
    if (dockReserving) applyTouchBar(); else clearTouchBar()
  }
  onAppDockSideChanged: if (dockReserving) syncAppDock("on")
  onAppDockBandChanged: if (dockReserving) syncAppDock("on")
  // Not pinned at start: undo a pin left over from before a shell restart.
  Component.onCompleted: syncAppDock("off")

  Process {
    id: appDockProc
    onExited: function(code, exitStatus) {
      if (code !== 0) console.log("touch-tools: dock-pin failed code " + code)
      var next = root.appDockPending
      root.appDockPending = ""
      if (next !== "") root.syncAppDock(next)
    }
  }

  // 2026-12-11, Claude Code session, asked by kingof9x: while the touch dock
  // is pinned (and shown), make the bar about 1.5 times bigger, so it is
  // easier to touch. The values go only into the running shell's style, on
  // top of ~/.config/omarchy/shell.toml; no file changes. Unpin re-reads
  // shell.toml, which puts the normal sizes back. A shell restart starts
  // unpinned, so it also gives the normal sizes. Sizes are at base-size 12,
  // as in shell.toml (normal: 26, 19, 23, 20, 32, 27).
  readonly property var touchBarValues: ({
    "bar.size-horizontal": "39",
    "bar.icon-size": "28",
    "bar.icon-canvas": "34",
    "bar.icon-font": "30",
    "bar.icon-slot": "48",
    "bar.status-slot": "40"
  })
  property bool touchBarApplied: false
  function applyTouchBar() {
    var values = Color.userShellValues || ({})
    var changed = false
    var next = ({})
    for (var k in values) next[k] = values[k]
    for (var t in root.touchBarValues) {
      if (next[t] !== root.touchBarValues[t]) changed = true
      next[t] = root.touchBarValues[t]
    }
    root.touchBarApplied = true
    if (!changed) return
    Color.userShellValues = next
    Color.mergeShell()
  }
  function clearTouchBar() {
    if (!root.touchBarApplied) return
    root.touchBarApplied = false
    Color.userShellFile.reload()
  }
  // A change to shell.toml (for example `omarchy display text size`) re-reads
  // the file and drops the bigger sizes; put them back while pinned.
  Connections {
    target: Color
    function onUserShellValuesChanged() { if (root.dockReserving) Qt.callLater(root.applyTouchBar) }
  }

  // A Hyprland reload puts the configured window gap back.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "configreloaded" && root.dockReserving) root.syncAppDock("reapply")
    }
  }

  property string voxtypeState: "stopped"
  property bool voxtypeInstalled: false
  property bool voiceBusy: false

  property int batteryPercent: -1
  property bool discharging: false

  property string workspaceLayout: "dwindle"
  readonly property bool isScrolling: workspaceLayout === "scrolling"

  readonly property bool sysfsInUse: root.detector !== "iio"

  function effectiveOverride() {
    return root.runtimeOverride !== "" ? root.runtimeOverride : root.tabletModeOverride
  }

  function applyState() {
    var ov = root.effectiveOverride()
    var v = ov === "on" ? true
      : ov === "off" ? false
      : root.sensorTablet
    if (v === root.tabletMode) return
    root.tabletMode = v
    console.log("touch-tools: tablet " + (v ? "on" : "off")
      + " (hinge " + Math.round(root.hingeDeg) + " deg, accelY " + root.accelY + ", "
      + root.detectorUsed + ")")
  }

  function toggleRotateLock() {
    // now locks dock visibility, not rotation (per request)
    root.dockLocked = !root.dockLocked
    root.notify("Touch Tools", root.dockLocked ? "Dock pinned" : "Dock unpinned", "")
  }

  function toggleAutoRotate() {
    root.autoRotateEnabled = !root.autoRotateEnabled
    root.rotStreak = 0
    if (root.autoRotateEnabled) {
      var t = root.accelTransform()
      if (t >= 0) root.applyTransform(t)
    }
  }

  function forceTablet(on) {
    root.runtimeOverride = on ? "on" : "off"
    root.applyState()
  }

  function sendKey(key) {
    keyProc.command = ["/usr/bin/wtype", "-k", key]
    keyProc.running = true
  }

  function closeActive() {
    closeProc.command = ["/usr/bin/hyprctl", "dispatch", "hl.dsp.window.close()"]
    closeProc.running = true
  }

  function foldedTablet() {
    var hingeEnter = root.hingeDeg > 160
    var hingeExit = root.hingeDeg < 145
    if (root.sensorTablet) {
      var wantExit = hingeExit
      root.exitStreak = wantExit ? root.exitStreak + 1 : 0
      return root.exitStreak < 3
    }
    root.exitStreak = 0
    var wantEnter = hingeEnter || root.accelY >= root.tabletEnterMG || root.accelZ <= -700
    root.enterStreak = wantEnter ? root.enterStreak + 1 : 0
    return root.enterStreak >= 2
  }

  function readSensors() {
    if (!root.sysfsInUse) return
    sensorProc.collected = ""
    if (root.resolvedAccelXPath === "") { if (!discoverProc.running) discoverProc.running = true; return }
    // GPD Pocket 4: accelerometer only (mxc4005); there is no hinge sensor.
    sensorProc.command = ["/usr/bin/cat", root.effectiveAccelXPath, root.effectiveAccelYPath, root.effectiveAccelZPath]
    sensorProc.running = true
  }

  function handleDiscover() {
    var lines = String(discoverProc.collected).split("\n")
    discoverProc.collected = ""
    for (var i = 0; i < lines.length; i++) {
      var line = String(lines[i]).trim()
      if (line.indexOf("incli=") === 0) {
        var p = line.slice(6)
        if (p) { root.resolvedIncliPath = p + "/in_incli_x_raw" }
      } else if (line.indexOf("accel=") === 0) {
        var q = line.slice(6)
        if (q) {
          root.resolvedAccelXPath = q + "/in_accel_x_raw"
          root.resolvedAccelYPath = q + "/in_accel_y_raw"
          root.resolvedAccelZPath = q + "/in_accel_z_raw"
        }
      }
    }
  }

  function handleSensorRead() {
    var nums = T.parseFloats(sensorProc.collected)
    sensorProc.collected = ""
    if (nums.length >= 3) {
      if (isFinite(nums[0])) root.accelX = Math.round(nums[0])
      if (isFinite(nums[1])) root.accelY = Math.round(nums[1])
      if (isFinite(nums[2])) root.accelZ = Math.round(nums[2])
      root.detectorUsed = "sysfs"
      if (root.autoRotateEnabled && root.pendingTransform < 0) {
        var target = root.accelTransform()
        if (target >= 0 && target !== root.screenTransform) {
          // Two readings in a row (about 2 s) before turning, so a wobble doesn't flip it.
          root.rotStreak = root.rotStreak + 1
          if (root.rotStreak >= 2) { root.rotStreak = 0; root.applyTransform(target) }
        } else {
          root.rotStreak = 0
        }
      }
    }
    root.applyState()
  }

  // GPD Pocket 4, checked by hand on 2026-12-09: in portrait with the hinge on
  // the right the sensor reads x = +900 (transform 2); hinge on the left,
  // x = -900 (transform 0); in the usual landscape y = -780 (transform 3).
  // The other two are those turned upside down. Nothing changes while the device
  // lies flat or the reading is near a diagonal.
  function accelTransform() {
    var ax = root.accelX, ay = root.accelY
    var big = Math.max(Math.abs(ax), Math.abs(ay))
    var small = Math.min(Math.abs(ax), Math.abs(ay))
    if (big < 400 || big < small * 1.6) return -1
    if (Math.abs(ax) > Math.abs(ay)) return ax > 0 ? 2 : 0
    return ay < 0 ? 3 : 1
  }

  function azimuthDeg() {
    if (Math.abs(root.accelX) < 25 && Math.abs(root.accelY) < 25) return -1
    var theta = Math.atan2(-root.accelX, -root.accelY) * 180 / Math.PI
    if (theta < 0) theta += 360
    return theta
  }

  function refreshVoxtypeState() {
    var s = String(voxtypeStateView.text() || "").trim()
    if (s.length > 0) root.voxtypeState = s
  }

  function probeIio() {
    if (root.detector === "sysfs") return
    if (!root.iioStartTried) {
      root.iioStartTried = true
      claimAccelProc.running = true
    }
    gdbusProc.collected = ""
    gdbusProc.command = [
      "/usr/bin/gdbus", "call", "--system", "--dest", "net.hadess.SensorProxy",
      "--object-path", "/net/hadess/SensorProxy",
      "--method", "org.freedesktop.DBus.Properties.GetAll", "net.hadess.SensorProxy"
    ]
    gdbusProc.running = true
  }

  function refreshWorkspaceLayout() {
    if (layoutQueryProc.running) return
    layoutQueryProc.collected = ""
    layoutQueryProc.command = ["/usr/bin/bash", "-c", "PATH=/usr/bin:/bin /usr/bin/hyprctl activeworkspace -j 2>/dev/null | /usr/bin/jq -r '.tiledLayout // \"dwindle\"' 2>/dev/null || echo dwindle"]
    layoutQueryProc.running = true
  }

  function toggleWorkspaceLayout() {
    if (layoutToggleProc.running) return
    layoutToggleProc.running = true
  }

  function sensorTick() {
    root.batteryPercent = T.batteryPercentage(UPower.displayDevice)
    root.discharging = T.isDischarging(UPower.displayDevice, UPower.onBattery, UPowerDeviceState.Discharging)
    root.readSensors()
    root.probeIio()
    root.refreshWorkspaceLayout()
  }

  function targetTransform() {
    if (!root.tabletMode) return 0
    if (!root.autoRotateEnabled) return root.screenTransform
    if (root.rotationLocked) return root.screenTransform
    var t
    if (root.sysfsInUse) {
      t = root.accelTransform()
      if (t < 0) return root.screenTransform
    } else {
      t = 0
      if (root.orientation === "bottom-up") t = 2
      else if (root.orientation === "right-up") t = 3
      else if (root.orientation === "left-up") t = 1
    }
    if (root.landscapeOnly && t !== 0 && t !== 2) t = 0
    return t
  }

  function applyTransform(t) {
    if (t === root.screenTransform || t < 0 || t > 3 || root.pendingTransform >= 0) return
    root.pendingTransform = t
    // helpers/rotate.sh turns the screen (Omarchy's monitor rotate, which saves it)
    // and the touchscreen together.
    rotProc.command = ["/usr/bin/bash", helperRotation, output, String(t)]
    rotProc.running = true
  }

  // Manual rotate button: Landscape (3) <-> Portrait with the hinge on the right
  // (2), the user's preferred portrait. Using it turns auto-rotate off,
  // so the screen stays where you put it.
  readonly property bool isPortrait: screenTransform === 0 || screenTransform === 2
  function toggleOrientation() {
    root.autoRotateEnabled = false
    root.rotStreak = 0
    root.applyTransform(root.isPortrait ? 3 : 2)
  }

  function toggleVoice() {
    if (root.voiceBusy) return
    if (!root.voxtypeInstalled) {
      root.notify("Touch Tools", "Voxtype is not installed", "Run: omarchy voxtype install")
      return
    }
    root.voiceBusy = true
    startDaemonProc.command = ["/usr/bin/systemctl", "--user", "start", "voxtype.service"]
    startDaemonProc.running = true
  }

  function launchMenu() {
    menuProc.command = ["/usr/share/omarchy/bin/omarchy-shell", "shell", "summon", "omarchy.menu"]
    menuProc.running = true
  }

  function nextWorkspace() {
    workspaceProc.command = ["/usr/bin/bash", "-c",
      "PATH=/usr/bin:/bin; ws=$(/usr/bin/hyprctl activeworkspace -j | /usr/bin/jq -r .id); " +
      "/usr/bin/hyprctl dispatch 'hl.dsp.focus({ workspace = '$((ws+1))' })' > /dev/null 2>&1"]
    workspaceProc.running = true
  }

  function prevWorkspace() {
    workspaceProc.command = ["/usr/bin/bash", "-c",
      "PATH=/usr/bin:/bin; ws=$(/usr/bin/hyprctl activeworkspace -j | /usr/bin/jq -r .id); ws=$((ws-1)); [ $ws -lt 1 ] && ws=1; " +
      "/usr/bin/hyprctl dispatch 'hl.dsp.focus({ workspace = '$ws' })' > /dev/null 2>&1"]
    workspaceProc.running = true
  }

  function notify(appName, summary, body) {
    notifyProc.command = ["/usr/bin/notify-send", "--app-name=" + appName, summary, body]
    notifyProc.running = true
  }

  function handleLayoutQuery() {
    var s = String(layoutQueryProc.collected || "").trim().toLowerCase()
    layoutQueryProc.collected = ""
    if (s === "scrolling" || s === "dwindle" || s === "master") {
      root.workspaceLayout = s
    }
  }

  Process {
    id: discoverProc
    property string collected: ""
    command: ["/usr/bin/bash", "-c", "PATH=/usr/bin:/bin; for d in /sys/bus/iio/devices/iio:device*; do n=$(/usr/bin/cat \"$d/name\" 2>/dev/null); case \"$n\" in incli_3d) echo \"incli=$d\";; *) [ -r \"$d/in_accel_x_raw\" ] && echo \"accel=$d\";; esac; done"]
    running: true
    stdout: SplitParser {
      onRead: function(data) { discoverProc.collected += data + "\n" }
    }
    onExited: function(code, exitStatus) { root.handleDiscover() }
  }

  Process {
    id: sensorProc
    property string collected: ""
    stdout: SplitParser {
      onRead: function(data) { sensorProc.collected += data + "\n" }
    }
    onExited: function(code, exitStatus) {
      if (code !== 0 && root.resolvedIncliPath === "") {
        if (!discoverProc.running) discoverProc.running = true
      }
      root.handleSensorRead()
    }
  }

  FileView {
    id: voxtypeStateView
    path: root.voxtypeStateFile
    watchChanges: true
    printErrors: false
    onFileChanged: root.refreshVoxtypeState()
  }

  Process {
    id: gdbusProc
    property string collected: ""
    stdout: SplitParser {
      onRead: function(data) { gdbusProc.collected += data + "\n" }
    }
    onExited: function(code, exitStatus) {
      var props = T.parseDBusGetAll(gdbusProc.collected)
      gdbusProc.collected = ""
      if (props && props.HasAccelerometer) {
        root.iioSucceeding = true
        var o = String(props.AccelerometerOrientation || "undefined")
        if (["normal", "right-up", "bottom-up", "left-up"].indexOf(o) >= 0) root.orientation = o
      } else {
        root.iioSucceeding = false
      }
      root.applyState()
    }
  }

  Process {
    id: claimAccelProc
    command: [
      "/usr/bin/gdbus", "call", "--system", "--dest", "net.hadess.SensorProxy",
      "--object-path", "/net/hadess/SensorProxy",
      "--method", "net.hadess.SensorProxy.ClaimAccelerometer"
    ]
  }

  Process {
    id: voxtypeCheck
    command: ["/usr/bin/sh", "-c", "PATH=/usr/bin:/bin; test -x /usr/bin/voxtype && echo yes || echo no"]
    running: true
    stdout: SplitParser {
      onRead: function(data) {
        if (String(data).trim() === "yes") root.voxtypeInstalled = true
      }
    }
  }

  Process {
    id: startDaemonProc
    onExited: function(code, exitStatus) {
      if (code !== 0) {
        root.voiceBusy = false
        root.notify("Touch Tools", "Voxtype daemon failed", "Run: voxtype setup --download")
        return
      }
      voiceDelayTimer.restart()
    }
  }

  Process {
    id: toggleProc
    onExited: function(code, exitStatus) {
      root.voiceBusy = false
      if (code !== 0) root.notify("Touch Tools", "Voxtype is not available", "Run: voxtype setup")
    }
  }

  Process {
    id: notifyProc
  }

  Process {
    id: menuProc
  }

  Process {
    id: workspaceProc
  }

  Process {
    id: rotProc
    onExited: function(code, exitStatus) {
      if (code === 0 && root.pendingTransform >= 0) root.screenTransform = root.pendingTransform
      else if (code !== 0) console.log("touch-tools: rotate failed code " + code)
      root.pendingTransform = -1
    }
  }

  // Start from the screen's real rotation.
  Process {
    id: transformQueryProc
    running: true
    command: ["/usr/bin/bash", "-c", "PATH=/usr/bin:/bin /usr/bin/hyprctl monitors -j | /usr/bin/jq -r --arg o \"$0\" '.[] | select(.name == $o) | .transform'", root.output]
    stdout: SplitParser {
      onRead: function(data) {
        var t = parseInt(String(data).trim())
        if (t >= 0 && t <= 3) root.screenTransform = t
      }
    }
  }

  Process {
    id: keyProc
  }

  Process {
    id: closeProc
  }

  Process {
    id: layoutQueryProc
    property string collected: ""
    stdout: SplitParser {
      onRead: function(data) { layoutQueryProc.collected += data + "\n" }
    }
    onExited: function(code, exitStatus) { root.handleLayoutQuery() }
  }

  Process {
    id: layoutToggleProc
    command: ["/usr/bin/omarchy-hyprland-workspace-layout-toggle"]
    onExited: function(code, exitStatus) {
      // script already sends a notification; just refresh state
      layoutRefreshTimer.restart()
    }
  }

  Timer {
    id: sensorTimer
    interval: root.sensorPollSeconds * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.sensorTick()
  }

  Timer {
    id: voiceDelayTimer
    interval: 600
    onTriggered: {
      toggleProc.command = ["/usr/bin/voxtype", "record", "toggle"]
      toggleProc.running = true
    }
  }

  Timer {
    id: layoutRefreshTimer
    interval: 400
    onTriggered: root.refreshWorkspaceLayout()
  }

  Connections {
    target: UPower
    function onOnBatteryChanged() {
      root.sensorTick()
    }
  }
}