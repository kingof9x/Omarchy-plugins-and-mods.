import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

// Bar icon + popup shell for SimulNetDevice. Wi-Fi and Ethernet each get
// their own self-contained section component (EthernetSection.qml,
// WifiSection.qml) that queries its own interface directly.
Panel {
  id: root
  moduleName: "simulnetdevice"
  ipcTarget: "simulnetdevice"
  manageIpc: false

  // Bar icon: the primary interface's icon when both are connected, else
  // whichever is connected, else Wi-Fi's icon.
  readonly property string icon: {
    if (ethernetSection.isConnected && wifiSection.isConnected) {
      return root.primary.iface === ethernetSection.iface ? ethernetSection.icon : wifiSection.icon
    }
    if (ethernetSection.isConnected) return ethernetSection.icon
    return wifiSection.icon
  }
  readonly property real iconOpacity: (ethernetSection.isConnected || wifiSection.isConnected) ? 1.0 : 0.5

  visible: ethernetSection.hasAdapter || wifiSection.hasAdapter
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // ---------- Keyboard cursor ----------
  // Both sections expose `navGroupIds`, `navGroupCount(id)`,
  // `navActivate(id, item)`, `navDelete(id, item)`. This is where
  // h/j/k/l/space/enter/x turn into index math over those groups.
  //
  // j/k move between groups within the current section, spilling into the
  // other section at the top/bottom edge while stacked (single column).
  // h/l move between items within a group, spilling into the other column
  // at the left/right edge while side by side. The conflict banner, when
  // shown, is a "banner" section above both: k from either section's top
  // group reaches it, and j from it returns to Wi-Fi.
  property bool cursorActive: false
  property string cursorSection: "wifi"  // "wifi" | "ethernet" | "banner"
  property int cursorGroup: 0
  property int cursorItem: 0
  // Id of the group the cursor is on. When a section's groups change
  // (rows added, removed, or reordered), the cursor follows this id rather
  // than staying on the same index.
  property string cursorGroupKey: ""
  onCursorActiveChanged: Qt.callLater(popupViewport.revealCursor)
  onCursorSectionChanged: Qt.callLater(popupViewport.revealCursor)
  onCursorGroupChanged: Qt.callLater(popupViewport.revealCursor)
  onCursorItemChanged: Qt.callLater(popupViewport.revealCursor)

  function sectionFor(name) { return name === "wifi" ? wifiSection : name === "banner" ? bannerNav : ethernetSection }

  // The conflict banner's buttons, in the same shape as a section.
  QtObject {
    id: bannerNav
    readonly property var navGroupIds: root.showConflictNotice ? ["banner"] : []
    readonly property var items: root.conflictCanDisable ? ["disable", "keep"] : ["keep"]
    readonly property string cursorId: root.cursorActive && root.cursorSection === "banner"
      && root.cursorItem >= 0 && root.cursorItem < items.length ? items[root.cursorItem] : ""
    function navGroupCount(id) { return id === "banner" ? items.length : 0 }
    function navActivate(id, item) {
      if (items[item] === "disable") root.disableNetworkWidget()
      else if (items[item] === "keep") root.dismissConflictNotice()
    }
    function navDelete(id, item) {}
  }

  // Clamps cursorGroup/cursorItem to the current section's group/item counts.
  function clampCursorToSection(name) {
    var ids = sectionFor(name).navGroupIds
    if (ids.length === 0) { root.cursorGroup = 0; root.cursorItem = 0; root.cursorGroupKey = ""; return }
    root.cursorGroup = Math.max(0, Math.min(root.cursorGroup, ids.length - 1))
    root.cursorGroupKey = ids[root.cursorGroup]
    var count = sectionFor(name).navGroupCount(ids[root.cursorGroup])
    root.cursorItem = Math.max(0, Math.min(root.cursorItem, Math.max(0, count - 1)))
  }

  // Re-finds the cursor's group by id after the section's groups change.
  // A group that disappeared leaves the cursor inactive.
  function followCursorGroup() {
    if (!root.cursorActive || root.cursorGroupKey === "") return
    var ids = sectionFor(root.cursorSection).navGroupIds
    var idx = ids.indexOf(root.cursorGroupKey)
    if (idx === root.cursorGroup) return
    if (idx >= 0) {
      root.cursorGroup = idx
      root.clampCursorToSection(root.cursorSection)
    } else {
      root.cursorActive = false
      if (root.cursorSection === "banner") {
        root.cursorSection = "wifi"
        root.cursorGroup = 0
        root.cursorItem = 0
        root.cursorGroupKey = ""
      }
    }
  }

  Connections {
    target: wifiSection
    function onNavGroupIdsChanged() { if (root.cursorSection === "wifi") root.followCursorGroup() }
  }
  Connections {
    target: ethernetSection
    function onNavGroupIdsChanged() { if (root.cursorSection === "ethernet") root.followCursorGroup() }
  }
  Connections {
    target: bannerNav
    function onNavGroupIdsChanged() { if (root.cursorSection === "banner") root.followCursorGroup() }
  }

  // Moves the cursor to a section's group, item 0.
  function jumpCursor(section, group) {
    root.cursorSection = section
    root.cursorGroup = group
    root.cursorItem = 0
    root.clampCursorToSection(section)
  }

  function moveCursor(dx, dy) {
    if (!root.cursorActive) {
      // First keypress (or first after the cursor's group vanished) shows
      // the cursor where it is instead of moving it.
      root.cursorActive = true
      root.clampCursorToSection(root.cursorSection)
      return
    }
    root.clampCursorToSection(root.cursorSection)
    var ids = sectionFor(root.cursorSection).navGroupIds
    if (ids.length === 0) return

    if (dy !== 0) {
      var nextGroup = root.cursorGroup + dy
      if (nextGroup < 0 || nextGroup >= ids.length) {
        if (dy < 0 && root.cursorSection !== "banner" && bannerNav.navGroupIds.length > 0
            && (panel.twoColumn || root.cursorSection === "wifi")) {
          root.jumpCursor("banner", 0)
          return
        }
        if (dy > 0 && root.cursorSection === "banner" && wifiSection.navGroupIds.length > 0) {
          root.jumpCursor("wifi", 0)
          return
        }
        if (!panel.twoColumn) {
          // Wi-Fi renders above Ethernet when stacked. Crossing sections
          // lands on the far edge group of the other section, item 0.
          if (dy > 0 && root.cursorSection === "wifi" && ethernetSection.navGroupIds.length > 0) {
            root.cursorSection = "ethernet"
            root.cursorGroup = 0
            root.cursorItem = 0
            root.clampCursorToSection(root.cursorSection)
            return
          }
          if (dy < 0 && root.cursorSection === "ethernet" && wifiSection.navGroupIds.length > 0) {
            root.cursorSection = "wifi"
            root.cursorGroup = wifiSection.navGroupIds.length - 1
            root.cursorItem = 0
            root.clampCursorToSection(root.cursorSection)
            return
          }
        }
        return // clamp: nothing further that way
      }
      root.cursorGroup = nextGroup
      root.cursorItem = 0
      root.clampCursorToSection(root.cursorSection)
      return
    }

    if (dx !== 0) {
      var count = sectionFor(root.cursorSection).navGroupCount(ids[root.cursorGroup])
      var nextItem = root.cursorItem + dx
      if (nextItem < 0 || nextItem >= count) {
        if (panel.twoColumn && root.cursorSection !== "banner") {
          // Wi-Fi is the left column, Ethernet the right. Crossing columns
          // lands on the same group id if the destination section has one,
          // else on the "hero" group.
          var fromId = ids[root.cursorGroup]
          var toSection = (dx > 0 && root.cursorSection === "wifi") ? "ethernet"
            : (dx < 0 && root.cursorSection === "ethernet") ? "wifi" : ""
          if (toSection !== "") {
            var newIds = sectionFor(toSection).navGroupIds
            var matchIdx = newIds.indexOf(fromId)
            root.cursorSection = toSection
            root.cursorGroup = matchIdx >= 0 ? matchIdx : Math.max(0, newIds.indexOf("hero"))
            var destCount = sectionFor(toSection).navGroupCount(newIds[root.cursorGroup])
            root.cursorItem = dx > 0 ? 0 : Math.max(0, destCount - 1)
            root.clampCursorToSection(root.cursorSection)
          }
        }
        return // clamp
      }
      root.cursorItem = nextItem
    }
  }

  function activateCursor() {
    if (!root.cursorActive) return
    root.clampCursorToSection(root.cursorSection)
    var ids = sectionFor(root.cursorSection).navGroupIds
    if (ids.length === 0) return
    sectionFor(root.cursorSection).navActivate(ids[root.cursorGroup], root.cursorItem)
  }

  function deleteCursor() {
    if (!root.cursorActive) return
    root.clampCursorToSection(root.cursorSection)
    var ids = sectionFor(root.cursorSection).navGroupIds
    if (ids.length === 0) return
    sectionFor(root.cursorSection).navDelete(ids[root.cursorGroup], root.cursorItem)
  }

  // Cursor resets to inactive/wifi/0/0 on close; refreshes the conflict
  // check on open.
  onOpenedChanged: {
    if (!root.opened) {
      root.cursorActive = false
      root.cursorSection = "wifi"
      root.cursorGroup = 0
      root.cursorItem = 0
      root.cursorGroupKey = ""
    } else {
      popupViewport.contentY = 0
      root.refreshConflictCheck()
      root.loadSettings()
      root.refreshRoutes()
    }
  }

  // ---------- Network changes ----------
  MutationQueue { id: mutations }

  // ---------- Default routes / primary ----------
  // Polled every 3s while open; while closed, every 15s and only when both
  // interfaces are connected.
  property var routes4: []
  property var routes6: []
  readonly property var primary: Model.primaryInterface(root.routes4, root.routes6,
    wifiSection.isConnected ? wifiSection.iface : "", ethernetSection.isConnected ? ethernetSection.iface : "")

  function refreshRoutes() {
    if (routeProc.running) return
    routeProc.command = Model.routeCommand()
    routeProc.launch()
  }

  CommandProcess {
    id: routeProc
    stdout: StdioCollector { id: routeStdout; waitForEnd: true }
    onSettled: function(exitCode) {
      var parsed = Model.acceptStatus(routeStdout.text, exitCode)
      if (!parsed) return
      root.routes4 = Model.parseDefaultRoutes(parsed.v4)
      root.routes6 = Model.parseDefaultRoutes(parsed.v6)
    }
  }

  Timer {
    interval: root.opened ? 3000 : 15000
    running: root.opened || (wifiSection.isConnected && ethernetSection.isConnected)
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refreshRoutes()
  }

  // Makes one section's interface the preferred default route (metric
  // Model.PRIMARY_METRIC on IPv4 and IPv6) and the other's secondary, as
  // one queued change covering both interfaces. automatic resets both to
  // -1 instead. The other profile is only re-activated if it's active.
  function changeRouteMetrics(sectionName, automatic) {
    var mine = sectionFor(sectionName)
    var other = sectionFor(sectionName === "wifi" ? "ethernet" : "wifi")
    if (!mine.hasProfile || mine.busy || other.busy) return
    var primaryTarget = { uuid: mine.uuid, iface: mine.iface }
    // Ethernet's profile may be a not-yet-active candidate; Wi-Fi only has
    // one while connected.
    var otherUuid = other.hasProfile ? other.uuid : ""
    var otherActive = sectionName === "wifi" ? other.profileActive : other.hasProfile
    var otherTarget = { uuid: otherUuid, iface: otherActive ? other.iface : "" }
    var label = sectionName === "wifi" ? "Wi-Fi" : "Ethernet"
    var command = automatic
      ? Model.routeMetricCommand(primaryTarget, otherTarget, Model.AUTO_METRIC, Model.AUTO_METRIC)
      : Model.routeMetricCommand(primaryTarget, otherTarget, Model.PRIMARY_METRIC, Model.SECONDARY_METRIC)
    var success = automatic ? "Route priority reset to automatic." : label + " is now preferred for default traffic."
    var id = mutations.enqueue(["wifi", "ethernet"], automatic ? "route-auto" : "route-primary", label, command, function(exitCode, output) {
      mine.showRouteOutcome(exitCode === 0 ? success : Model.mutationErrorText(exitCode, output), exitCode !== 0)
      root.refreshRoutes()
      wifiSection.refresh()
      ethernetSection.refresh()
    })
    if (id !== 0) mine.showRouteOutcome("", false)
  }

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property bool homeValid: Model.isValidHome(root.home)

  // ---------- Ping target settings ----------
  // Persisted to ~/.config/simulnetdevice/settings.json through
  // Model.STATE_IO_SCRIPT. Holds both sections' values; each can be edited
  // independently.
  property bool linkPingTargets: true
  property string wifiPingTarget: Model.DEFAULT_PING_TARGET
  property string ethernetPingTarget: Model.DEFAULT_PING_TARGET

  // Writes stay disabled until a load succeeds and decodes.
  property bool settingsLoaded: false
  property bool settingsSavePending: false
  property string settingsStateError: root.homeValid ? "" : Model.stateErrorText(3, "ping-target settings", "settings.json")
  // Bumped on every change; a read started before a change is discarded.
  property int settingsGeneration: 0
  // True from a change until a save of it succeeds.
  property bool settingsDirty: false

  // Called on startup and on each open. With unsaved changes (a failed
  // save), retries the save instead of reading.
  function loadSettings() {
    if (!root.homeValid || settingsLoadProc.running || settingsSaveProc.running || root.settingsSavePending) return
    if (root.settingsDirty && root.settingsLoaded) { persistSettings(); return }
    settingsLoadProc.generation = root.settingsGeneration
    settingsLoadProc.command = Model.stateIoCommand("read", root.home, "settings.json")
    settingsLoadProc.launch()
  }

  CommandProcess {
    id: settingsLoadProc
    property int generation: 0
    stdout: StdioCollector { id: settingsLoadStdout; waitForEnd: true }
    onSettled: function(exitCode) {
      if (generation !== root.settingsGeneration || settingsSaveProc.running || root.settingsSavePending) return
      if (exitCode !== 0) {
        root.settingsStateError = Model.stateErrorText(exitCode, "ping-target settings", "settings.json")
        root.settingsLoaded = false
        return
      }
      var decoded = Model.decodeSettings(settingsLoadStdout.text)
      root.settingsLoaded = decoded.ok
      root.settingsStateError = decoded.ok ? "" : Model.stateDecodeErrorText("ping-target settings", "settings.json", decoded.error)
      if (decoded.ok) root.applySettings(decoded.settings)
    }
  }

  Component.onCompleted: root.loadSettings()

  function applySettings(settings) {
    root.linkPingTargets = settings.linkPingTargets
    root.wifiPingTarget = settings.wifiPingTarget
    root.ethernetPingTarget = settings.ethernetPingTarget
  }

  function markSettingsEdited() {
    root.settingsGeneration += 1
    root.settingsDirty = true
    persistSettings()
  }

  function persistSettings() {
    if (!root.settingsLoaded) return
    if (settingsSaveProc.running) {
      root.settingsSavePending = true
      return
    }
    settingsSaveProc.generation = root.settingsGeneration
    settingsSaveProc.environment = ({ SIMULNETDEVICE_STATE: Model.serializeSettings({
      linkPingTargets: root.linkPingTargets,
      wifiPingTarget: root.wifiPingTarget,
      ethernetPingTarget: root.ethernetPingTarget
    }) })
    settingsSaveProc.command = Model.stateIoCommand("write", root.home, "settings.json")
    settingsSaveProc.launch()
  }

  CommandProcess {
    id: settingsSaveProc
    property int generation: 0
    onSettled: function(exitCode) {
      root.settingsStateError = Model.stateErrorText(exitCode, "ping-target settings", "settings.json")
      if (exitCode === 0 && generation === root.settingsGeneration) root.settingsDirty = false
      if (root.settingsSavePending) {
        root.settingsSavePending = false
        root.persistSettings()
      }
    }
  }

  // Called by either section's StatsGrid gear. When linked, both interfaces
  // move together regardless of which one's editor made the change.
  function setPingTarget(section, rawValue) {
    var value = Model.canonicalPingTarget(rawValue)
    if (value === "") return
    if (root.linkPingTargets) {
      root.wifiPingTarget = value
      root.ethernetPingTarget = value
    } else if (section === "wifi") {
      root.wifiPingTarget = value
    } else {
      root.ethernetPingTarget = value
    }
    markSettingsEdited()
  }

  // Turning linking on sets both values to the value of the section whose
  // editor flipped the toggle.
  function setLinkPingTargets(linked, sourceSection) {
    root.linkPingTargets = linked
    if (linked) {
      var value = sourceSection === "wifi" ? root.wifiPingTarget : root.ethernetPingTarget
      root.wifiPingTarget = value
      root.ethernetPingTarget = value
    }
    markSettingsEdited()
  }

  // ---------- omarchy.network conflict notice ----------
  property var conflictInfo: ({})
  // Presence of ~/.config/simulnetdevice/hide-network-conflict-notice.
  property bool conflictNoticeDismissed: false
  readonly property bool showConflictNotice: conflictInfo.enabled === "true" && !root.conflictNoticeDismissed
  readonly property bool conflictCanDisable: conflictInfo.canDisable === "true"

  function refreshConflictCheck() {
    if (!conflictCheckProc.running) {
      conflictCheckProc.command = Model.conflictCheckCommand()
      conflictCheckProc.launch()
    }
    if (root.homeValid && !dismissedCheckProc.running) {
      dismissedCheckProc.command = Model.stateIoCommand("exists", root.home, "hide-network-conflict-notice")
      dismissedCheckProc.launch()
    }
  }

  CommandProcess {
    id: conflictCheckProc
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.conflictInfo = Model.parseKeyValue(text) }
  }

  CommandProcess {
    id: dismissedCheckProc
    stdout: StdioCollector { id: dismissedCheckStdout; waitForEnd: true }
    onSettled: function(exitCode) {
      root.conflictNoticeDismissed = exitCode === 0 && dismissedCheckStdout.text === "1"
    }
  }

  // "Disable it" asks for a second click within 5s before running.
  property bool disableConfirming: false
  property string disableError: ""

  Timer {
    id: disableConfirmTimer
    interval: 5000
    onTriggered: root.disableConfirming = false
  }

  function disableNetworkWidget() {
    if (disableNetworkProc.running) return
    if (!root.disableConfirming) {
      root.disableConfirming = true
      disableConfirmTimer.restart()
      return
    }
    root.disableConfirming = false
    disableConfirmTimer.stop()
    root.disableError = ""
    disableNetworkProc.command = Model.mutationCommand(Model.CAPPED_COMMAND_SCRIPT, "plugin-disable", ["omarchy", "plugin", "disable", "omarchy.network"])
    disableNetworkProc.launch()
  }

  CommandProcess {
    id: disableNetworkProc
    stdout: StdioCollector { id: disableStdout; waitForEnd: true }
    onSettled: function(exitCode) {
      if (exitCode !== 0) {
        root.disableError = "Couldn't disable it: " + (Model.summarizeOutput(disableStdout.text) || "exit " + exitCode)
        console.warn("simulnetdevice: plugin disable exit " + exitCode + ": " + Model.summarizeOutput(disableStdout.text))
      }
      root.refreshConflictCheck()
    }
  }

  // Creates ~/.config/simulnetdevice/hide-network-conflict-notice (empty).
  function dismissConflictNotice() {
    if (!root.homeValid || dismissConflictProc.running) return
    dismissConflictProc.environment = ({ SIMULNETDEVICE_STATE: "" })
    dismissConflictProc.command = Model.stateIoCommand("write", root.home, "hide-network-conflict-notice")
    dismissConflictProc.launch()
  }

  CommandProcess {
    id: dismissConflictProc
    onSettled: root.refreshConflictCheck()
  }

  IpcHandler {
    target: "simulnetdevice"
    function open() { root.open() }
    function close() { root.close() }
    function show() { root.open() }
    function hide() { root.close() }
    function toggle() { root.toggle() }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.icon
    opacity: root.iconOpacity
    Accessible.role: Accessible.Button
    Accessible.name: "Network status"
    Accessible.description: root.opened ? "Close the network popup" : "Open the network popup"
    Accessible.onPressAction: root.toggle()
    onPressed: function(b) { root.toggle() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher

    readonly property real columnWidth: Style.space(380)
    readonly property real columnGap: Style.space(16)
    // Two columns only while both Wi-Fi and Ethernet are connected.
    readonly property bool twoColumn: wifiSection.isConnected && ethernetSection.isConnected

    contentWidth: panel.fittedContentWidth(panel.twoColumn ? panel.columnWidth * 2 + panel.columnGap : panel.columnWidth)
    contentHeight: panel.fittedContentHeight(popupColumn.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      // Blocked while a text field (static-IP or Wi-Fi password) is focused.
      blocked: ethernetSection.anyFieldFocused || wifiSection.anyFieldFocused
      // Reclaims keyboard focus once nothing is blocked.
      onBlockedChanged: if (!blocked) Qt.callLater(function() { keyCatcher.forceActiveFocus() })
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onMoveRequested: function(dx, dy) { root.moveCursor(dx, dy) }
      onActivateRequested: root.activateCursor()
      onDeleteRequested: root.deleteCursor()

      Flickable {
        id: popupViewport
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: popupColumn.implicitHeight
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        function revealItem(item) {
          if (!item || !item.visible) return
          var ancestor = item.parent
          while (ancestor && ancestor !== contentItem) ancestor = ancestor.parent
          if (!ancestor) return
          var top = item.mapToItem(contentItem, 0, 0).y
          var bottom = top + item.height
          var next = Math.min(contentY, top)
          if (bottom > next + height) next = Math.max(top, bottom - height)
          contentY = Math.max(0, Math.min(contentHeight - height, next))
        }

        function revealCursor() {
          function find(item) {
            if (!item.visible) return null
            if (item.hasCursor === true) return item
            var children = item.children || []
            for (var i = 0; i < children.length; i++) {
              var found = find(children[i])
              if (found) return found
            }
            return null
          }
          revealItem(find(popupColumn))
        }

        function revealFocus() {
          if (Window.window) revealItem(Window.window.activeFocusItem)
        }
        onContentHeightChanged: if (root.opened) Qt.callLater(revealFocus)
        Connections {
          target: popupViewport.Window.window
          function onActiveFocusItemChanged() { Qt.callLater(popupViewport.revealFocus) }
        }

        Column {
          id: popupColumn
          width: popupViewport.width
          spacing: Style.space(12)

          Rectangle {
            id: settingsErrorBanner
            visible: root.settingsStateError !== ""
            width: parent.width
            height: visible ? settingsErrorText.implicitHeight + Style.space(16) : 0
            radius: Style.cornerRadius
            color: Style.hoverFillFor(root.bar.foreground, Commons.Color.accent)
            clip: true

            Text {
              id: settingsErrorText
              textFormat: Text.PlainText
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(8)
              text: root.settingsStateError
              wrapMode: Text.WordWrap
              color: root.bar.urgent
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          Rectangle {
            id: conflictBanner
            visible: root.showConflictNotice
            width: parent.width
            height: visible ? bannerContent.implicitHeight + Style.space(16) : 0
            radius: Style.cornerRadius
            color: Style.hoverFillFor(root.bar.foreground, Commons.Color.accent)
            clip: true

            Column {
              id: bannerContent
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(8)
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: "The built-in Network widget is also enabled. Running both at once can briefly stop Wi-Fi scanning in whichever popup you leave open, since they share one scan toggle."
                wrapMode: Text.WordWrap
                width: parent.width
                color: root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Row {
                spacing: Style.space(8)

                Button {
                  text: root.disableConfirming ? "Click again to disable" : "Disable it"
                  tooltipText: "Turn off the built-in omarchy.network bar widget"
                  visible: root.conflictCanDisable
                  fontSize: Style.font.bodySmall
                  foreground: root.bar.foreground
                  fontFamily: root.bar.fontFamily
                  horizontalPadding: Style.spacing.controlPaddingX
                  verticalPadding: Style.spacing.controlPaddingY
                  bordered: true
                  hasCursor: bannerNav.cursorId === "disable"
                  Accessible.role: Accessible.Button
                  Accessible.name: text
                  Accessible.description: tooltipText
                  Accessible.onPressAction: root.disableNetworkWidget()
                  onClicked: root.disableNetworkWidget()
                }

                Button {
                  text: "Keep both"
                  fontSize: Style.font.bodySmall
                  foreground: root.bar.foreground
                  fontFamily: root.bar.fontFamily
                  horizontalPadding: Style.spacing.controlPaddingX
                  verticalPadding: Style.spacing.controlPaddingY
                  bordered: true
                  hasCursor: bannerNav.cursorId === "keep"
                  Accessible.role: Accessible.Button
                  Accessible.name: "Keep both and hide this notice"
                  Accessible.onPressAction: root.dismissConflictNotice()
                  onClicked: root.dismissConflictNotice()
                }
              }

              Text {
                textFormat: Text.PlainText
                visible: root.disableError !== ""
                text: root.disableError
                wrapMode: Text.WordWrap
                width: parent.width
                color: root.bar.urgent
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
              }

              Text {
                textFormat: Text.PlainText
                text: root.conflictCanDisable
                  ? "Or from a terminal: omarchy plugin disable omarchy.network"
                  : "This system won't let plugins disable it from here -- from a terminal: omarchy plugin disable omarchy.network"
                wrapMode: Text.WordWrap
                width: parent.width
                color: Qt.darker(root.bar.foreground, 1.4)
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.caption
              }
            }
          }

          // columns switches between 1 (stacked) and 2 (side by side).
          Grid {
            id: sectionsGrid
            width: parent.width
            columns: panel.twoColumn ? 2 : 1
            columnSpacing: panel.columnGap
            rowSpacing: Style.space(16)

            WifiSection {
              id: wifiSection
              width: panel.twoColumn ? (sectionsGrid.width - sectionsGrid.columnSpacing) / 2 : sectionsGrid.width
              bar: root.bar
              opened: root.opened
              pingTarget: root.wifiPingTarget
              linkPingTargets: root.linkPingTargets
              onPingTargetSaveRequested: function(value) { root.setPingTarget("wifi", value) }
              onLinkPingTargetsToggled: function(linked) { root.setLinkPingTargets(linked, "wifi") }
              mutations: mutations
              primaryIface: root.primary.iface
              primaryFamily: root.primary.family
              primaryTie: root.primary.tie
              onSetPrimaryRequested: root.changeRouteMetrics("wifi", false)
              onAutomaticRouteRequested: root.changeRouteMetrics("wifi", true)
              // Grows to match Ethernet's height in two-column mode.
              stretchTargetHeight: panel.twoColumn ? Math.min(ethernetSection.implicitHeight, popupViewport.height) : 0
              // -1 while the cursor belongs to the other section.
              cursorActive: root.cursorActive
              cursorGroup: root.cursorSection === "wifi" ? root.cursorGroup : -1
              cursorItem: root.cursorItem
            }

            PanelSeparator {
              visible: !panel.twoColumn
              width: sectionsGrid.width
              foreground: root.bar.foreground
            }

            EthernetSection {
              id: ethernetSection
              width: panel.twoColumn ? (sectionsGrid.width - sectionsGrid.columnSpacing) / 2 : sectionsGrid.width
              bar: root.bar
              opened: root.opened
              pingTarget: root.ethernetPingTarget
              linkPingTargets: root.linkPingTargets
              onPingTargetSaveRequested: function(value) { root.setPingTarget("ethernet", value) }
              onLinkPingTargetsToggled: function(linked) { root.setLinkPingTargets(linked, "ethernet") }
              mutations: mutations
              primaryIface: root.primary.iface
              primaryFamily: root.primary.family
              primaryTie: root.primary.tie
              onSetPrimaryRequested: root.changeRouteMetrics("ethernet", false)
              onAutomaticRouteRequested: root.changeRouteMetrics("ethernet", true)
              // -1 while the cursor belongs to the other section.
              cursorActive: root.cursorActive
              cursorGroup: root.cursorSection === "ethernet" ? root.cursorGroup : -1
              cursorItem: root.cursorItem
            }
          }
        }
      }
    }
  }
}
