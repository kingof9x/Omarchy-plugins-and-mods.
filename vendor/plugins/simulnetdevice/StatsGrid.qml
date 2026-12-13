import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

// Ping / packet loss / throughput / IP / gateway grid for one interface.
// Each instance owns its own throughput+ping sample history.
Item {
  id: root

  required property QtObject bar
  // Parsed key/value status for this interface: iface, ip, prefix, gateway,
  // rx_bytes, tx_bytes, internet_ping_ms.
  property var info: ({})
  property bool visibleGrid: true

  property real prevRxBytes: 0
  property real prevTxBytes: 0
  property real prevSampleTime: 0
  property string prevIface: ""
  property real downloadRate: 0
  property real uploadRate: 0
  property var internetPingSamples: []
  property real internetPingLatency: -1
  property int internetPingPacketLoss: 0
  readonly property int pingHistoryWindow: 24
  readonly property int pingAverageWindow: 5
  readonly property bool hasInternetPing: internetPingSamples.length > 0
  readonly property bool pingUnavailable: info.ping_error === "1"
  readonly property bool hasTransferStats: info.rx_bytes !== undefined

  // True while the most recent sustainedLossThreshold pings all went
  // unanswered; the section shows a Reconnect button meanwhile.
  readonly property int sustainedLossThreshold: 5  // ~15s at the 3s poll interval
  readonly property bool noReplies: Model.isSustainedPingLoss(internetPingSamples, sustainedLossThreshold)
  // Set by the owning section: whether a reconnect can be offered now.
  property bool canReconnect: false
  signal reconnectRequested()

  // ---------- Keyboard cursor ----------
  // The owning section's "stats" group: the ping-target gear, copy IP,
  // copy gateway, and Reconnect when shown. cursorItem is -1 unless the
  // cursor is on this group.
  property int cursorItem: -1
  readonly property var navItems: {
    var items = ["ping-target"]
    if (root.info.ip) items.push("copy-ip")
    if (root.info.gateway) items.push("copy-gateway")
    if (root.showReconnect) items.push("reconnect")
    return items
  }
  readonly property string cursorId: cursorItem >= 0 && cursorItem < navItems.length ? navItems[cursorItem] : ""
  readonly property bool showReconnect: root.noReplies && root.canReconnect

  // The owning section's "ping-editor" group, present while the editor is
  // open: the shared toggle, the target field, Save, and Cancel.
  // editorCursorItem is -1 unless the cursor is on this group.
  property int editorCursorItem: -1
  readonly property var editorNavItems: ["link", "field", "save", "cancel"]
  readonly property string editorCursorId: editorCursorItem >= 0 && editorCursorItem < editorNavItems.length ? editorNavItems[editorCursorItem] : ""

  function editorNavActivate(item) {
    var id = item >= 0 && item < editorNavItems.length ? editorNavItems[item] : ""
    if (id === "link") root.linkPingTargetsToggled(!root.linkPingTargets)
    else if (id === "field") pingTargetInput.forceActiveFocus()
    else if (id === "save") root.savePingTarget()
    else if (id === "cancel") root.cancelPingTargetEdit()
  }

  function navActivate(item) {
    var id = item >= 0 && item < navItems.length ? navItems[item] : ""
    if (id === "ping-target") root.editingPingTarget ? root.cancelPingTargetEdit() : root.openPingTargetEditor()
    else if (id === "copy-ip") root.copyToClipboard(root.info.ip + "/" + root.info.prefix)
    else if (id === "copy-gateway") root.copyToClipboard(root.info.gateway)
    else if (id === "reconnect") root.reconnectRequested()
  }

  // ---------- Ping target ----------
  property string pingTarget: Model.DEFAULT_PING_TARGET
  property bool linkPingTargets: true
  property bool editingPingTarget: false
  property string pingTargetDraft: ""
  readonly property string pingTargetDraftError: Model.pingTargetError(pingTargetDraft)
  readonly property bool pingTargetValid: pingTargetDraftError === ""
  // Used by the owning section's anyFieldFocused, same convention as
  // ProfileList.qml/WifiScanList.qml's own anyFieldFocused.
  readonly property bool anyFieldFocused: editingPingTarget && pingTargetInput.activeFocus
  signal pingTargetSaveRequested(string value)
  signal linkPingTargetsToggled(bool linked)

  function openPingTargetEditor() {
    pingTargetDraft = pingTarget
    editingPingTarget = true
  }
  function cancelPingTargetEdit() {
    editingPingTarget = false
  }
  function savePingTarget() {
    if (!pingTargetValid) return
    pingTargetSaveRequested(Model.canonicalPingTarget(pingTargetDraft))
    editingPingTarget = false
  }

  // Updates an already-open editor after a linked edit from the sibling
  // section, and clears ping history.
  onPingTargetChanged: {
    pingTargetDraft = pingTarget
    resetPingHistory()
  }

  implicitHeight: visibleGrid ? contentColumn.implicitHeight : 0
  visible: visibleGrid

  onInfoChanged: {
    var t = Model.throughputState({
      prevIface: prevIface, prevRxBytes: prevRxBytes, prevTxBytes: prevTxBytes,
      prevSampleTime: prevSampleTime, downloadRate: downloadRate, uploadRate: uploadRate
    }, info, Date.now() / 1000)
    prevIface = t.prevIface
    prevRxBytes = t.prevRxBytes
    prevTxBytes = t.prevTxBytes
    prevSampleTime = t.prevSampleTime
    downloadRate = t.downloadRate
    uploadRate = t.uploadRate

    var p = Model.pingLatencyState({ internetPingSamples: internetPingSamples }, info, pingHistoryWindow, pingAverageWindow)
    internetPingSamples = p.internetPingSamples
    internetPingLatency = p.internetPingLatency
    internetPingPacketLoss = p.internetPingPacketLoss

  }

  function resetPingHistory() {
    internetPingSamples = []
    internetPingLatency = -1
    internetPingPacketLoss = 0
  }

  // Clears throughput and ping history.
  function reset() {
    prevIface = ""
    prevRxBytes = 0
    prevTxBytes = 0
    prevSampleTime = 0
    downloadRate = 0
    uploadRate = 0
    resetPingHistory()
  }

  function copyToClipboard(value) {
    if (!value) return
    Quickshell.execDetached(["wl-copy", "--", String(value)])
  }

  Column {
    id: contentColumn
    width: parent.width
    spacing: Style.space(8)

    GridLayout {
      id: grid
      width: parent.width
      columns: 4
      columnSpacing: Style.space(20)
      rowSpacing: Style.spacing.labelGap

      RowLayout {
        spacing: Style.space(2)

        InfoLabel { text: "Ping" }
        PanelActionButton {
          iconText: "󰒓"
          tooltipText: "Ping target"
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          hasCursor: root.cursorId === "ping-target"
          Accessible.role: Accessible.Button
          Accessible.name: root.editingPingTarget ? "Close ping target settings" : "Ping target settings"
          Accessible.onPressAction: if (enabled) clicked()
          onClicked: root.editingPingTarget ? root.cancelPingTargetEdit() : root.openPingTargetEditor()
        }
      }
      DetailValue {
        text: root.pingUnavailable ? "Unavailable" : Model.formatPingLatency(root.internetPingLatency, root.hasInternetPing)
        tooltipText: root.pingUnavailable ? "Check that iputils ping is installed and permitted." : ""
        color: root.internetPingPacketLoss > 0 ? root.bar.urgent : root.bar.foreground
      }
      InfoLabel { text: "Packet Loss" }
      DetailValue {
        text: Model.formatPacketLoss(root.internetPingPacketLoss, root.hasInternetPing)
        color: root.internetPingPacketLoss > 0 ? root.bar.urgent : root.bar.foreground
      }

      InfoLabel { text: "Receiving" }
      DetailValue { text: root.hasTransferStats ? Model.formatRate(root.downloadRate) : "--" }
      InfoLabel { text: "Sending" }
      DetailValue { text: root.hasTransferStats ? Model.formatRate(root.uploadRate) : "--" }

      InfoLabel { text: "Downloaded" }
      DetailValue { text: root.hasTransferStats ? Model.formatBytes(parseFloat(root.info.rx_bytes || "0")) : "--" }
      InfoLabel { text: "Uploaded" }
      DetailValue { text: root.hasTransferStats ? Model.formatBytes(parseFloat(root.info.tx_bytes || "0")) : "--" }

      InfoLabel { text: "IP Address" }
      DetailValue {
        text: root.info.ip && root.info.prefix ? root.info.ip + "/" + root.info.prefix : "--"
        copyable: !!root.info.ip
        tooltipText: "Copy IP"
        hasCursor: root.cursorId === "copy-ip"
      }
      InfoLabel { text: "Gateway" }
      DetailValue {
        text: root.info.gateway || "--"
        copyable: !!root.info.gateway
        tooltipText: "Copy gateway"
        hasCursor: root.cursorId === "copy-gateway"
      }
    }

    // Shown while the ping target hasn't answered for ~15s.
    Item {
      width: parent.width
      visible: root.noReplies
      implicitHeight: Math.max(noRepliesText.implicitHeight, reconnectButton.visible ? reconnectButton.implicitHeight : 0)

      Text {
        id: noRepliesText
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.right: reconnectButton.visible ? reconnectButton.left : parent.right
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        text: "No replies from " + root.pingTarget + " for " + (root.sustainedLossThreshold * 3) + "s."
        color: root.bar.urgent
        wrapMode: Text.WordWrap
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.caption
      }

      Button {
        id: reconnectButton
        visible: root.showReconnect
        text: "Reconnect"
        tooltipText: "Re-activate this connection's profile on this interface"
        fontSize: Style.font.caption
        foreground: root.bar.foreground
        fontFamily: root.bar.fontFamily
        horizontalPadding: Style.spacing.controlPaddingX
        verticalPadding: Style.spacing.controlPaddingY
        bordered: true
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        hasCursor: root.cursorId === "reconnect"
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.description: tooltipText
        Accessible.onPressAction: if (enabled) clicked()
        onClicked: root.reconnectRequested()
      }
    }

    // Ping-target editor: collapsed unless the gear next to "Ping" is toggled.
    Item {
      id: pingTargetEditorClip
      width: parent.width
      clip: true
      visible: height > 0
      height: root.editingPingTarget ? pingTargetEditor.implicitHeight : 0

      Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

      Column {
        id: pingTargetEditor
        width: parent.width
        spacing: Style.space(8)

        Row {
          spacing: Style.space(6)

          ToggleSwitch {
            checked: root.linkPingTargets
            foreground: root.bar.foreground
            hasCursor: root.editorCursorId === "link"
            Accessible.role: Accessible.CheckBox
            Accessible.name: "Shared ping target"
            Accessible.checkable: true
            Accessible.checked: root.linkPingTargets
            Accessible.onToggleAction: root.linkPingTargetsToggled(!root.linkPingTargets)
            Accessible.onPressAction: root.linkPingTargetsToggled(!root.linkPingTargets)
            onToggled: root.linkPingTargetsToggled(!root.linkPingTargets)
          }
          // Text badge showing the toggle's on/off state.
          Text {
            textFormat: Text.PlainText
            text: root.linkPingTargets ? "On" : "Off"
            anchors.verticalCenter: parent.verticalCenter
            color: root.linkPingTargets ? Commons.Color.accent : Qt.darker(root.bar.foreground, 1.4)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }
          Text {
            textFormat: Text.PlainText
            text: "Shared Ping-target"
            anchors.verticalCenter: parent.verticalCenter
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          TextField {
            id: pingTargetInput
            Layout.fillWidth: true
            text: root.pingTargetDraft
            placeholderText: Model.DEFAULT_PING_TARGET
            font.pixelSize: Style.font.bodySmall
            foreground: root.bar.foreground
            horizontalPadding: Style.spacing.controlGap
            verticalPadding: Style.spacing.controlPaddingY
            hasCursor: root.editorCursorId === "field"
            Accessible.name: "Ping target IPv4 address"
            Accessible.description: root.pingTargetDraft.trim() !== "" ? root.pingTargetDraftError : ""
            onTextChanged: root.pingTargetDraft = text
            onAccepted: root.savePingTarget()
            Keys.onEscapePressed: root.cancelPingTargetEdit()
          }
          PanelActionButton {
            iconText: "󰄬"
            tooltipText: "Save"
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            enabled: root.pingTargetValid
            hasCursor: root.editorCursorId === "save"
            Accessible.role: Accessible.Button
            Accessible.name: "Save ping target"
            Accessible.onPressAction: if (enabled) clicked()
            onClicked: root.savePingTarget()
          }
          PanelActionButton {
            iconText: "󰅙"
            tooltipText: "Cancel"
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            hasCursor: root.editorCursorId === "cancel"
            Accessible.role: Accessible.Button
            Accessible.name: "Cancel ping target edit"
            Accessible.onPressAction: if (enabled) clicked()
            onClicked: root.cancelPingTargetEdit()
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: text !== ""
          text: root.pingTargetDraft.trim() !== "" ? root.pingTargetDraftError : ""
          color: root.bar.urgent
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
          width: parent.width
        }
      }
    }
  }

  component InfoLabel: Text {
    textFormat: Text.PlainText
    color: root.bar.foreground
    opacity: 0.6
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  component InfoValue: Text {
    textFormat: Text.PlainText
    color: root.bar.foreground
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  component DetailValue: InfoValue {
    id: detailValue
    property bool copyable: false
    property string tooltipText: "Copy to clipboard"
    property bool hasCursor: false

    Accessible.role: copyable ? Accessible.Button : Accessible.StaticText
    Accessible.name: copyable ? tooltipText + ": " + text : text
    Accessible.onPressAction: if (copyable && text !== "") root.copyToClipboard(text)

    Rectangle {
      anchors.fill: parent
      anchors.margins: -Style.space(2)
      radius: Style.cornerRadius
      visible: detailValue.hasCursor
      color: Style.hoverFillFor(root.bar.foreground, Commons.Color.accent)
      z: -1
    }

    Layout.fillWidth: true
    horizontalAlignment: Text.AlignRight

    MouseArea {
      id: valueMouse
      anchors.fill: parent
      enabled: copyable && parent.text !== ""
      hoverEnabled: enabled
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: root.copyToClipboard(parent.text)
    }

    PanelToolTip {
      visible: valueMouse.enabled && valueMouse.containsMouse
      text: tooltipText
      fontFamily: root.bar.fontFamily
    }
  }
}
