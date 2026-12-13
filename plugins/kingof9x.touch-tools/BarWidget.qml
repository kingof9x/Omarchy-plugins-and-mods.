import QtQuick
import qs.Commons
import qs.Ui

// Touch-sized bar button that shows and hides the Touch Tools dock.
BarWidget {
  id: root
  moduleName: "kingof9x.touch-tools"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var service: root.bar && root.bar.shell && typeof root.bar.shell.serviceFor === "function"
    ? root.bar.shell.serviceFor("kingof9x.touch-tools") : null
  readonly property bool shown: service ? service.dockShown : false

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Wide enough to hit with a finger.
    fixedWidth: Style.space(93)  // about 111 px, same for mic and touch dock; glyph centred
    // The bar paints icons at one fixed size, so the larger glyph is drawn
    // separately below. Keep text set: an empty label makes the button
    // invisible and untappable; labelVisible hides the bar's own drawing.
    text: "\u{F1513}"
    labelVisible: false
    tooltipText: strings.t(root.shown ? "tooltip.hide" : "tooltip.show")
    onPressed: function(mouseButton) { if (root.service) root.service.toggleDock() }
  }

  OpticalGlyph {
    anchors.centerIn: button
    anchors.verticalCenterOffset: 1  // sits high on the bar otherwise
    width: Style.bar.iconSize + 4
    height: width
    scale: button.pressScale
    text: "\u{F1513}"
    fontFamily: button.fontFamily
    fontSize: Style.bar.iconFont + 4
    paintedSize: Style.bar.iconSize + 4
    color: button.foreground
  }
}
