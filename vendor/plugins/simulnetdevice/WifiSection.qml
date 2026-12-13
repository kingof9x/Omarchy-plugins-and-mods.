import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Networking
import qs.Ui
import qs.Commons
import "Model.js" as Model

// Wi-Fi status, radio on/off, primary-route selection, band selection, and
// nearby-network scanning/joining/forgetting, scoped directly to the Wi-Fi
// interface. WPA-Enterprise (802.1x)
// networks are not supported (see README's Known limitations). Every
// nmcli change goes through Panel.qml's MutationQueue.
Item {
  id: root

  required property QtObject bar
  // Status polling (including the ping) only runs while true; while false,
  // connection state comes from Quickshell's Networking objects.
  property bool opened: false
  // Panel.qml's MutationQueue.
  property var mutations: null
  property bool radioEnabled: Networking.wifiEnabled

  // ---------- Ping target ----------
  // Owned by Panel.qml (persisted to settings.json); this section just
  // reflects the current value and asks Panel.qml to change it.
  property string pingTarget: Model.DEFAULT_PING_TARGET
  property bool linkPingTargets: true
  signal pingTargetSaveRequested(string value)
  signal linkPingTargetsToggled(bool linked)

  // ---------- Primary route ----------
  // Set by Panel.qml from the host's default routes (Model.primaryInterface).
  property string primaryIface: ""
  property string primaryFamily: ""
  property bool primaryTie: false
  readonly property bool isPrimary: isConnected && iface !== "" && primaryIface === iface
  signal setPrimaryRequested()
  signal automaticRouteRequested()

  // ---------- Keyboard cursor ----------
  // Driven from Panel.qml. cursorGroup is -1 when the cursor belongs to
  // EthernetSection.
  property bool cursorActive: false
  property int cursorGroup: -1
  property int cursorItem: -1

  // Groups, top to bottom: "hero", "stats" (while connected), "ping-editor"
  // (while the ping-target editor is open), "band" (when a band choice
  // exists), then one "network:<key>" group per nearby network (keyed by
  // Model.wifiRows).
  readonly property var navGroupIds: {
    var ids = ["hero"]
    if (root.isConnected && root.opened) ids.push("stats")
    if (root.isConnected && root.opened && statsGrid.editingPingTarget) ids.push("ping-editor")
    if (root.canSelectBand) ids.push("band")
    var nets = scanList.wifiNetworks || []
    for (var i = 0; i < nets.length; i++) ids.push("network:" + nets[i].key)
    return ids
  }
  // The group id the cursor is actually on, or "" -- every hasCursor
  // binding below is just `currentGroupId === "id" && cursorItem === N`.
  readonly property string currentGroupId: (root.cursorActive && root.cursorGroup >= 0 && root.cursorGroup < root.navGroupIds.length)
    ? root.navGroupIds[root.cursorGroup] : ""

  // Hero items, left to right.
  readonly property var heroItems: {
    var items = []
    if (root.isConnected) items.push("primary")
    if (root.showAutoRoute) items.push("auto-route")
    items.push("switch")
    return items
  }
  function heroHasCursor(id) { return root.currentGroupId === "hero" && root.heroItems[root.cursorItem] === id }

  function navGroupCount(id) {
    if (id === "hero") return root.heroItems.length
    if (id === "stats") return statsGrid.navItems.length
    if (id === "ping-editor") return statsGrid.editorNavItems.length
    if (id === "band") return bandRow.bands.length
    if (id.indexOf("network:") === 0) return 1 // whole row activates as one; forget is "x", not a second item
    return 0
  }

  function navActivate(id, item) {
    if (id === "hero") {
      var hero = root.heroItems[item]
      if (hero === "primary") { if (root.canSetPrimary) root.setPrimaryRequested(); return }
      if (hero === "auto-route") { if (!root.busy) root.automaticRouteRequested(); return }
      if (hero === "switch") root.toggleRadio()
      return
    }
    if (id === "stats") { statsGrid.navActivate(item); return }
    if (id === "ping-editor") { statsGrid.editorNavActivate(item); return }
    if (id === "band") { root.setBand(bandRow.bands[item]); return }
    if (id.indexOf("network:") === 0) { scanList.activateByKey(id.substring(8)); return }
  }

  function navDelete(id, item) {
    if (id.indexOf("network:") === 0) scanList.forgetByKey(id.substring(8))
  }

  // ---------- Device ----------
  readonly property var networkDevices: Networking.devices ? Networking.devices.values : []
  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property string iface: wifiDevice ? wifiDevice.name : ""
  property int deviceGeneration: 0
  onWifiDeviceChanged: deviceGeneration++
  readonly property string deviceKey: wifiDevice ? iface + "|" + deviceGeneration : ""

  // Picks the connected device of this type, else the first-enumerated one.
  function findDevice(type) {
    var devices = networkDevices || []
    var fallback = null
    for (var i = 0; i < devices.length; i++) {
      var device = devices[i]
      if (!device || device.type !== type) continue
      if (device.connected) return device
      if (!fallback) fallback = device
    }
    return fallback
  }

  // The live WifiNetwork this device is connected to, or null.
  readonly property var connectedNetwork: {
    var nets = wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
    for (var i = 0; i < nets.length; i++) if (nets[i] && nets[i].connected) return nets[i]
    return null
  }

  // ---------- Status ----------
  // The last complete status snapshot (Model.acceptStatus), plus ip/prefix/
  // gateway derived from its JSON fields. An incomplete read keeps the
  // previous snapshot and sets statusStale.
  property var info: ({})
  property bool statusFresh: false
  property bool statusStale: false
  property int statusGeneration: 0

  readonly property string linkState: statusFresh ? Model.wifiLinkState(info, root.radioEnabled)
    : (!wifiDevice ? "no-device" : !root.radioEnabled ? "disabled" : wifiDevice.connected ? "connected" : "disconnected")
  readonly property bool hasAdapter: wifiDevice !== null
  readonly property bool isConnected: linkState === "connected"
  readonly property string uuid: info.uuid || ""
  readonly property bool hasProfile: isConnected && uuid !== "" && info.ipv4_supported !== "0"
  readonly property string statusLine: Model.wifiStatusText(linkState, info.nmstate)
  readonly property string ssid: isConnected ? (connectedNetwork && connectedNetwork.name ? connectedNetwork.name : (info.connection || "Wi-Fi")) : "Wi-Fi"
  readonly property int signal: connectedNetwork ? Math.round((connectedNetwork.signalStrength || 0) * 100) : 0
  readonly property bool showAutoRoute: hasProfile && (Model.isCustomMetric(info.route_metric4) || Model.isCustomMetric(info.route_metric6))

  readonly property string icon: isConnected ? Model.wifiIconFor(signal) : "󰤮"
  readonly property real iconOpacity: linkState === "disabled" ? 0.4 : (isConnected ? 1.0 : 0.6)

  function decorate(parsed) {
    var addr = Model.primaryIpv4(parsed.addr_json)
    parsed.ip = addr.ip
    parsed.prefix = addr.prefix
    parsed.gateway = Model.defaultGateway(parsed.route_json)
    return parsed
  }

  function refresh() {
    if (!opened || statusProc.running) return
    statusProc.requestedKey = root.deviceKey
    statusProc.requestedGeneration = root.statusGeneration
    statusProc.command = Model.wifiStatusCommand(iface, root.opened, root.pingTarget)
    statusProc.launch()
  }

  CommandProcess {
    id: statusProc
    property string requestedKey: ""
    property int requestedGeneration: -1
    stdout: StdioCollector { id: statusStdout; waitForEnd: true }
    onSettled: function(exitCode) {
      // A read started for a different device is dropped.
      if (!root.opened) return
      if (requestedKey !== root.deviceKey || requestedGeneration !== root.statusGeneration) { Qt.callLater(root.refresh); return }
      var parsed = Model.acceptStatus(statusStdout.text, exitCode)
      if (!parsed) { root.statusStale = true; return }
      root.info = root.decorate(parsed)
      root.statusFresh = true
      root.statusStale = false
    }
  }

  Timer {
    id: pollTimer
    interval: 3000
    running: root.opened
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  onDeviceKeyChanged: {
    statusGeneration++
    invalidateBandAction()
    bandInfo = ({})
    info = ({})
    statusFresh = false
    statusStale = false
    setOutcome("", false)
    statsGrid.reset()
    if (opened) refresh()
  }
  onOpenedChanged: {
    statusGeneration++
    if (opened) {
      refresh()
    } else {
      statsGrid.reset()
      statusFresh = false
    }
  }

  // ---------- Changes ----------
  // queueBusy: an nmcli change for Wi-Fi is queued or running. busy also
  // covers a join/disconnect/forget in the network list.
  readonly property bool queueBusy: mutations ? mutations.isBusy("wifi") : false
  readonly property bool busy: queueBusy || scanList.busy || bandCheckTarget !== ""
  property string pendingKind: ""

  // Section-level result of the last change (OutcomeLine, under the
  // stats). Successes clear after 30s, errors stay until the next change
  // unless shown with setTimedOutcome.
  function setOutcome(text, isError, timed) {
    outcomeLine.show(text, isError, timed === undefined ? !isError : timed)
  }
  function setTimedOutcome(text, isError) { setOutcome(text, isError, true) }
  function showRouteOutcome(text, isError) { setOutcome(text, isError) }

  // Queues one change for this section; see EthernetSection.runChange.
  // failPrefix, when given, goes before the error text on failure.
  function runChange(kind, label, command, successText, onDone, failPrefix) {
    if (!mutations || busy) return false
    var key = root.deviceKey
    var profile = root.uuid
    var id = mutations.enqueue(["wifi"], kind, label, command, function(exitCode, output) {
      root.pendingKind = ""
      if (key === root.deviceKey && profile === root.uuid) {
        if (onDone && onDone(exitCode) === false) { root.refresh(); return }
        // A band change still waiting on its read-back isn't timed yet.
        if (exitCode === 0) root.setOutcome(successText, false, root.bandCheckTarget === "")
        else root.setOutcome((failPrefix || "") + Model.mutationErrorText(exitCode, output), true)
      }
      root.refresh()
    })
    if (id === 0) return false
    pendingKind = kind
    setOutcome("", false)
    return true
  }

  readonly property bool canSetPrimary: hasProfile && !isPrimary && !busy

  function reconnect() {
    if (!hasProfile) return
    runChange("reconnect", iface, Model.reconnectCommand(uuid, iface), "Reconnected.")
  }

  // Toggles the Wi-Fi radio (Networking.wifiEnabled), a host-wide setting.
  function toggleRadio() {
    if (busy) return
    Networking.wifiEnabled = !Networking.wifiEnabled
    Qt.callLater(function() { root.refresh() })
  }

  // ---------- Band ----------
  // Band settings and cached access-point frequencies for this interface.
  // Only the values in Model.WIFI_BANDS are shown or sent.
  property var bandInfo: ({})
  readonly property string bandCurrent: Model.isKnownBand(bandInfo.band) ? bandInfo.band : ""
  readonly property string bandSelected: Model.isKnownBand(bandInfo.selected) ? bandInfo.selected : "auto"
  readonly property var bandAvailable: Model.knownBands(bandInfo.available)
  property string pendingBand: ""
  readonly property bool bandBusy: pendingBand !== ""
  readonly property string bandEffective: bandBusy ? pendingBand : bandSelected
  // True while connected, and either more than one band is available or a
  // non-Auto band is currently pinned.
  readonly property bool canSelectBand: root.hasProfile
    && (root.bandAvailable.length > 1 || root.bandEffective !== "auto")

  // A read requested while one is running starts once it finishes.
  property bool bandRefreshQueued: false

  function refreshBand() {
    if (iface === "" || (!opened && bandCheckTarget === "")) return
    if (bandStatusProc.running) { bandRefreshQueued = true; return }
    bandStatusProc.requestedKey = root.deviceKey
    bandStatusProc.requestedUuid = root.uuid
    bandStatusProc.requestedAction = root.bandAction
    bandStatusProc.command = Model.bandStatusCommand(iface)
    bandStatusProc.launch()
  }

  CommandProcess {
    id: bandStatusProc
    property string requestedKey: ""
    property string requestedUuid: ""
    property var requestedAction: null
    stdout: StdioCollector { id: bandStdout; waitForEnd: true }
    onSettled: function(exitCode) {
      var parsed = exitCode === 0 ? Model.parseKeyValue(bandStdout.text) : ({})
      var current = requestedKey === root.deviceKey && requestedUuid === root.uuid && requestedAction === root.bandAction
      if (current && parsed.uuid && parsed.uuid !== requestedUuid) {
        root.invalidateBandAction()
        root.bandRefreshQueued = false
        Qt.callLater(root.refresh)
        return
      }
      if (current) root.bandInfo = parsed
      if (root.bandRefreshQueued || !current) {
        root.bandRefreshQueued = false
        Qt.callLater(root.refreshBand)
        return
      }
      root.finishBandCheck()
    }
  }

  // Refreshes band info every 4s while the popup is open.
  Timer {
    id: bandPollTimer
    interval: 4000
    running: root.opened
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refreshBand()
  }

  // After a band change exits 0, the next read is checked against it
  // (Model.bandCheck). When it shows the change didn't take, the band from
  // before it is set again as part of the same action, and the reason stays
  // on the result line for 30s. A switch-back is checked and not reverted.
  property string bandCheckTarget: ""
  property string bandCheckPrevious: ""
  property string bandRevertReason: ""
  property var bandAction: null

  function invalidateBandAction() {
    var interrupted = bandAction !== null
    bandAction = null
    pendingBand = ""
    bandCheckTarget = ""
    bandCheckPrevious = ""
    bandRevertReason = ""
    if (interrupted) setOutcome("The connection changed before the band setting could be confirmed.", true)
  }

  function isCurrentBandAction(action) {
    return action !== null && action === root.bandAction
      && action.deviceKey === root.deviceKey && action.uuid === root.uuid
  }

  onUuidChanged: {
    invalidateBandAction()
    bandInfo = ({})
    if (opened) refreshBand()
  }
  onConnectedNetworkChanged: {
    if (bandAction && connectedNetwork && connectedNetwork !== bandAction.network) invalidateBandAction()
  }

  function setBand(band) {
    if (busy || !hasProfile || !Model.isKnownBand(band) || band === root.bandEffective) return
    var previous = root.bandSelected
    var action = { deviceKey: root.deviceKey, uuid: root.uuid, network: root.connectedNetwork }
    if (runChange("band", band, Model.bandCommand(band, root.iface, action.uuid), "Band changed. Checking…", function(exitCode) {
      if (!root.isCurrentBandAction(action)) return false
      root.pendingBand = ""
      if (exitCode === 0) {
        root.bandCheckTarget = band
        root.bandCheckPrevious = previous
      } else root.bandAction = null
      root.refreshBand()
    })) { root.bandAction = action; root.pendingBand = band }
  }

  function switchBandBack(band, reason) {
    var action = root.bandAction
    if (!root.isCurrentBandAction(action)) return
    var prefix = reason + " Switching back to " + Model.bandLabel(band) + " failed: "
    if (!runChange("band", band, Model.bandCommand(band, root.iface, action.uuid), reason + " Switching back to " + Model.bandLabel(band) + "…", function(exitCode) {
      if (!root.isCurrentBandAction(action)) return false
      root.pendingBand = ""
      if (exitCode === 0) {
        root.bandCheckTarget = band
        root.bandCheckPrevious = ""
        root.bandRevertReason = reason
      } else root.bandAction = null
      root.refreshBand()
    }, prefix)) {
      root.setOutcome(reason + " Couldn't switch back to " + Model.bandLabel(band) + " right now.", true)
      root.bandAction = null
      return
    }
    root.pendingBand = band
  }

  function finishBandCheck() {
    var target = root.bandCheckTarget
    if (target === "" || !root.isCurrentBandAction(root.bandAction)) return
    var previous = root.bandCheckPrevious
    var reason = root.bandRevertReason
    root.bandCheckTarget = ""
    root.bandCheckPrevious = ""
    root.bandRevertReason = ""
    var check = Model.bandCheck(target, root.bandInfo)
    if (reason !== "") {
      root.bandAction = null
      if (check.text === "") root.setTimedOutcome(reason + " Switched back to " + Model.bandLabel(target) + ".", true)
      else root.setOutcome(reason + " Switching back to " + Model.bandLabel(target) + " didn't take: " + check.text, true)
      return
    }
    if (check.text === "") {
      root.bandAction = null
      root.setOutcome("Band set to " + Model.bandLabel(target) + ".", false)
      return
    }
    if (check.mismatch && Model.isKnownBand(previous) && previous !== target && root.bandInfo.selected !== previous) {
      root.switchBandBack(previous, check.text)
      return
    }
    root.bandAction = null
    root.setOutcome(check.text, true)
  }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(12)

    // ---------- Hero: icon · name + status · primary/power ----------
    Item {
      id: heroItem
      width: parent.width
      implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight, heroActions.implicitHeight)

      Text {
        id: heroIcon
        textFormat: Text.PlainText
        text: root.icon
        color: root.bar.foreground
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.display
        opacity: root.iconOpacity
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
      }

      RowLayout {
        id: heroActions
        spacing: Style.space(8)
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter

        Button {
          text: root.isPrimary ? "Primary" : "Set primary"
          tooltipText: root.isPrimary
            ? "Default traffic uses Wi-Fi: its " + (root.primaryFamily === "ipv6" ? "IPv6" : "IPv4") + " default route has the lower metric"
            : root.primaryTie ? "Both interfaces have equal-metric default routes. Click to prefer Wi-Fi (IPv4 and IPv6)"
            : "Prefer Wi-Fi for default traffic over Ethernet (IPv4 and IPv6)"
          fontSize: Style.font.caption
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          bordered: true
          active: root.isPrimary
          visible: root.isConnected
          enabled: root.canSetPrimary
          Layout.alignment: Qt.AlignVCenter
          hasCursor: root.heroHasCursor("primary")
          Accessible.role: Accessible.Button
          Accessible.name: root.isPrimary ? "Wi-Fi is the primary interface" : "Set Wi-Fi as the primary interface"
          Accessible.description: tooltipText
          Accessible.onPressAction: if (enabled) clicked()
          onClicked: root.setPrimaryRequested()
        }

        PanelActionButton {
          visible: root.showAutoRoute
          iconText: "󰑓"
          tooltipText: "Reset route priority to automatic on both interfaces (" + Model.configuredMetricText(root.info.route_metric4, root.info.route_metric6) + " here)"
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          enabled: !root.busy
          Layout.alignment: Qt.AlignVCenter
          hasCursor: root.heroHasCursor("auto-route")
          Accessible.role: Accessible.Button
          Accessible.name: "Reset route priority to automatic"
          Accessible.description: tooltipText
          Accessible.onPressAction: if (enabled) clicked()
          onClicked: root.automaticRouteRequested()
        }

        ToggleSwitch {
          id: radioSwitch
          checked: Networking.wifiEnabled
          foreground: root.bar.foreground
          Layout.alignment: Qt.AlignVCenter
          hasCursor: root.heroHasCursor("switch")
          Accessible.role: Accessible.CheckBox
          Accessible.name: "Wi-Fi radio"
          Accessible.checkable: true
          Accessible.checked: Networking.wifiEnabled
          Accessible.onToggleAction: if (enabled) toggled()
          Accessible.onPressAction: if (enabled) toggled()
          onToggled: root.toggleRadio()

          PanelToolTip {
            visible: radioSwitch.containsMouse
            text: Networking.wifiEnabled ? "Turn Wi-Fi off" : "Turn Wi-Fi on"
            fontFamily: root.bar.fontFamily
          }
        }
      }

      Column {
        id: heroLabels
        anchors.left: heroIcon.right
        anchors.leftMargin: Style.space(14)
        anchors.right: heroActions.left
        anchors.rightMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)

        Item {
          id: titleRow
          width: parent.width
          implicitHeight: Math.max(ssidText.implicitHeight, bandBadge.implicitHeight)

          Text {
            id: ssidText
            textFormat: Text.PlainText
            text: root.ssid
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.title
            font.bold: true
            elide: Text.ElideRight
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, titleRow.width - (bandBadge.visible ? bandBadge.implicitWidth + Style.space(6) : 0))
          }

          Text {
            id: bandBadge
            textFormat: Text.PlainText
            visible: root.isConnected && root.bandCurrent !== ""
            text: Model.bandLabel(root.bandCurrent)
            color: Qt.darker(root.bar.foreground, 1.4)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            anchors.left: ssidText.right
            anchors.leftMargin: Style.space(6)
            anchors.verticalCenter: parent.verticalCenter
          }
        }
        Text {
          textFormat: Text.PlainText
          text: (root.busy ? "Working…" : root.statusLine + (root.statusStale ? " (status may be out of date)" : "")).toUpperCase()
          color: Qt.darker(root.bar.foreground, 1.4)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
          font.letterSpacing: 1.2
          elide: Text.ElideRight
          width: parent.width
        }
      }
    }

    // ---------- Live stats ----------
    PanelSeparator {
      id: statsSeparator
      visible: root.isConnected
      foreground: root.bar.foreground
    }

    StatsGrid {
      id: statsGrid
      width: parent.width
      bar: root.bar
      info: root.info
      visibleGrid: root.isConnected
      pingTarget: root.pingTarget
      linkPingTargets: root.linkPingTargets
      canReconnect: root.hasProfile && !root.busy
      cursorItem: root.currentGroupId === "stats" ? root.cursorItem : -1
      editorCursorItem: root.currentGroupId === "ping-editor" ? root.cursorItem : -1
      onReconnectRequested: root.reconnect()
      onPingTargetSaveRequested: function(value) { root.pingTargetSaveRequested(value) }
      onLinkPingTargetsToggled: function(linked) { root.linkPingTargetsToggled(linked) }
    }

    // Divides the stats from the result line and the band choice; shown
    // when either is.
    PanelSeparator {
      id: bandSeparator
      visible: root.canSelectBand || outcomeLine.visible
      foreground: root.bar.foreground
    }

    // ---------- Result of the last change ----------
    OutcomeLine {
      id: outcomeLine
      width: parent.width
      bar: root.bar
    }

    // ---------- Wi-Fi band ----------
    Column {
      id: bandSection
      visible: root.canSelectBand
      width: parent.width
      spacing: Style.space(6)

      PanelSectionHeader {
        text: "WI-FI BAND"
        foreground: root.bar.foreground
        fontFamily: root.bar.fontFamily
      }

      Row {
        id: bandRow
        width: parent.width
        spacing: Style.space(6)

        readonly property var bands: ["auto"].concat(root.bandAvailable)
        readonly property real cellWidth: (width - spacing * (bands.length - 1)) / Math.max(1, bands.length)

        Repeater {
          model: bandRow.bands

          Button {
            required property string modelData
            required property int index
            text: Model.bandLabel(modelData)
            tooltipText: modelData === "auto" ? "Let Wi-Fi pick the band" : "Stay on " + Model.bandLabel(modelData)
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            horizontalPadding: Style.spacing.controlPaddingX
            verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
            bordered: true
            width: bandRow.cellWidth
            // Highlights the pinned mode (Auto or a specific band), not
            // necessarily the live band.
            active: root.bandEffective === modelData
            enabled: !root.busy
            hasCursor: root.currentGroupId === "band" && root.cursorItem === index
            Accessible.role: Accessible.Button
            Accessible.name: "Wi-Fi band " + text
            Accessible.description: tooltipText
            Accessible.checkable: true
            Accessible.checked: modelData === root.bandEffective
            Accessible.onPressAction: if (enabled) clicked()
            onClicked: root.setBand(modelData)
          }
        }
      }
    }

    // ---------- Nearby networks ----------
    PanelSeparator {
      id: networksSeparator
      foreground: root.bar.foreground
    }

    WifiScanList {
      id: scanList
      width: parent.width
      bar: root.bar
      device: root.wifiDevice
      // Active only while the popup is open and the radio is on.
      active: root.opened && root.radioEnabled
      extraHeight: root.extraForList
      blocked: root.queueBusy || root.bandCheckTarget !== ""
      cursorKey: root.currentGroupId.indexOf("network:") === 0 ? root.currentGroupId.substring(8) : ""
    }
  }

  // Set by Panel.qml to Ethernet's column height in two-column mode.
  property real stretchTargetHeight: 0

  // Sum of every child except the network list's stretched height (uses
  // scanList.unstretchedImplicitHeight, not column.implicitHeight).
  readonly property real naturalHeight:
    heroItem.implicitHeight + column.spacing
    + (root.isConnected ? statsSeparator.implicitHeight + column.spacing : 0)
    + (root.isConnected ? statsGrid.implicitHeight + column.spacing : 0)
    + (bandSeparator.visible ? bandSeparator.implicitHeight + column.spacing : 0)
    + (outcomeLine.visible ? outcomeLine.implicitHeight + column.spacing : 0)
    + (root.canSelectBand ? bandSection.implicitHeight + column.spacing : 0)
    + networksSeparator.implicitHeight + column.spacing
    + scanList.unstretchedImplicitHeight

  readonly property real extraForList: Math.max(0, stretchTargetHeight - naturalHeight)

  implicitWidth: column.implicitWidth
  implicitHeight: column.implicitHeight

  // Used by Panel.qml's PanelKeyCatcher to block navigation while a
  // password field is focused.
  readonly property bool anyFieldFocused: scanList.anyFieldFocused || statsGrid.anyFieldFocused
}
