import QtQuick

Item {
  id: root
  required property Item anchorItem
  required property QtObject bar
  property var owner: null
  property bool open: false
  property Item focusTarget: null
  property int contentWidth: 450
  property int contentHeight: 320
  default property alias contentItem: holder.children
  width: contentWidth
  height: contentHeight
  function fittedContentWidth(value) { return Math.min(value, 450) }
  function fittedContentHeight(value) { return Math.min(value, 320) }
  Item { id: holder; anchors.fill: parent }
}
