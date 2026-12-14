import QtQuick
import qs.Commons
import qs.Ui

// The bar's way into TekScan: a radar glyph that opens the scanner window.
//
// Only the button lives here. The window and the `tekscan` IPC route belong
// to Service.qml, which runs whenever the plugin is enabled, with or without
// a bar entry — taking this out of the bar costs you the button and nothing
// else.
BarWidget {
  id: root
  moduleName: "tiertek.tekscan"

  readonly property var service: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor(moduleName) : null

  // Shape contract for shell summon/hide/toggle routing (open/close/opened on
  // the bar-widget root), forwarded to the window the widget does not own.
  readonly property bool opened: service ? service.opened : false
  readonly property bool scanning: service ? service.scanning : false

  function show() { if (service) service.show() }
  function hide() { if (service) service.hide() }
  function open() { show() }
  function close() { hide() }
  function toggle() { if (service) service.toggle() }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: ""
    tooltipText: root.scanning ? "TekScan — scanning…" : "TekScan"
    active: root.opened || root.scanning
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) { if (root.service) root.service.showAndScan() }
      else root.toggle()
    }
  }
}
