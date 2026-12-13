// Shows a question icon while a claude-terminal-touch card is hidden.
//   omarchy-shell claude-waiting show <card shell.qml path>   (the card calls this when you hide it)
//   omarchy-shell claude-waiting hide                         (when it reopens or closes)
// Tapping the icon calls the card back with `qs ipc -p <path> call claudeTouch restore`.
import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "kingof9x.claude-waiting"
  property string cardPath: ""   // empty: nothing waiting, widget takes no space
  visible: cardPath !== ""
  implicitWidth: visible ? button.implicitWidth : 0
  implicitHeight: button.implicitHeight

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F1738}"   // md-chat_question
    active: true        // urgent color: it needs you
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) { root.reopen() }
  }

  function reopen() {
    if (cardPath === "") return
    caller.command = ["qs", "ipc", "-n", "-p", cardPath, "call", "claudeTouch", "restore"]
    caller.running = true
    cardPath = ""
  }

  Process { id: caller }

  IpcHandler {
    target: "claude-waiting"
    // 2026-12-11, Claude Code session, asked by kingof9x: off. Claude Critter
    // (airtzro.claude-critter) now owns the "claude-waiting" IPC target and keeps
    // the line of questions. When this widget was also on the bar, it took the
    // target in some shell starts; then cards could not join the critter's line and
    // a tap on the critter did not open them. A card without the critter shows its
    // own pill, so this widget is not needed.
    enabled: false
    function show(path: string): string {
      // Only a card's own shell.qml: the path goes to qs as one argument, never through a shell.
      if (!path.startsWith("/") || !path.endsWith("/shell.qml") || path.length > 1024) return "refused"
      root.cardPath = path
      return "ok"
    }
    function hide(): void { root.cardPath = "" }
    function ping(): string { return "ok" }
  }
}
