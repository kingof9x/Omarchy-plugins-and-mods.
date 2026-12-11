import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "omarchy.weather"

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
  }

  function refresh() {
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh()
  }

  function togglePanel() {
    if (panelLoader.item && panelLoader.item.toggle) panelLoader.item.toggle()
  }

  // Shape contract for shell.summon/hide/toggle routing (Bar.findPanelWidget
  // requires open/close/opened on the bar-widget root). Open maps to the
  // panel's hotkey path so summoning suppresses the center hover reveal,
  // matching what the old per-plugin IpcHandler did.
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false

  function open() {
    if (panelLoader.item && panelLoader.item.openFromHotkey) panelLoader.item.openFromHotkey()
  }

  function close() {
    if (panelLoader.item && panelLoader.item.close) panelLoader.item.close()
  }

  // Forwarded so this widget can stand in for the panel as the bar's popout
  // identity: Bar.requestPopout prefers closeForPopoutSwitch over close, and
  // KeyboardPanel reads popoutSwitchClosing back off its owner.
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  visible: panelLoader.item && panelLoader.item.label !== ""
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: panelLoader.item ? panelLoader.item.label : ""
    slotSize: Style.bar.statusSlot
    // Tooltip suppressed because the panel is the detail view.
    tooltipText: ""
    // kingof9x: the stock glyph is hidden (transparent) and redrawn below with
    // per-icon corrections. See CUSTOMIZATIONS.md.
    foreground: "transparent"

    onPressed: function(b) {
      if (!root.bar) return
      if (b === Qt.RightButton) root.bar.run("omarchy-notification-send \"$(omarchy-weather-status)\"")
      else if (b === Qt.MiddleButton) root.refresh()
      else root.togglePanel()
    }
  }

  // kingof9x: the Weather Icons glyphs (U+E3xx) in this font draw smaller and
  // higher than their measured ink, by a different amount each, so the bar's
  // optical sizing leaves them small and off-centre. Per-glyph size factor and
  // downward shift (as a fraction of the icon size), measured on the bar
  // against the globe icon. Unknown glyphs fall back to no correction.
  readonly property var glyphFix: ({
    "e302": [1.14, 0.05], "e308": [1.14, 0.05], "e30a": [1.14, 0.12],
    "e30d": [1.23, 0.07], "e318": [1.07, 0.0],  "e31a": [1.07, 0.19],
    "e31d": [1.07, 0.02], "e327": [1.09, 0.20], "e32b": [1.55, 0.30],
    "e32e": [1.07, 0.17], "e333": [1.07, 0.0],  "e33d": [1.07, 0.19],
    "e3ad": [1.04, 0.02]
  })
  readonly property var fix: button.text !== ""
    ? (glyphFix[button.text.codePointAt(0).toString(16)] || [1, 0]) : [1, 0]

  OpticalGlyph {
    anchors.centerIn: button
    anchors.verticalCenterOffset: Math.round(Style.bar.iconSize * root.fix[1])
    width: Math.max(Style.bar.iconCanvas, Style.bar.iconSize) * root.fix[0]
    height: width
    scale: button.pressScale
    visible: button.text !== ""
    text: button.text
    fontFamily: button.fontFamily
    fontSize: Style.bar.iconFont
    paintedSize: Style.bar.iconSize * root.fix[0]
    color: root.bar ? root.bar.barForeground : Commons.Color.foreground
  }
}
