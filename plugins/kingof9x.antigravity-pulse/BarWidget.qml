// Antigravity Pulse: Google Antigravity at a glance in the Omarchy bar.
//
// 2026-12-11, Claude Code session, asked by kingof9x: a copy of Claude Pulse
// (io.github.iammhador.claude-pulse) for Antigravity, with the Antigravity logo
// and the same right-click menu, "Follow system theme" included.
//
// Bar:   the Antigravity logo and the used % of the model family closest to its
//        limit, coloured on a usage gauge. Dimmed while Antigravity is closed.
// Panel: plan, each model group's 5-hour and weekly limits with reset
//        countdowns, and recent CLI and app conversations (a CLI one resumes
//        in a terminal with agy -r).
// Menu (right click): Follow system theme, New agy session, Open Antigravity
//        app, Open Antigravity Pulse.
// Middle click refreshes.
//
// Data: bin/antigravity-pulse-helper runs `agy usage --json` (the Antigravity
// CLI), so it works without the desktop app; the CLI and the app share one
// quota (kingof9x, 2026-12-11). Only when agy fails does it ask a running
// desktop app. The last answer is kept for when neither answers.

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

BarWidget {
  id: root
  moduleName: "kingof9x.antigravity-pulse"

  // ---------------------------------------------------------------- settings

  function flag(name, fallback) {
    var v = setting(name, fallback)
    return v === true || v === "true" || v === 1 || v === "1" ? true : v === false || v === "false" || v === 0 || v === "0" ? false : fallback
  }
  readonly property bool themeScheme: String(setting("colorScheme", "antigravity")).toLowerCase() === "theme"
  readonly property bool showPercent: flag("showPercent", true)
  readonly property bool colorBar: flag("colorBar", true)
  readonly property bool contextual: flag("contextual", false)
  readonly property int pollSec: Math.max(15, Math.min(3600, Math.floor(Number(setting("pollSec", 60))) || 60))

  function setSetting(key, value) {
    Quickshell.execDetached(["omarchy", "bar", "set", "kingof9x.antigravity-pulse", key, String(value)])
  }

  // ---------------------------------------------------------------- state

  readonly property string helper: Qt.resolvedUrl("bin/antigravity-pulse-helper").toString().replace("file://", "")
  readonly property string logo: Qt.resolvedUrl("assets/antigravity.png")
  // The bar mark: the arch alone, cut from the app icon (assets/mark.png).
  readonly property string mark: Qt.resolvedUrl("assets/mark.png")
  property var ag: ({ installed: true, running: false, stale: false, plan: "", groups: [], credits: {}, conversations: [], updatedAt: 0, error: "" })
  property bool loaded: false
  property real now: Date.now() / 1000

  function hexOf(c) { return Model.hex([c.r * 255, c.g * 255, c.b * 255]) }
  readonly property var pal: Model.palette(themeScheme ? "theme" : "antigravity", hexOf(Commons.Color.accent), hexOf(Commons.Color.urgent))
  readonly property var busiestGroup: Model.busiest(ag.groups)
  readonly property real usedPct: busiestGroup ? busiestGroup.usedPct : 0
  readonly property color gauge: Model.gaugeColor(usedPct, pal)

  function tooltip() {
    if (!ag.installed) return "Antigravity is not installed"
    var head = "Antigravity" + (ag.plan ? " · " + ag.plan : "")
    if (!busiestGroup) return head + "\n" + (ag.running ? "No quota yet" : "Not running")
    var lines = []
    for (var i = 0; i < ag.groups.length; i++) {
      var g = ag.groups[i]
      lines.push(g.name + ": " + g.windows.map(function(w) { return w.label + " " + Math.round(w.usedPct) + "%" }).join(", "))
    }
    var line = lines.join("\n")
    var when = ag.stale ? "\nNo answer; quota from " + Model.agoText(ag.updatedAt, now) : ""
    return head + "\n" + line + when
  }

  function refresh() { if (!proc.running) proc.running = true }

  Process {
    id: proc
    command: [root.helper]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var parsed = JSON.parse(String(text || ""))
          if (parsed && parsed.ok) { root.ag = parsed; root.loaded = true }
        } catch (e) {}
      }
    }
  }

  Timer { interval: root.pollSec * 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
  // Faster while the panel is open, so a reset or a used prompt shows soon.
  Timer { interval: 10000; running: root.popupOpen; repeat: true; onTriggered: root.refresh() }
  Timer { interval: root.popupOpen ? 1000 : 30000; running: true; repeat: true; onTriggered: root.now = Date.now() / 1000 }

  // ---------------------------------------------------------------- panel state

  property bool popupOpen: false
  readonly property bool opened: popupOpen
  function open() { menuOpen = false; popupOpen = true; refresh() }
  function close() { popupOpen = false }
  function toggle() { if (popupOpen) close(); else open() }

  function openAntigravity() {
    Quickshell.execDetached(["uwsm-app", "--", "antigravity"])
  }
  // The CLI in a terminal; with an id it resumes that conversation.
  function openAgy(conversationId) {
    var args = ["xdg-terminal-exec", "--dir=" + Quickshell.env("HOME"), "agy"]
    if (conversationId) args = args.concat(["-r", conversationId])
    Quickshell.execDetached(args)
  }

  IpcHandler {
    target: "antigravity-pulse"
    function toggle(): void { root.toggle() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function refresh(): void { root.refresh() }
    function isOpen(): bool { return root.popupOpen }
  }

  // ================================================================ BAR

  visible: !contextual || ag.running || popupOpen
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: ""
    labelVisible: false
    hasVisualContent: true
    fixedWidth: root.vertical ? -1 : face.implicitWidth + Style.space(14)
    fixedHeight: root.vertical ? face.implicitHeight + Style.space(10) : -1
    tooltipText: root.popupOpen || root.menuOpen ? "" : root.tooltip()
    onPressed: function(b) {
      if (b === Qt.RightButton) { root.close(); root.menuOpen = !root.menuOpen }
      else if (b === Qt.MiddleButton) root.refresh()
      else root.toggle()
    }

    Flow {
      id: face
      anchors.centerIn: parent
      flow: root.vertical ? Flow.TopToBottom : Flow.LeftToRight
      spacing: Style.space(4)
      scale: button.pressScale

      Item {
        id: mark
        width: Math.round(Style.font.body * 1.25)
        height: width
        opacity: root.ag.running ? 1 : 0.5

        Image {
          id: logoImage
          anchors.fill: parent
          source: root.mark
          sourceSize.width: 128
          sourceSize.height: 128
          fillMode: Image.PreserveAspectFit
          smooth: true
          mipmap: true
          visible: !root.themeScheme
        }
        // Theme mode: the logo in one colour, the theme's accent (or the gauge colour).
        MultiEffect {
          anchors.fill: parent
          source: logoImage
          visible: root.themeScheme
          colorization: 1.0
          colorizationColor: root.colorBar && root.busiestGroup ? root.gauge : Commons.Color.accent
          brightness: 0.35
        }
      }

      Text {
        visible: root.showPercent && root.busiestGroup !== null && !root.vertical
        height: mark.height
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: Math.round(root.usedPct) + "%"
        color: root.colorBar ? root.gauge : (root.bar ? root.bar.barForeground : Commons.Color.foreground)
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
      }
    }
  }

  // ================================================================ MENU

  // The same right-click menu as Claude Pulse (kingof9x's patch there).
  property bool menuOpen: false
  QtObject { id: menuOwner; function close() { root.menuOpen = false } }

  PopupCard {
    id: optionsMenu
    anchorItem: button
    bar: root.bar
    owner: menuOwner
    open: root.menuOpen
    contentWidth: optionsMenu.fittedContentWidth(Math.max(Style.space(200), themeRow.contentWidth))
    contentHeight: optionsMenu.fittedContentHeight(optionsColumn.implicitHeight)

    Column {
      id: optionsColumn
      width: parent.width

      PopupMenuRow {
        id: themeRow
        text: "Follow system theme"
        checked: root.themeScheme
        onTriggered: { root.setSetting("colorScheme", root.themeScheme ? "antigravity" : "theme"); root.menuOpen = false }
      }
      PopupMenuRow {
        visible: root.ag.cli === true
        text: "New agy session"
        onTriggered: { root.menuOpen = false; root.openAgy("") }
      }
      PopupMenuRow {
        text: "Open Antigravity app"
        onTriggered: { root.menuOpen = false; root.openAntigravity() }
      }
      PopupMenuRow {
        text: "Open Antigravity Pulse"
        onTriggered: { root.menuOpen = false; root.open() }
      }
    }
  }

  // ================================================================ PANEL

  readonly property color fg: Commons.Color.popups.text
  readonly property color dim: Qt.darker(Commons.Color.popups.text, 1.6)

  KeyboardPanel {
    id: panel
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.popupOpen
    centerOnBar: false
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.cappedContentHeight(Math.min(Style.space(640), panel.loadedContentHeight))

    content: PanelKeyCatcher {
      implicitHeight: body.implicitHeight
      anchors.fill: parent
      onCloseRequested: root.close()

      Flickable {
        id: scroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
          id: body
          width: scroll.width
          spacing: Style.space(12)

          // ---- Header: logo, name, plan, state.
          Row {
            width: parent.width
            spacing: Style.space(10)

            Image {
              width: Style.space(34); height: width
              source: root.logo
              sourceSize.width: 128; sourceSize.height: 128
              smooth: true; mipmap: true
              opacity: root.ag.running ? 1 : 0.55
            }
            Column {
              width: parent.width - Style.space(44)
              spacing: Style.space(2)
              Text {
                textFormat: Text.PlainText
                text: "Antigravity Pulse"
                color: root.fg
                font.family: Style.font.family
                font.pixelSize: Style.font.title
                font.bold: true
              }
              Text {
                width: parent.width
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                text: (root.ag.plan || "Antigravity") + " · " + (!root.ag.installed ? "not installed"
                  : root.ag.running ? "live from " + (root.ag.source === "app" ? "the app" : "agy") + (root.ag.appRunning ? " · app open" : "")
                  : root.ag.updatedAt ? "no answer, quota from " + Model.agoText(root.ag.updatedAt, root.now) : "no quota yet: run agy login")
                color: root.ag.running ? root.pal.green : root.dim
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }

          Text {
            visible: root.ag.error !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            text: root.ag.error
            color: root.pal.red
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          // ---- Quota per model family.
          PanelSectionHeader { text: "QUOTA"; foreground: root.fg; fontFamily: Style.font.family }

          Text {
            visible: root.ag.groups.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            text: "No quota known yet. Sign in with agy login (or open the app) and it shows here."
            color: root.dim
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          Repeater {
            model: root.ag.groups

            Column {
              id: groupItem
              required property var modelData
              width: body.width
              spacing: Style.space(4)

              Text {
                id: nameText
                textFormat: Text.PlainText
                text: groupItem.modelData.name
                color: root.fg
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
              }
              Text {
                visible: !!groupItem.modelData.models
                width: parent.width
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                text: groupItem.modelData.models || ""
                color: root.dim
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              // One thermometer per limit (5-hour, weekly).
              Repeater {
                model: groupItem.modelData.windows

                Column {
                  id: windowItem
                  required property var modelData
                  width: groupItem.width
                  spacing: Style.space(3)
                  readonly property color tone: Model.gaugeColor(modelData.usedPct, root.pal)

                  Item {
                    width: parent.width
                    height: windowLabel.implicitHeight
                    Text {
                      id: windowLabel
                      textFormat: Text.PlainText
                      text: windowItem.modelData.label + (windowItem.modelData.resetTime ? " · " + Model.untilText(windowItem.modelData.resetTime, root.now) : "")
                      color: root.dim
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                    }
                    Text {
                      anchors.right: parent.right
                      textFormat: Text.PlainText
                      text: Math.round(windowItem.modelData.usedPct) + "% used"
                      color: windowItem.tone
                      font.family: Style.font.family
                      font.pixelSize: Style.font.caption
                      font.bold: true
                    }
                  }
                  Rectangle {
                    width: parent.width
                    height: Style.space(6)
                    radius: height / 2
                    color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12)
                    Rectangle {
                      width: Math.max(parent.height, parent.width * Math.min(100, windowItem.modelData.usedPct) / 100)
                      height: parent.height
                      radius: parent.radius
                      color: windowItem.tone
                      visible: windowItem.modelData.usedPct > 0
                    }
                  }
                }
              }
            }
          }

          // ---- Credits.
          Text {
            visible: root.ag.credits && root.ag.credits.prompt !== undefined && root.ag.credits.prompt !== null
            width: parent.width
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            text: "Credits: prompt " + Model.credits(root.ag.credits.prompt, root.ag.credits.promptMonthly)
              + " · flow " + Model.credits(root.ag.credits.flow, root.ag.credits.flowMonthly)
            color: root.dim
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          PanelSeparator { foreground: root.fg }

          // ---- Recent conversations.
          PanelSectionHeader { text: "RECENT CONVERSATIONS"; foreground: root.fg; fontFamily: Style.font.family }

          Text {
            visible: root.ag.conversations.length === 0
            textFormat: Text.PlainText
            text: "None yet."
            color: root.dim
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          Repeater {
            model: root.ag.conversations

            Rectangle {
              id: convo
              required property var modelData
              width: body.width
              height: convoColumn.implicitHeight + Style.space(8)
              radius: Style.cornerRadius
              color: convoMouse.containsMouse ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08) : "transparent"

              Column {
                id: convoColumn
                x: Style.space(6)
                y: Style.space(4)
                width: parent.width - Style.space(12)
                Text {
                  width: parent.width
                  elide: Text.ElideRight
                  textFormat: Text.PlainText
                  text: convo.modelData.title
                  color: root.fg
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }
                Text {
                  width: parent.width
                  elide: Text.ElideRight
                  textFormat: Text.PlainText
                  text: [convo.modelData.source === "cli" ? "agy" : "app", convo.modelData.workspace, convo.modelData.steps + " steps", convo.modelData.status, Model.agoIso(convo.modelData.modified, root.now)]
                    .filter(function(s) { return s && s !== "" }).join(" · ")
                  color: root.dim
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }

              MouseArea {
                id: convoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.close()
                  if (convo.modelData.source === "cli" && convo.modelData.id) root.openAgy(convo.modelData.id)
                  else root.openAntigravity()
                }
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            text: root.ag.cli ? "New agy session" : "Open Antigravity app"
            color: openMouse.containsMouse ? root.pal.accent : root.dim
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: openMouse.containsMouse
            MouseArea {
              id: openMouse
              anchors.fill: parent
              anchors.margins: -Style.space(4)
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: { root.close(); if (root.ag.cli) root.openAgy(""); else root.openAntigravity() }
            }
          }
        }
      }
    }
  }
}
