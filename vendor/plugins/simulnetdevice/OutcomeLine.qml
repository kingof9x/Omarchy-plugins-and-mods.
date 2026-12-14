import QtQuick
import qs.Ui
import qs.Commons

// A section's result line for its last change, with an optional Undo
// button. A timed line shows a countdown and clears itself after 30s; an
// untimed one stays until it's replaced or cleared.
Item {
  id: root

  property var bar
  property string text: ""
  property bool isError: false
  // Set by the owning section.
  property bool undoVisible: false
  property bool undoEnabled: true
  property string undoTooltip: ""
  property string undoAccessibleName: "Undo"
  property bool undoHasCursor: false
  signal undoClicked()
  // Emitted when a timed line runs out.
  signal expired()

  readonly property int timedSeconds: 30
  property real deadline: 0  // Date.now() ms when a timed line clears, or 0
  property int secondsLeft: 0

  function show(text, isError, timed) {
    root.text = String(text || "")
    root.isError = !!isError
    if (timed && root.text !== "") {
      root.deadline = Date.now() + root.timedSeconds * 1000
      root.secondsLeft = root.timedSeconds
      countdown.restart()
    } else {
      root.deadline = 0
      root.secondsLeft = 0
      countdown.stop()
    }
  }

  function clear() { show("", false, false) }

  Timer {
    id: countdown
    interval: 1000
    repeat: true
    onTriggered: {
      root.secondsLeft = Math.max(0, Math.ceil((root.deadline - Date.now()) / 1000))
      if (root.secondsLeft === 0) {
        root.clear()
        root.expired()
      }
    }
  }

  visible: root.text !== "" || root.undoVisible
  implicitHeight: visible ? Math.max(label.implicitHeight, undoButton.visible ? undoButton.implicitHeight : 0) : 0

  Text {
    id: label
    textFormat: Text.PlainText
    anchors.left: parent.left
    anchors.right: undoButton.visible ? undoButton.left : parent.right
    anchors.rightMargin: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    text: root.text + (root.secondsLeft > 0 ? " (" + root.secondsLeft + "s)" : "")
    color: root.isError ? root.bar.urgent : Qt.darker(root.bar.foreground, 1.2)
    wrapMode: Text.WordWrap
    maximumLineCount: 4
    elide: Text.ElideRight
    font.family: root.bar.fontFamily
    font.pixelSize: Style.font.caption
    Accessible.role: Accessible.StaticText
    Accessible.name: root.text
  }

  Button {
    id: undoButton
    visible: root.undoVisible
    text: "Undo"
    tooltipText: root.undoTooltip
    fontSize: Style.font.caption
    foreground: root.bar.foreground
    fontFamily: root.bar.fontFamily
    horizontalPadding: Style.spacing.controlPaddingX
    verticalPadding: Style.spacing.controlPaddingY
    bordered: true
    enabled: root.undoEnabled
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    hasCursor: root.undoHasCursor
    Accessible.role: Accessible.Button
    Accessible.name: root.undoAccessibleName
    Accessible.description: tooltipText
    Accessible.onPressAction: if (enabled) clicked()
    onClicked: root.undoClicked()
  }
}
