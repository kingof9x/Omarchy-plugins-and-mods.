import QtQuick
import QtQuick.Controls
import Quickshell.Networking
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

// Nearby-network scanning, joining, and forgetting. Uses Quickshell's
// reactive WifiDevice/WifiNetwork objects (network.connect(),
// network.connectWithPsk(), network.forget()). Rows hold the live
// WifiNetwork objects, and every action is bound to the object it was
// started on.
Item {
  id: root

  required property QtObject bar
  // The WifiDevice found by the owning WifiSection, or null when there's no
  // Wi-Fi adapter.
  property var device: null
  property bool active: false
  // True while the owning section has an nmcli change in flight; rows
  // don't start actions meanwhile.
  property bool blocked: false
  // Key of the row under the keyboard cursor, or "" (set by WifiSection
  // from Panel.qml's central cursor controller).
  property string cursorKey: ""
  onCursorKeyChanged: if (cursorKey !== "") Qt.callLater(function() {
    var i = root.indexForKey(root.cursorKey)
    if (i >= 0) networkListView.positionViewAtIndex(i, ListView.Contain)
  })

  // Keyboard-cursor entry points, by row key.
  function activateByKey(key) {
    var row = wifiNetworks[indexForKey(key)]
    if (row) activateRow(row)
  }
  function forgetByKey(key) {
    var row = wifiNetworks[indexForKey(key)]
    if (row) requestForget(row)
  }

  readonly property var networkObjects: device && device.networks ? device.networks.values : []
  // Rows (Model.wifiRows), sorted connected/known-first; the list is capped
  // to this many rows tall and scrolls for the rest.
  property var wifiNetworks: []
  readonly property int visibleRowCount: 5
  // Set by WifiSection to grow the list to match the Ethernet column's
  // height in two-column mode.
  property real extraHeight: 0
  readonly property real listSpacing: Style.space(8)
  readonly property real listRowEstimate: Style.font.bodySmall + Style.font.caption + Style.space(1) + listSpacing
  readonly property real listNaturalHeight: Math.min(networkListView.contentHeight, listRowEstimate * visibleRowCount - listSpacing)
  readonly property real listRenderHeight: Math.min(networkListView.contentHeight, listNaturalHeight + extraHeight)
  // This component's height with no stretch applied (used by WifiSection).
  readonly property real unstretchedImplicitHeight: wifiNetworks.length === 0
    ? sectionHeaderItem.implicitHeight + column.spacing + emptyStateText.implicitHeight
    : sectionHeaderItem.implicitHeight + column.spacing + listNaturalHeight

  // At most one action at a time, bound to the WifiNetwork it started on.
  property var actionNetwork: null
  property string actionKey: ""
  property string actionKind: ""  // "connect" | "disconnect" | "forget"
  property string failureKey: ""
  property string failureReason: ""
  readonly property bool busy: actionKind !== ""

  // The row expanded into password entry, by key.
  property string passwordKey: ""
  property string passwordText: ""
  // Set/cleared by the open row delegate's TextField.
  property bool passwordFieldHasFocus: false
  readonly property bool anyFieldFocused: passwordKey !== "" && passwordFieldHasFocus

  // Forget and disconnect need a second press on the same row within 4s.
  property string armedKey: ""
  property string armedKind: ""  // "forget" | "disconnect"
  Timer {
    id: armTimer
    interval: 4000
    onTriggered: { root.armedKey = ""; root.armedKind = "" }
  }
  function arm(key, kind) {
    if (root.armedKey === key && root.armedKind === kind) {
      root.armedKey = ""
      root.armedKind = ""
      armTimer.stop()
      return true
    }
    root.armedKey = key
    root.armedKind = kind
    armTimer.restart()
    return false
  }

  readonly property var connectionFailReasons: ({
    NoSecrets: ConnectionFailReason.NoSecrets,
    WifiAuthTimeout: ConnectionFailReason.WifiAuthTimeout,
    WifiNetworkLost: ConnectionFailReason.WifiNetworkLost,
    WifiClientDisconnected: ConnectionFailReason.WifiClientDisconnected,
    WifiClientFailed: ConnectionFailReason.WifiClientFailed
  })

  implicitWidth: column.implicitWidth
  implicitHeight: column.implicitHeight

  // Tracks which device this instance turned scanning on for, so it can
  // release exactly that one.
  property var scannerDevice: null

  function setScannerEnabled(enabled) {
    var nextDevice = root.active ? root.device : null
    if (scannerDevice && scannerDevice !== nextDevice) scannerDevice.scannerEnabled = false
    scannerDevice = nextDevice
    if (scannerDevice) scannerDevice.scannerEnabled = enabled
  }

  Component.onDestruction: if (scannerDevice) scannerDevice.scannerEnabled = false

  onActiveChanged: {
    setScannerEnabled(active)
    if (active) {
      syncWifiNetworks()
      // Resets scroll position to the top on reopen.
      Qt.callLater(function() { networkListView.positionViewAtBeginning() })
    } else {
      cancelPasswordPrompt()
      armedKey = ""
      armedKind = ""
    }
  }
  onDeviceChanged: {
    setScannerEnabled(root.active)
    if (actionNetwork) settleAction("Adapter changed")
    cancelPasswordPrompt()
  }
  onNetworkObjectsChanged: syncWifiNetworks()

  // Re-sorts every 3s while shown.
  Timer {
    interval: 3000
    running: root.active
    repeat: true
    onTriggered: root.syncWifiNetworks()
  }

  function syncWifiNetworks() {
    var networks = networkObjects || []
    if (actionNetwork && !containsNetwork(networks, actionNetwork)) settleAction("Network disappeared")
    if (!active) return
    var rows = Model.sortWifiRows(Model.wifiRows(networks))
    var focusedKey = anyFieldFocused ? passwordKey : ""
    var editorState = focusedKey !== "" && networkListView.currentItem ? networkListView.currentItem.passwordEditorState() : null
    var changes = Model.wifiRowChanges(wifiNetworks, rows)
    for (var i = 0; i < changes.length; i++) {
      var change = changes[i]
      if (change.kind === "insert") networkRows.insert(change.index, { key: change.row.key, network: change.row.network })
      else if (change.kind === "move") networkRows.move(change.from, change.index, 1)
      else if (change.kind === "update") networkRows.setProperty(change.index, "network", change.row.network)
      else if (change.kind === "remove") networkRows.remove(change.index, change.count)
    }
    wifiNetworks = rows
    if (passwordKey !== "" && indexForKey(passwordKey) < 0) cancelPasswordPrompt()
    if (focusedKey !== "") Qt.callLater(function() {
      if (root.active && root.passwordKey === focusedKey && networkListView.currentItem)
        networkListView.currentItem.focusPasswordPrompt(editorState)
    })
  }

  function containsNetwork(networks, network) {
    for (var i = 0; i < networks.length; i++) if (networks[i] === network) return true
    return false
  }

  function indexForKey(key) {
    for (var i = 0; i < wifiNetworks.length; i++) if (wifiNetworks[i].key === key) return i
    return -1
  }

  function requiresCredentials(security) {
    return Model.requiresCredentials(security, WifiSecurityType.Open, WifiSecurityType.Owe)
  }

  function canForgetNetwork(row) {
    return Model.canForgetNetwork(row.network)
  }

  function openPasswordPrompt(key) {
    if (passwordKey !== key) passwordText = ""
    passwordKey = key
  }

  function cancelPasswordPrompt() {
    passwordKey = ""
    passwordText = ""
    passwordFieldHasFocus = false
  }

  function runNetworkAction(kind, row, callback) {
    if (actionKind !== "" || blocked || !row || !row.network) return false
    actionNetwork = row.network
    actionKey = row.key
    actionKind = kind
    failureKey = ""
    failureReason = ""
    actionTimeout.restart()
    try {
      callback(row.network)
      checkActionCompletion()
      return true
    } catch (error) {
      settleAction("Couldn't start the network action.", false)
      return false
    }
  }

  function clearNetworkAction() {
    actionTimeout.stop()
    if (actionKind === "connect") cancelPasswordPrompt()
    failureKey = ""
    failureReason = ""
    actionNetwork = null
    actionKey = ""
    actionKind = ""
  }

  // Ends the current action as failed, with reason shown on its row.
  function settleAction(reason, clearDraft) {
    if (actionKind === "") return
    actionTimeout.stop()
    failureKey = actionKey
    failureReason = reason
    if (clearDraft !== false) passwordText = ""
    actionNetwork = null
    actionKey = ""
    actionKind = ""
  }

  function checkActionCompletion() {
    var n = actionNetwork
    if (!n || actionKind === "") return
    if (actionKind === "connect" && n.connected) clearNetworkAction()
    else if (actionKind === "disconnect" && !n.connected && !n.stateChanging) clearNetworkAction()
    else if (actionKind === "forget" && !n.known && !n.stateChanging) clearNetworkAction()
  }

  // Completion and failure for the one network with an action in flight,
  // independent of which rows are currently on screen.
  Connections {
    target: root.actionNetwork
    ignoreUnknownSignals: true
    function onConnectedChanged() { root.checkActionCompletion() }
    function onKnownChanged() { root.checkActionCompletion() }
    function onStateChangingChanged() { root.checkActionCompletion() }
    function onConnectionFailed(reason) {
      var n = root.actionNetwork
      if (!n || root.actionKind !== "connect") return
      var key = root.actionKey
      var needsCredentials = root.requiresCredentials(n.security)
      root.settleAction(Model.networkFailureReason(reason, needsCredentials, root.connectionFailReasons))
      if (Model.shouldRepromptPassphrase(reason, needsCredentials, root.connectionFailReasons)) root.openPasswordPrompt(key)
    }
  }

  function connectWithPassphrase(row, passphrase) {
    var started = runNetworkAction("connect", row, function(network) { network.connectWithPsk(passphrase) })
    // The prompt stays open showing "Connecting…"; the text is dropped
    // from the field model once handed over.
    if (started) passwordText = ""
  }

  function requestForget(row) {
    if (busy || blocked || !row || !canForgetNetwork(row)) return
    if (!arm(row.key, "forget")) return
    runNetworkAction("forget", row, function(network) { network.forget() })
  }

  // connected -> disconnect (second press); needs credentials -> password
  // prompt; else connect.
  function activateRow(row) {
    if (busy || blocked || !row || !row.network) return
    var n = row.network
    if (n.connected) {
      if (arm(row.key, "disconnect")) runNetworkAction("disconnect", row, function(net) { net.disconnect() })
      return
    }
    if (requiresCredentials(n.security) && !n.known) { openPasswordPrompt(row.key); return }
    runNetworkAction("connect", row, function(net) { net.connect() })
  }

  Timer {
    id: actionTimeout
    interval: 30000
    repeat: false
    onTriggered: {
      var kind = root.actionKind
      root.settleAction(kind === "connect" ? "Timed out connecting"
        : kind === "disconnect" ? "Timed out disconnecting" : "Timed out forgetting")
    }
  }

  ListModel { id: networkRows }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(8)

    PanelSectionHeader {
      id: sectionHeaderItem
      text: {
        if (!Networking.wifiEnabled) return "NEARBY NETWORKS"
        if (root.device && root.device.scannerEnabled && root.wifiNetworks.length === 0) return "NEARBY NETWORKS (SCANNING…)"
        if (root.wifiNetworks.length > root.visibleRowCount) return "NEARBY NETWORKS (" + root.wifiNetworks.length + ")"
        return "NEARBY NETWORKS"
      }
      foreground: root.bar.foreground
      fontFamily: root.bar.fontFamily
    }

    Text {
      id: emptyStateText
      textFormat: Text.PlainText
      visible: root.wifiNetworks.length === 0
      text: !Networking.wifiEnabled ? "Wi-Fi is off." : (root.device ? "Scanning for networks…" : "No Wi-Fi adapter.")
      color: Qt.darker(root.bar.foreground, 1.4)
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.bodySmall
    }

    ListView {
      id: networkListView
      width: parent.width
      height: root.listRenderHeight
      spacing: root.listSpacing
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentHeight > height
      visible: root.wifiNetworks.length > 0

      ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

      model: networkRows
      currentIndex: root.indexForKey(root.passwordKey)

      delegate: Item {
        id: rowWrap
        required property var network
        required property string key
        required property int index
        width: ListView.view.width
        height: rowColumn.implicitHeight

        readonly property var row: ({ key: rowWrap.key, network: rowWrap.network })
        // Live object: these update as NetworkManager reports changes.
        readonly property var net: network
        readonly property bool connected: !!(net && net.connected)
        readonly property bool known: !!(net && net.known)
        readonly property int signal: net ? Math.round((net.signalStrength || 0) * 100) : 0
        readonly property bool needsCredentials: !!net && root.requiresCredentials(net.security) && !known
        readonly property bool canForget: known && !connected
        readonly property bool isBusy: root.actionKind !== "" && root.actionKey === key
        readonly property bool isFailed: root.failureReason !== "" && root.failureKey === key
        readonly property bool isPasswordOpen: root.passwordKey !== "" && root.passwordKey === key
        readonly property bool isArmed: root.armedKey === key
        readonly property bool hasCursor: root.cursorKey === key

        function passwordEditorState() {
          return { cursor: passwordInput.cursorPosition, start: passwordInput.selectionStart, end: passwordInput.selectionEnd }
        }
        function focusPasswordPrompt(state) { passwordInput.focusPrompt(state) }

        Rectangle {
          anchors.fill: rowColumn
          anchors.margins: -Style.space(6)
          radius: Style.cornerRadius
          visible: rowWrap.hasCursor
          color: Style.hoverFillFor(root.bar.foreground, Commons.Color.accent)
        }

        readonly property string subtitle: {
          if (isBusy) {
            if (root.actionKind === "connect") return "Connecting…"
            if (root.actionKind === "disconnect") return "Disconnecting…"
            return "Forgetting…"
          }
          if (isArmed) return root.armedKind === "forget" ? "Press again to forget" : "Press again to disconnect"
          if (isFailed) return root.failureReason
          if (connected) return "Connected"
          if (known) return "Saved"
          return ""
        }

        Column {
          id: rowColumn
          width: parent.width
          spacing: Style.space(6)

        Item {
          width: parent.width
          implicitHeight: Math.max(icon.implicitHeight, labels.implicitHeight, actions.implicitHeight)

          Text {
            id: icon
            textFormat: Text.PlainText
            text: Model.wifiIconFor(rowWrap.signal)
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.title
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Row {
            id: actions
            spacing: Style.space(4)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            PanelActionButton {
              visible: rowWrap.needsCredentials
              iconText: "󰌾"
              tooltipText: "Requires a password"
              foreground: Qt.darker(root.bar.foreground, 1.4)
              fontFamily: root.bar.fontFamily
              enabled: false
              Accessible.role: Accessible.StaticText
              Accessible.name: "Requires a password"
            }

            PanelActionButton {
              visible: rowWrap.canForget
              iconText: rowWrap.isArmed && root.armedKind === "forget" ? "󰆴" : "󰅙"
              tooltipText: rowWrap.isArmed && root.armedKind === "forget" ? "Click again to forget" : "Forget network"
              foreground: rowWrap.isArmed && root.armedKind === "forget" ? root.bar.urgent : root.bar.foreground
              hoverColor: root.bar.urgent
              fontFamily: root.bar.fontFamily
              enabled: !root.busy && !root.blocked
              Accessible.role: Accessible.Button
              Accessible.name: (rowWrap.isArmed && root.armedKind === "forget" ? "Confirm forget " : "Forget ") + (rowWrap.net && rowWrap.net.name ? rowWrap.net.name : "hidden network")
              Accessible.onPressAction: if (enabled) clicked()
              onClicked: root.requestForget(rowWrap.row)
            }
          }

          Column {
            id: labels
            anchors.left: icon.right
            anchors.leftMargin: Style.space(10)
            anchors.right: actions.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(1)

            Text {
              textFormat: Text.PlainText
              text: (rowWrap.net && rowWrap.net.name) || "(hidden network)"
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: rowWrap.connected
              elide: Text.ElideRight
              width: parent.width
            }
            Text {
              textFormat: Text.PlainText
              visible: rowWrap.subtitle !== ""
              text: rowWrap.subtitle
              color: rowWrap.isFailed || rowWrap.isArmed ? root.bar.urgent : Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              width: parent.width
            }
          }

          MouseArea {
            anchors.left: parent.left
            anchors.right: actions.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            enabled: !root.busy && !root.blocked
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: ((rowWrap.net && rowWrap.net.name) || "Hidden network") + (rowWrap.subtitle !== "" ? ", " + rowWrap.subtitle : "")
            Accessible.onPressAction: if (enabled) root.activateRow(rowWrap.row)
            onClicked: root.activateRow(rowWrap.row)
          }
        }

        Item {
          id: passwordClip
          width: parent.width
          clip: true
          height: rowWrap.isPasswordOpen ? passwordForm.implicitHeight : 0
          visible: height > 0

          Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

          Connections {
            target: rowWrap
            function onIsPasswordOpenChanged() {
              if (rowWrap.isPasswordOpen) Qt.callLater(passwordInput.focusPrompt)
            }
          }

          Row {
            id: passwordForm
            width: parent.width
            spacing: Style.space(6)

            TextField {
              id: passwordInput
              function focusPrompt(state) {
                if (!rowWrap.isPasswordOpen) return
                forceActiveFocus()
                root.passwordFieldHasFocus = activeFocus
                if (state) {
                  cursorPosition = state.cursor
                  if (state.start !== state.end) {
                    if (state.cursor === state.start) select(state.end, state.start)
                    else select(state.start, state.end)
                  }
                }
              }
              Component.onCompleted: if (rowWrap.isPasswordOpen) Qt.callLater(focusPrompt)
              width: parent.width - connectBtn.width - cancelBtn.width - parent.spacing * 2
              placeholderText: "Password"
              echoMode: TextInput.Password
              font.pixelSize: Style.font.bodySmall
              foreground: root.bar.foreground
              horizontalPadding: Style.spacing.controlGap
              verticalPadding: Style.spacing.controlPaddingY
              Accessible.name: "Password for " + (rowWrap.net && rowWrap.net.name ? rowWrap.net.name : "hidden network")
              text: rowWrap.isPasswordOpen ? root.passwordText : ""
              onTextEdited: if (rowWrap.isPasswordOpen) root.passwordText = text
              onAccepted: if (root.passwordText.length > 0) root.connectWithPassphrase(rowWrap.row, root.passwordText)
              onActiveFocusChanged: if (rowWrap.isPasswordOpen) root.passwordFieldHasFocus = activeFocus
              Keys.onEscapePressed: root.cancelPasswordPrompt()
            }

            PanelActionButton {
              id: connectBtn
              iconText: "󰄬"
              tooltipText: "Connect"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              enabled: root.passwordText.length > 0 && !root.busy && !root.blocked
              Accessible.role: Accessible.Button
              Accessible.name: "Connect"
              Accessible.onPressAction: if (enabled) clicked()
              onClicked: root.connectWithPassphrase(rowWrap.row, root.passwordText)
            }

            PanelActionButton {
              id: cancelBtn
              iconText: "󰅙"
              tooltipText: "Cancel"
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              Accessible.role: Accessible.Button
              Accessible.name: "Cancel password entry"
              Accessible.onPressAction: if (enabled) clicked()
              onClicked: root.cancelPasswordPrompt()
            }
          }
        }
        }
      }
    }
  }
}
