import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons

// 2026-12-11, Claude Code session, asked by kingof9x: a one-colour Google Drive
// mark (three strips that make a triangle), drawn like the Dropbox plugin's icon
// so it takes the bar colour and the theme.
Item {
  id: root

  property real iconSize: Style.font.icon
  readonly property real aspectRatio: 1.15
  property real artworkScale: 0.95
  property color color: Commons.Color.foreground

  width: iconSize * aspectRatio
  height: iconSize
  implicitWidth: iconSize * aspectRatio
  implicitHeight: iconSize

  Shape {
    anchors.fill: parent
    antialiasing: true
    layer.enabled: true
    layer.samples: 4
    scale: root.artworkScale

    // Points are fractions of the width (x) and height (y). A small gap between strips.
    Strip { points: [[0.333, 0.0], [0.47, 0.25], [0.147, 0.84], [0.0, 0.58]]; opacity: 0.85 }
    Strip { points: [[0.37, 0.0], [0.667, 0.0], [1.0, 0.58], [0.70, 0.58]]; opacity: 1.0 }
    Strip { points: [[0.345, 0.635], [1.0, 0.635], [0.86, 0.9], [0.195, 0.9]]; opacity: 0.7 }
  }

  component Strip: ShapePath {
    property var points: []
    property real opacity: 1
    fillColor: Qt.rgba(root.color.r, root.color.g, root.color.b, root.color.a * opacity)
    strokeWidth: 0
    startX: root.width * points[0][0]
    startY: root.height * points[0][1] / 0.9
    PathLine { x: root.width * points[1][0]; y: root.height * points[1][1] / 0.9 }
    PathLine { x: root.width * points[2][0]; y: root.height * points[2][1] / 0.9 }
    PathLine { x: root.width * points[3][0]; y: root.height * points[3][1] / 0.9 }
    PathLine { x: root.width * points[0][0]; y: root.height * points[0][1] / 0.9 }
  }
}
