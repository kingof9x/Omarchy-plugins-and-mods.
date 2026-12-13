import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Networking
import qs.Ui
import qs.Commons
import "Model.js" as Model

// Ethernet status, connect/disconnect, and DHCP/static IPv4, scoped
// directly to the wired interface (`ip`/`nmcli ... dev $iface`). Embedded
// as content inside Panel.qml's popup.
// Every change goes through Panel.qml's MutationQueue.
Item {
  id: root

  required property QtObject bar
  // Status polling (including the ping) only runs while true; while false,
  // connection state comes from Quickshell's Networking objects.
  property bool opened: false
  // Panel.qml's MutationQueue.
  property var mutations: null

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
  // WifiSection.
  property bool cursorActive: false
  property int cursorGroup: -1
  property int cursorItem: -1

  // Groups, top to bottom: "hero", "stats" (while connected), "ping-editor"
  // (while the ping-target editor is open), "outcome" (while Undo is
  // offered), "mode" (when a profile exists), "dhcp-apply" (while a switch
  // to DHCP is pending), then -- only while staticPanelOpen -- one
  // "profile:<name>" group per saved profile, "add-profile", and
  // "manual-toggle" (when manualEntryOpen is false).
  readonly property var navGroupIds: {
    var ids = ["hero"]
    if (root.isConnected && root.opened) ids.push("stats")
    if (root.isConnected && root.opened && statsGrid.editingPingTarget) ids.push("ping-editor")
    if (root.undoVisible) ids.push("outcome")
    if (root.hasProfile) ids.push("mode")
    if (root.dhcpPending) ids.push("dhcp-apply")
    if (root.hasProfile && root.staticPanelOpen) {
      var profiles = profileList.profiles || []
      for (var i = 0; i < profiles.length; i++) ids.push("profile:" + profiles[i].name)
      ids.push("add-profile")
      if (!root.manualEntryOpen) ids.push("manual-toggle")
    }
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
    if (id === "outcome") return 1
    if (id === "mode") return 2
    if (id === "dhcp-apply") return 1
    if (id.indexOf("profile:") === 0) return 2 // Apply, Delete
    if (id === "add-profile") return 1
    if (id === "manual-toggle") return 1
    return 0
  }

  function navActivate(id, item) {
    if (id === "hero") {
      var hero = root.heroItems[item]
      if (hero === "primary") { if (root.canSetPrimary) root.setPrimaryRequested(); return }
      if (hero === "auto-route") { if (!root.busy) root.automaticRouteRequested(); return }
      if (hero === "switch") root.toggleConnection()
      return
    }
    if (id === "stats") { statsGrid.navActivate(item); return }
    if (id === "ping-editor") { statsGrid.editorNavActivate(item); return }
    if (id === "outcome") { root.undoApply(); return }
    if (id === "mode") { root.selectMode(item === 0 ? "auto" : "manual"); return }
    if (id === "dhcp-apply") { root.applyDraft(); return }
    if (id.indexOf("profile:") === 0) {
      var idx = profileList.indexForName(id.substring(8))
      if (item === 0) profileList.applyByIndex(idx)
      else profileList.deleteByIndex(idx)
      return
    }
    if (id === "add-profile") { profileList.startAdding(); return }
    if (id === "manual-toggle") { root.manualEntryOpen = true; return }
  }

  function navDelete(id, item) {
    if (id.indexOf("profile:") === 0) profileList.deleteByIndex(profileList.indexForName(id.substring(8)))
  }

  // ---------- Device ----------
  readonly property var networkDevices: Networking.devices ? Networking.devices.values : []
  readonly property var wiredDevice: findDevice(DeviceType.Wired)
  readonly property string iface: wiredDevice ? wiredDevice.name : ""
  property int deviceGeneration: 0
  onWiredDeviceChanged: deviceGeneration++
  readonly property string deviceKey: wiredDevice ? iface + "|" + deviceGeneration : ""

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

  // ---------- Status ----------
  // The last complete status snapshot (Model.acceptStatus), plus ip/prefix/
  // gateway derived from its JSON fields. An incomplete read keeps the
  // previous snapshot and sets statusStale.
  property var info: ({})
  property bool statusFresh: false
  property bool statusStale: false
  property int statusGeneration: 0
  // Set when the IPv4 draft should re-sync from the next snapshot.
  property bool resyncDraft: true

  readonly property string linkState: Model.linkState(info)
  readonly property bool hasAdapter: wiredDevice !== null
  readonly property bool hasCable: statusFresh ? (linkState !== "no-device" && linkState !== "no-cable") : !!(wiredDevice && wiredDevice.hasLink)
  readonly property bool isConnected: statusFresh ? linkState === "connected" : !!(wiredDevice && wiredDevice.connected)
  readonly property string uuid: info.uuid || ""
  readonly property bool hasProfile: uuid !== "" && info.ipv4_supported !== "0"
  readonly property bool profileActive: hasProfile && info.active === "1"
  readonly property int candidateCount: parseInt(info.candidates, 10) || 0
  readonly property bool liveManual: Model.isManualMethod(info.method)
  readonly property bool showAutoRoute: isConnected && hasProfile
    && (Model.isCustomMetric(info.route_metric4) || Model.isCustomMetric(info.route_metric6))

  readonly property string statusLine: Model.statusText(linkState, info.nmstate)
  readonly property string speedLabel: Model.formatSpeed(info.speed)

  readonly property string icon: "󰈀"
  readonly property real iconOpacity: isConnected ? 1.0 : (hasCable ? 0.75 : 0.4)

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
    statusProc.command = Model.ethernetStatusCommand(iface, root.opened, root.pingTarget)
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
      var previousUuid = root.uuid
      root.info = root.decorate(parsed)
      root.statusFresh = true
      root.statusStale = false
      if (root.uuid !== previousUuid) {
        root.undoOffer = null
        root.resyncDraft = true
      }
      if (root.resyncDraft && !root.busy) {
        root.resyncDraft = false
        root.syncDraftFromLive()
      }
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

  onDeviceKeyChanged: resetForDevice()
  onOpenedChanged: {
    statusGeneration++
    if (opened) {
      resyncDraft = true
      refresh()
      profileList.load()
    } else {
      statsGrid.reset()
      statusFresh = false
      staticPanelOpen = false
      manualEntryOpen = false
    }
  }

  // Everything tied to one adapter or profile is dropped when it changes.
  function resetForDevice() {
    statusGeneration++
    info = ({})
    statusFresh = false
    statusStale = false
    formMode = "auto"
    staticPanelOpen = false
    manualEntryOpen = false
    undoOffer = null
    outcomeLine.clear()
    resyncDraft = true
    statsGrid.reset()
    if (opened) refresh()
  }

  // ---------- Changes ----------
  readonly property bool busy: mutations ? mutations.isBusy("ethernet") : false
  property string pendingKind: ""  // kind of this section's change in flight, or ""

  // Section-level result of the last change (OutcomeLine, under the
  // stats). Successes, and anything shown with Undo, clear after 30s;
  // other errors stay until the next change.
  function setOutcome(text, isError) {
    outcomeLine.show(text, isError, !isError || undoVisible)
  }

  // Queues one change for this section. onDone(exitCode) runs before the
  // outcome is shown; the outcome is skipped if the device changed since.
  function runChange(kind, label, command, successText, onDone) {
    if (!mutations || busy) return false
    var key = root.deviceKey
    var profile = root.uuid
    var id = mutations.enqueue(["ethernet"], kind, label, command, function(exitCode, output) {
      root.pendingKind = ""
      if (key === root.deviceKey && profile === root.uuid) {
        if (onDone) onDone(exitCode)
        if (exitCode === 0) root.setOutcome(successText, false)
        else root.setOutcome(Model.mutationErrorText(exitCode, output), true)
      }
      // Exit 10 (profile not written) keeps the draft as typed.
      if (key === root.deviceKey && profile === root.uuid && exitCode !== 10) root.resyncDraft = true
      root.refresh()
    })
    if (id === 0) return false
    pendingKind = kind
    // A new change supersedes the last apply's Undo.
    undoOffer = null
    setOutcome("", false)
    return true
  }

  function toggleConnection() {
    if (busy || !hasCable) return
    if (isConnected) runChange("disconnect", iface, Model.disconnectDeviceCommand(iface), "Disconnected.")
    else runChange("connect", iface, Model.connectDeviceCommand(iface), "Connected.")
  }

  function reconnect() {
    if (!profileActive) return
    runChange("reconnect", iface, Model.reconnectCommand(uuid, iface), "Reconnected.")
  }

  readonly property bool canSetPrimary: isConnected && profileActive && !isPrimary && !busy

  // Called by Panel.qml with the result of a route-metric change this
  // section requested.
  function showRouteOutcome(text, isError) {
    undoOffer = null
    setOutcome(text, isError)
  }

  // ---------- IPv4 draft ----------
  // formMode is the draft ("auto" = DHCP, "manual" = static). Mode buttons
  // only change the draft; nothing is written until an Apply.
  property string formMode: "auto"
  property string addressField: ""
  property string gatewayField: ""
  property string dnsField: ""
  property bool staticPanelOpen: false
  onStaticPanelOpenChanged: if (!staticPanelOpen) {
    manualEntryOpen = false
    profileList.cancelAdding()
  }
  property bool manualEntryOpen: false
  onManualEntryOpenChanged: if (manualEntryOpen) Qt.callLater(function() { addressInput.forceActiveFocus() })

  readonly property var staticCheck: Model.validateStaticFields({ address: addressField, gateway: gatewayField, dns: dnsField })
  readonly property bool canApply: staticCheck.valid
  readonly property var staticChanges: Model.ipv4ChangeSet(info, "manual", { address: addressField, gateway: gatewayField, dns: dnsField })
  // A switch to DHCP is drafted but not applied.
  readonly property bool dhcpPending: hasProfile && formMode === "auto" && Model.ipv4ChangeSet(info, "auto", {}).length > 0

  // Sets the draft values and the text fields together.
  function setFields(address, gateway, dns) {
    addressField = address
    gatewayField = gateway
    dnsField = dns
    addressInput.text = address
    gatewayInput.text = gateway
    dnsInput.text = dns
  }

  function seedStaticFields() {
    var seed = Model.staticFormDefaults(info)
    setFields(seed.address, seed.gateway, seed.dns)
  }

  // Resets the draft to the live profile (after a change completes, on
  // open, or when the profile changes).
  function syncDraftFromLive() {
    if (!hasProfile) { formMode = "auto"; return }
    if (liveManual) {
      formMode = "manual"
      seedStaticFields()
    } else if (!staticPanelOpen) {
      formMode = "auto"
    }
  }

  function selectMode(mode) {
    if (mode === "auto") {
      formMode = "auto"
      manualEntryOpen = false
      staticPanelOpen = false
      return
    }
    // A second click on "Static" while open closes it; the draft goes back
    // to the live method.
    if (staticPanelOpen) {
      staticPanelOpen = false
      manualEntryOpen = false
      if (!liveManual) formMode = "auto"
      return
    }
    if (formMode !== "manual") seedStaticFields()
    formMode = "manual"
    staticPanelOpen = true
  }

  // Called from ProfileList: fills the form from a saved profile and
  // applies it.
  function applyProfileToForm(profile) {
    if (busy) return
    formMode = "manual"
    setFields(profile.address || "", profile.gateway || "", profile.dns || "")
    applyDraft()
  }

  // The profile's IPv4 values from before the last apply, restorable
  // while that apply's result line counts down: { uuid, props }.
  property var undoOffer: null
  readonly property bool undoVisible: undoOffer !== null && undoOffer.uuid === uuid

  // Applies the draft. Writes only what differs from the live profile;
  // with a cable, the device picks it up right away (reapply, or one
  // activation), without one the profile is only saved.
  function applyDraft() {
    if (busy || !hasProfile) return
    if (formMode === "manual" && !canApply) return
    var props = Model.ipv4ChangeSet(info, formMode, { address: addressField, gateway: gatewayField, dns: dnsField })
    if (props.length === 0) {
      setOutcome(formMode === "auto" ? "Already using DHCP." : "These settings are already applied.", false)
      return
    }
    var snapshot = { uuid: uuid, props: Model.ipv4Snapshot(info) }
    var activate = hasCable
    var success = !activate ? "Saved. NetworkManager applies it when a cable is connected."
      : (formMode === "auto" ? "Switched to DHCP." : "Static IPv4 applied.")
    var wasManual = formMode === "manual"
    runChange("apply", connectionLabel(), Model.applyProfileCommand(uuid, iface, activate, props, profileActive ? uuid : ""), success, function(exitCode) {
      // No Undo after exit 10 (profile not written).
      if (exitCode !== 10 && exitCode !== 12) root.undoOffer = snapshot
      if (exitCode === 0 && wasManual) root.manualEntryOpen = false
    })
  }

  function undoApply() {
    if (!undoVisible || busy) return
    var snapshot = undoOffer
    runChange("undo", connectionLabel(), Model.applyProfileCommand(snapshot.uuid, iface, hasCable, snapshot.props, profileActive ? uuid : ""), "Previous IPv4 settings restored.")
  }

  function connectionLabel() { return info.connection || uuid }

  // The saved profile matching the live static config, if any.
  function findCurrentProfileName() {
    if (!liveManual) return ""
    var live = Model.validateStaticFields(Model.staticFormDefaults(info)).canonical
    var profiles = profileList.profiles || []
    for (var i = 0; i < profiles.length; i++) {
      var p = profiles[i]
      if (!p) continue
      var check = Model.validateStaticFields(p)
      if (check.valid && check.canonical.address === live.address && check.canonical.gateway === live.gateway && check.canonical.dns === live.dns) return p.name || ""
    }
    return ""
  }
  readonly property string currentProfileName: findCurrentProfileName()
  // Connection name and live method, e.g.
  // "Wired connection 1: Static (homelab-management)".
  readonly property string liveModeSummary: (info.connection ? info.connection + ": " : "")
    + (liveManual ? "Static" + (currentProfileName !== "" ? " (" + currentProfileName + ")" : "") : "DHCP")

  implicitWidth: column.implicitWidth
  implicitHeight: column.implicitHeight

  Column {
    id: column
    width: parent.width
    spacing: Style.space(12)

    // ---------- Hero: icon · name + status · primary/connect ----------
    Item {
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
            ? "Default traffic uses Ethernet: its " + (root.primaryFamily === "ipv6" ? "IPv6" : "IPv4") + " default route has the lower metric"
            : root.primaryTie ? "Both interfaces have equal-metric default routes. Click to prefer Ethernet (IPv4 and IPv6)"
            : "Prefer Ethernet for default traffic over Wi-Fi (IPv4 and IPv6)"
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
          Accessible.name: root.isPrimary ? "Ethernet is the primary interface" : "Set Ethernet as the primary interface"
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
          id: connectSwitch
          checked: root.isConnected
          busy: root.pendingKind === "connect" || root.pendingKind === "disconnect"
          enabled: root.hasCable && !root.busy
          foreground: root.bar.foreground
          Layout.alignment: Qt.AlignVCenter
          hasCursor: root.heroHasCursor("switch")
          Accessible.role: Accessible.CheckBox
          Accessible.name: "Ethernet connection"
          Accessible.checkable: true
          Accessible.checked: root.isConnected
          Accessible.onToggleAction: if (enabled) toggled()
          Accessible.onPressAction: if (enabled) toggled()
          onToggled: root.toggleConnection()

          PanelToolTip {
            visible: connectSwitch.containsMouse
            text: !root.hasCable ? "Plug in a cable first"
              : (root.isConnected ? "Disconnect" : "Connect")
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

        Text {
          textFormat: Text.PlainText
          text: "Ethernet" + (root.speedLabel !== "" ? " (" + root.speedLabel + ")" : "")
          color: root.bar.foreground
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.title
          font.bold: true
          elide: Text.ElideRight
          width: parent.width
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
      canReconnect: root.profileActive && !root.busy
      cursorItem: root.currentGroupId === "stats" ? root.cursorItem : -1
      editorCursorItem: root.currentGroupId === "ping-editor" ? root.cursorItem : -1
      onReconnectRequested: root.reconnect()
      onPingTargetSaveRequested: function(value) { root.pingTargetSaveRequested(value) }
      onLinkPingTargetsToggled: function(linked) { root.linkPingTargetsToggled(linked) }
    }

    // ---------- DHCP / Static IP ----------
    PanelSeparator {
      foreground: root.bar.foreground
    }

    // ---------- Result of the last change, with Undo after an apply ----------
    OutcomeLine {
      id: outcomeLine
      width: parent.width
      bar: root.bar
      undoVisible: root.undoVisible
      undoEnabled: !root.busy
      undoTooltip: "Restore the IPv4 settings from before this apply"
      undoAccessibleName: "Undo IPv4 apply"
      undoHasCursor: root.currentGroupId === "outcome"
      onUndoClicked: root.undoApply()
      onExpired: root.undoOffer = null
    }

    Column {
      width: parent.width
      spacing: Style.space(10)

      // Header + DHCP/Static row, spaced to match WifiSection's band-selector
      // block (see bandSection).
      Column {
        width: parent.width
        spacing: Style.space(6)

        PanelSectionHeader {
          text: "ETHERNET IPV4 CONFIGURATION"
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
        }

        Text {
          textFormat: Text.PlainText
          visible: !root.hasProfile && root.statusFresh
          text: root.info.ipv4_supported === "0" ? "Configure IPv4 on this connection's bridge or bond controller."
            : root.candidateCount < 0 ? "Couldn't establish a unique suitable wired profile. Connect once to select an active profile."
            : root.candidateCount > 1
            ? "Several saved wired profiles fit this adapter. Connect once so NetworkManager picks one; its IPv4 settings can then be edited here."
            : "Plug in a cable once so NetworkManager can create a wired profile."
          color: Qt.darker(root.bar.foreground, 1.4)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
          width: parent.width
        }

        // DHCP/Static buttons choose the draft; applying is separate.
        Row {
          visible: root.hasProfile
          width: parent.width
          spacing: Style.space(6)

          readonly property real cellWidth: (width - spacing) / 2

          Button {
            text: "DHCP"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            horizontalPadding: Style.spacing.controlPaddingX
            verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
            bordered: true
            width: parent.cellWidth
            active: root.formMode === "auto"
            hasCursor: root.currentGroupId === "mode" && root.cursorItem === 0
            Accessible.role: Accessible.Button
            tooltipText: root.liveModeSummary + (root.info.method !== "auto" ? "\nChoose DHCP, then Apply DHCP to switch." : "")
            Accessible.name: "IPv4 mode: DHCP"
            Accessible.description: tooltipText
            Accessible.checkable: true
            Accessible.checked: active
            Accessible.onPressAction: if (enabled) clicked()
            onClicked: root.selectMode("auto")
          }

          Button {
            text: "Static"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            horizontalPadding: Style.spacing.controlPaddingX
            verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
            bordered: true
            width: parent.cellWidth
            active: root.formMode === "manual"
            hasCursor: root.currentGroupId === "mode" && root.cursorItem === 1
            Accessible.role: Accessible.Button
            tooltipText: root.liveModeSummary + "\n" + (root.liveManual
              ? "Show saved profiles and manual entry."
              : "Choose a saved profile or enter settings, then Apply.")
            Accessible.name: "IPv4 mode: Static"
            Accessible.description: tooltipText
            Accessible.checkable: true
            Accessible.checked: active
            Accessible.onPressAction: if (enabled) clicked()
            onClicked: root.selectMode("manual")
          }
        }
      }

      // A drafted switch to DHCP, waiting for an explicit Apply.
      Button {
        visible: root.dhcpPending
        text: root.pendingKind === "apply" ? "Applying…" : "Apply DHCP"
        tooltipText: "Switch this profile to DHCP"
        fontSize: Style.font.bodySmall
        foreground: root.bar.foreground
        fontFamily: root.bar.fontFamily
        horizontalPadding: Style.spacing.controlPaddingX
        verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
        bordered: true
        width: parent.width
        enabled: !root.busy
        hasCursor: root.currentGroupId === "dhcp-apply"
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.description: tooltipText
        Accessible.onPressAction: if (enabled) clicked()
        onClicked: root.applyDraft()
      }

      Item {
        id: staticFormClip
        width: parent.width
        clip: true
        visible: height > 0
        height: (root.hasProfile && root.staticPanelOpen) ? staticForm.implicitHeight : 0

        Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Column {
          id: staticForm
          width: parent.width
          spacing: Style.space(10)

          ProfileList {
            id: profileList
            width: parent.width
            bar: root.bar
            busy: root.busy
            currentAddress: root.addressField
            currentGateway: root.gatewayField
            currentDns: root.dnsField
            onApplyRequested: function(profile) { root.applyProfileToForm(profile) }
            cursorRowIndex: root.currentGroupId.indexOf("profile:") === 0 ? profileList.indexForName(root.currentGroupId.substring(8)) : -1
            cursorRowItem: root.cursorItem
            addToggleHasCursor: root.currentGroupId === "add-profile"
          }

          PanelSeparator {
            foreground: root.bar.foreground
          }

          // Reveals the raw address/gateway/DNS fields.
          Button {
            visible: !root.manualEntryOpen
            text: "Enter manually…"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            horizontalPadding: Style.spacing.controlPaddingX
            verticalPadding: Style.spacing.controlPaddingY
            bordered: true
            width: parent.width
            hasCursor: root.currentGroupId === "manual-toggle"
            Accessible.role: Accessible.Button
            Accessible.name: "Enter static IPv4 settings manually"
            Accessible.onPressAction: if (enabled) clicked()
            onClicked: root.manualEntryOpen = true
          }

          Item {
            id: manualEntryClip
            width: parent.width
            clip: true
            visible: height > 0
            height: root.manualEntryOpen ? manualEntryForm.implicitHeight : 0

            Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

            Column {
              id: manualEntryForm
              width: parent.width
              spacing: Style.space(10)

              TextField {
                id: addressInput
                width: parent.width
                placeholderText: "IP address/prefix (e.g. 192.168.1.50/24)"
                font.pixelSize: Style.font.bodySmall
                foreground: root.bar.foreground
                horizontalPadding: Style.spacing.controlGap
                verticalPadding: Style.spacing.controlPaddingY
                Accessible.name: "IPv4 address and prefix"
                Accessible.description: addressInput.text.trim() !== "" ? root.staticCheck.errors.address : ""
                onTextChanged: root.addressField = text
                onAccepted: root.applyDraft()
                Keys.onEscapePressed: root.manualEntryOpen = false
              }

              FieldError {
                text: addressInput.text.trim() !== "" ? root.staticCheck.errors.address : ""
              }

              TextField {
                id: gatewayInput
                width: parent.width
                placeholderText: "Gateway (optional)"
                font.pixelSize: Style.font.bodySmall
                foreground: root.bar.foreground
                horizontalPadding: Style.spacing.controlGap
                verticalPadding: Style.spacing.controlPaddingY
                Accessible.name: "Gateway"
                Accessible.description: gatewayInput.text.trim() !== "" ? root.staticCheck.errors.gateway : ""
                onTextChanged: root.gatewayField = text
                onAccepted: root.applyDraft()
                Keys.onEscapePressed: root.manualEntryOpen = false
              }

              FieldError {
                text: gatewayInput.text.trim() !== "" ? root.staticCheck.errors.gateway : ""
              }

              TextField {
                id: dnsInput
                width: parent.width
                placeholderText: "DNS servers (optional, space or comma separated)"
                font.pixelSize: Style.font.bodySmall
                foreground: root.bar.foreground
                horizontalPadding: Style.spacing.controlGap
                verticalPadding: Style.spacing.controlPaddingY
                Accessible.name: "DNS servers"
                Accessible.description: dnsInput.text.trim() !== "" ? root.staticCheck.errors.dns : ""
                onTextChanged: root.dnsField = text
                onAccepted: root.applyDraft()
                Keys.onEscapePressed: root.manualEntryOpen = false
              }

              FieldError {
                text: dnsInput.text.trim() !== "" ? root.staticCheck.errors.dns : ""
              }

              Button {
                text: root.pendingKind === "apply" ? "Applying…"
                  : (root.canApply && root.staticChanges.length === 0 && root.liveManual ? "Already applied" : "Apply")
                fontSize: Style.font.bodySmall
                foreground: root.bar.foreground
                fontFamily: root.bar.fontFamily
                horizontalPadding: Style.spacing.controlPaddingX
                verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
                bordered: true
                width: parent.width
                enabled: root.canApply && root.staticChanges.length > 0 && !root.busy
                Accessible.role: Accessible.Button
                Accessible.name: text
                Accessible.onPressAction: if (enabled) clicked()
                onClicked: root.applyDraft()
              }
            }
          }
        }
      }
    }
  }

  // Inline validation message under a form field; empty text hides it.
  component FieldError: Text {
    textFormat: Text.PlainText
    visible: text !== ""
    color: root.bar.urgent
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.caption
    wrapMode: Text.WordWrap
    width: parent ? parent.width : 0
  }

  // True while a static-IP field is focused; used by Panel.qml's
  // PanelKeyCatcher.blocked. Static fields count only while manualEntryOpen.
  readonly property bool anyFieldFocused: (root.staticPanelOpen && ((root.manualEntryOpen && (addressInput.activeFocus || gatewayInput.activeFocus || dnsInput.activeFocus)) || profileList.anyFieldFocused)) || statsGrid.anyFieldFocused
}
