import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

// Tap: superwhisper record (toggle). The bar never takes keyboard focus, so the
// dictation pastes into the window that had it, such as a Claude Code prompt.
// Polls `superwhisper status` only after a tap, until Superwhisper is idle again.
BarWidget {
  id: root
  moduleName: "kingof9x.dictate"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property string phase: "idle"
  property bool watching: false
  readonly property bool recording: phase === "recording"
  readonly property bool busy: phase !== "idle" && !recording

  readonly property string glyph: recording ? "\u{F036C}" : busy ? "\u{F051F}" : "\u{F036E}"

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // The bar paints icon glyphs at one small fixed size, so the button draws
    // nothing itself and the larger glyph below sits on top of it. The tap
    // area is the full bar height and wider than a normal icon slot.
    text: root.glyph
    labelVisible: false
    fixedWidth: Style.space(93)  // about 111 px, same for mic and touch dock; glyph centred
    active: root.recording
    tooltipText: root.recording ? strings.t("tooltip.recording")
               : root.busy ? strings.t("tooltip.busy") : strings.t("tooltip.idle")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (!root.recording) return
        action.command = ["superwhisper", "cancel"]
      } else {
        action.command = ["superwhisper", "record"]
        if (!root.recording) root.phase = "recording"   // show it at once
      }
      action.running = true
      root.watching = true
      poll.restart()
    }
  }

  Text {
    anchors.centerIn: parent
    anchors.verticalCenterOffset: 0  // placed by hand against the other bar icons
    textFormat: Text.PlainText
    text: root.glyph
    font.family: button.fontFamily
    font.pixelSize: Style.bar.iconSize + 3  // 14 px on an 11 px icon bar
    color: root.recording ? button.activeColor : button.foreground
    scale: button.pressScale
  }

  Process { id: action }

  Process {
    id: statusProc
    command: ["superwhisper", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        var p = "idle"
        try { p = String(JSON.parse(text).phase || "idle") } catch (e) {}
        root.phase = p
        if (p === "idle") root.watching = false
      }
    }
  }

  Timer {
    id: poll
    interval: 700
    repeat: true
    running: root.watching
    onTriggered: if (!statusProc.running) statusProc.running = true
  }
}
