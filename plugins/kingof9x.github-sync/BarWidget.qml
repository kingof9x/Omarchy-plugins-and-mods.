import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// GitHub Sync: keeps ~/Work/github in step with kingof9x's GitHub repos.
// 2026-12-11, Claude Code session, asked by kingof9x: a manual sync with a quiet note when there is
// new code, and help so newer work on this computer is never lost in a sync.
// - Checks (git fetch + the list of repos on GitHub; files are never changed) every 15 min, 30 min,
//   1 hour or 1 day (your pick in the card), at login, and after a wake from suspend or hibernation.
//   New code gives a dot on the icon and one low-urgency notification per new commit.
// - "Download" only updates repos that are clean and have nothing unpushed (a fast-forward), and
//   downloads repos that are on GitHub but not here. Repos with local work are skipped; for each you
//   choose: push it, back it up to a branch on GitHub and update, or update and keep your work on top.
// All git work is in ghsync.py (beside this file); it never force-pushes, hard-resets or cleans.
BarWidget {
  id: root
  moduleName: "kingof9x.github-sync"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property string script: decodeURIComponent(Qt.resolvedUrl("ghsync.py").toString().replace(/^file:\/\//, ""))
  readonly property var intervals: [
    { key: "15m", secs: 900 }, { key: "30m", secs: 1800 }, { key: "1h", secs: 3600 }, { key: "1d", secs: 86400 }
  ]
  readonly property var nameRe: /^[A-Za-z0-9._-]{1,100}$/

  property var info: ({ repos: [], checked: 0, interval: "30m", errors: [], root: "" })
  property var results: []
  property bool popupOpen: false
  property string confirm: ""      // "name:action" waiting for a second click
  property string running: ""      // what the script is doing now: check, sync, push:<name>...
  property double now: Date.now()
  function close() { popupOpen = false; confirm = "" }

  readonly property var downloads: info.repos.filter(r => r.state === "behind" || r.state === "missing")
  readonly property var localWork: info.repos.filter(r => r.state === "local" || r.state === "both")
  readonly property var other: info.repos.filter(r => ["nobranch", "error", "busy"].indexOf(r.state) >= 0)
  readonly property int upToDate: info.repos.filter(r => r.state === "uptodate" || r.state === "empty").length
  readonly property int intervalSecs: (intervals.find(i => i.key === root.info.interval) || intervals[1]).secs

  function ago(secs) {
    if (!secs) return strings.t("never")
    var m = Math.max(0, Math.round((now / 1000 - secs) / 60))
    if (m < 1) return strings.t("justNow")
    if (m < 60) return strings.tn("minutesAgo", m).arg(Commons.I18n.formatNumber(m))
    var h = Math.round(m / 60)
    if (h < 48) return strings.tn("hoursAgo", h).arg(Commons.I18n.formatNumber(h))
    var d = Math.round(h / 24)
    return strings.tn("daysAgo", d).arg(Commons.I18n.formatNumber(d))
  }

  // ---------------------------------------------------------------- the script
  function run(what, args) {
    if (proc.running) return false
    root.running = what
    proc.command = ["/usr/bin/python3", "-I", root.script].concat(args)
    proc.running = true
    return true
  }
  function check(quiet) { run("check", quiet ? ["check", "--quiet"] : ["check"]) }
  function act(name, action) {
    if (!nameRe.test(name)) return
    var key = name + ":" + action
    if (confirm !== key) { confirm = key; return }   // first click asks, the second does it
    confirm = ""
    run(action + ":" + name, [action, name])
  }
  function openTerminal(r) {
    if (!r || !nameRe.test(r.name) || !r.path) return
    Quickshell.execDetached(["omarchy-launch-terminal", "--dir=" + r.path])
    root.close()
  }

  Process {
    id: proc
    stdout: StdioCollector {
      id: procOut
      waitForEnd: true
      onStreamFinished: {
        var d = null
        try { d = JSON.parse(String(text)) } catch (e) { d = null }
        if (d && Array.isArray(d.repos)) {
          // Bound what we keep: names are checked, counts are numbers.
          d.repos = d.repos.filter(r => r && root.nameRe.test(String(r.name))).slice(0, 1000)
          if (d.results) root.results = d.results.slice(0, 200)
          root.info = d
        }
        root.running = ""
      }
    }
    onExited: if (root.running !== "") root.running = ""
  }

  // ---------------------------------------------------------------- when to check
  // One light tick a minute (no process unless a check is due). A gap of more than
  // 3 minutes between ticks means the computer slept: check soon after it wakes.
  property double lastTick: Date.now()
  Timer {
    interval: 60000
    repeat: true
    running: true
    onTriggered: {
      var t = Date.now()
      var slept = t - root.lastTick > 180000
      root.lastTick = t
      root.now = t
      if (slept) { wakeCheck.restart(); return }
      if (!proc.running && t / 1000 - root.info.checked >= root.intervalSecs) root.check(false)
    }
  }
  // After a wake or at login, give the network some seconds first.
  Timer { id: wakeCheck; interval: 30000; onTriggered: root.check(false) }
  Timer { id: loginCheck; interval: 45000; onTriggered: if (Date.now() / 1000 - root.info.checked > 300) root.check(false) }
  Component.onCompleted: { run("status", ["status"]); loginCheck.start() }

  // `omarchy-shell github-sync open|close|check|refresh`, e.g. for a key binding.
  IpcHandler {
    target: "github-sync"
    function open(): void { root.results = []; root.confirm = ""; root.now = Date.now(); root.popupOpen = true; root.run("status", ["status"]) }
    function close(): void { root.close() }
    function check(): void { root.check(true) }
    function refresh(): void { root.run("status", ["status"]) }
  }

  // ---------------------------------------------------------------- the bar icon
  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F02A4}"
    tooltipText: root.downloads.length > 0
      ? strings.tn("tooltip.downloads", root.downloads.length).arg(Commons.I18n.formatNumber(root.downloads.length))
      : root.localWork.length > 0
      ? strings.tn("tooltip.local", root.localWork.length).arg(Commons.I18n.formatNumber(root.localWork.length))
      : strings.t("tooltip").arg(root.ago(root.info.checked))
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) { root.check(true); return }
      root.popupOpen = !root.popupOpen
      root.confirm = ""
      root.now = Date.now()
      if (root.popupOpen) { root.results = []; root.run("status", ["status"]) }
    }
  }
  // A small dot: accent for new code to download, dim for work here not on GitHub yet.
  Rectangle {
    visible: root.downloads.length > 0 || root.localWork.length > 0
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Style.space(3)
    anchors.rightMargin: Style.space(3)
    width: Style.space(6)
    height: width
    radius: width / 2
    color: root.downloads.length > 0 ? Commons.Color.accent : Commons.Color.warning
    opacity: root.downloads.length > 0 ? 1 : 0.7
  }
  // While checking or syncing: the icon breathes a little.
  SequentialAnimation {
    running: root.running !== "" && root.running !== "status" && Style.duration(1000) > 0
    loops: Animation.Infinite
    onRunningChanged: if (!running) button.opacity = 1
    NumberAnimation { target: button; property: "opacity"; to: 0.45; duration: Style.duration(800); easing.type: Easing.InOutSine }
    NumberAnimation { target: button; property: "opacity"; to: 1; duration: Style.duration(800); easing.type: Easing.InOutSine }
  }

  // ---------------------------------------------------------------- the card
  component PlainText: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }
  component Chip: Rectangle {
    id: chip
    property string label: ""
    property bool selected: false
    property bool strong: false
    property bool enabledChip: true
    signal clicked()
    implicitWidth: chipText.implicitWidth + Style.space(20)
    implicitHeight: chipText.implicitHeight + Style.space(12)
    radius: Style.cornerRadius
    opacity: enabledChip ? 1 : 0.4
    color: selected || strong ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, strong ? 0.35 : 0.25)
      : chipArea.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
    border.width: 1
    border.color: strong ? Commons.Color.accent : Qt.rgba(1, 1, 1, 0.18)
    PlainText {
      id: chipText
      anchors.centerIn: parent
      text: chip.label
      font.pixelSize: Style.font.caption
    }
    MouseArea {
      id: chipArea
      anchors.fill: parent
      hoverEnabled: true
      enabled: chip.enabledChip
      cursorShape: Qt.PointingHandCursor
      onClicked: chip.clicked()
    }
  }
  component Section: PlainText {
    width: parent ? parent.width : 0
    font.pixelSize: Style.font.caption
    font.bold: true
    opacity: 0.75
    topPadding: Style.space(4)
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(460))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      PlainText {
        width: parent.width
        font.bold: true
        font.pixelSize: Style.font.subtitle
        text: strings.t("title")
      }
      PlainText {
        width: parent.width
        wrapMode: Text.WordWrap
        font.pixelSize: Style.font.caption
        opacity: 0.6
        text: strings.t("summary").arg(root.info.root || "~/Work/github")
          .arg(Commons.I18n.formatNumber(root.info.repos.length)).arg(root.ago(root.info.checked))
      }

      // Buttons: check now, download everything that is safe.
      Flow {
        width: parent.width
        spacing: Style.space(6)
        Chip {
          label: root.running === "check" ? strings.t("checking") : strings.t("checkNow")
          enabledChip: root.running === ""
          onClicked: root.check(true)
        }
        Chip {
          visible: root.downloads.length > 0
          strong: true
          label: root.running === "sync" ? strings.t("downloading")
            : strings.tn("downloadAll", root.downloads.length).arg(Commons.I18n.formatNumber(root.downloads.length))
          enabledChip: root.running === ""
          onClicked: root.run("sync", ["sync"])
        }
      }

      // Results of the last action.
      Repeater {
        model: root.results
        PlainText {
          required property var modelData
          width: column.width
          wrapMode: Text.WordWrap
          font.pixelSize: Style.font.caption
          color: modelData.ok ? Commons.Color.popups.text : Commons.Color.warning
          text: (modelData.ok ? "\u{F012C} " : "\u{F0026} ") + modelData.name + ": " + modelData.msg
        }
      }
      Repeater {
        model: root.info.errors.slice(0, 5)
        PlainText {
          required property var modelData
          width: column.width
          wrapMode: Text.WordWrap
          font.pixelSize: Style.font.caption
          color: Commons.Color.warning
          text: "\u{F0026} " + (modelData.name ? modelData.name + ": " : "") + modelData.error
        }
      }

      // New code on GitHub.
      Section {
        visible: root.downloads.length > 0
        text: strings.t("section.downloads")
      }
      Repeater {
        model: root.downloads
        PlainText {
          required property var modelData
          width: column.width
          elide: Text.ElideRight
          font.pixelSize: Style.font.caption
          text: "\u{F01DA} " + modelData.name + "  ·  " + (modelData.state === "missing" ? strings.t("missing")
            : strings.tn("commits", modelData.behind).arg(Commons.I18n.formatNumber(modelData.behind)))
        }
      }

      // Work here that GitHub doesn't have: you choose.
      Section {
        visible: root.localWork.length > 0
        text: strings.t("section.local")
      }
      PlainText {
        visible: root.localWork.length > 0
        width: parent.width
        wrapMode: Text.WordWrap
        font.pixelSize: Style.font.caption
        opacity: 0.6
        text: strings.t("local.help")
      }
      Repeater {
        model: root.localWork
        Rectangle {
          id: entry
          required property var modelData
          readonly property var r: modelData
          width: column.width
          implicitHeight: entryCol.implicitHeight + Style.space(12)
          radius: Style.cornerRadius
          color: Qt.rgba(1, 1, 1, 0.05)
          Column {
            id: entryCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.space(8)
            spacing: Style.space(6)
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              font.pixelSize: Style.font.caption
              text: entry.r.name + (entry.r.private ? "" : "  (" + strings.t("public") + ")") + "  ·  " + entry.r.branch + "\n"
                + [entry.r.edits + entry.r.newFiles > 0 ? strings.tn("edits", entry.r.edits + entry.r.newFiles).arg(entry.r.edits + entry.r.newFiles) : "",
                   entry.r.ahead > 0 ? strings.tn("unpushed", entry.r.ahead).arg(entry.r.ahead) : "",
                   entry.r.behind > 0 ? strings.tn("alsoNew", entry.r.behind).arg(entry.r.behind) : ""]
                  .filter(x => x !== "").join(" · ")
            }
            Flow {
              width: parent.width
              spacing: Style.space(6)
              Chip {
                visible: entry.r.state === "local"
                label: root.confirm === entry.r.name + ":push"
                  ? strings.t(entry.r.private ? "confirm" : "confirmPublic") : strings.t("action.push")
                strong: root.confirm === entry.r.name + ":push"
                enabledChip: root.running === ""
                onClicked: root.act(entry.r.name, "push")
              }
              Chip {
                visible: entry.r.state === "both"
                label: root.confirm === entry.r.name + ":rebase" ? strings.t("confirm") : strings.t("action.rebase")
                strong: root.confirm === entry.r.name + ":rebase"
                enabledChip: root.running === ""
                onClicked: root.act(entry.r.name, "rebase")
              }
              Chip {
                label: root.confirm === entry.r.name + ":backup"
                  ? strings.t(entry.r.private ? "confirm" : "confirmPublic") : strings.t("action.backup")
                strong: root.confirm === entry.r.name + ":backup"
                enabledChip: root.running === ""
                onClicked: root.act(entry.r.name, "backup")
              }
              Chip {
                label: strings.t("action.terminal")
                onClicked: root.openTerminal(entry.r)
              }
            }
          }
        }
      }

      // Repos the script won't touch (detached, no branch to follow, mid-rebase, errors).
      Section {
        visible: root.other.length > 0
        text: strings.t("section.other")
      }
      Repeater {
        model: root.other
        Rectangle {
          id: otherEntry
          required property var modelData
          width: column.width
          implicitHeight: otherText.implicitHeight + Style.space(6)
          radius: Style.cornerRadius
          color: otherArea.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
          PlainText {
            id: otherText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            font.pixelSize: Style.font.caption
            text: "\u{F018D} " + otherEntry.modelData.name + "  ·  " + otherEntry.modelData.note
          }
          MouseArea {
            id: otherArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openTerminal(otherEntry.modelData)
          }
        }
      }

      PlainText {
        width: parent.width
        font.pixelSize: Style.font.caption
        opacity: 0.6
        text: strings.tn("upToDate", root.upToDate).arg(Commons.I18n.formatNumber(root.upToDate))
      }

      // How often to check by itself (also at login and after a wake).
      Flow {
        width: parent.width
        spacing: Style.space(6)
        PlainText {
          font.pixelSize: Style.font.caption
          opacity: 0.6
          text: strings.t("checkEvery")
          height: Style.space(28)
          verticalAlignment: Text.AlignVCenter
        }
        Repeater {
          model: root.intervals
          Chip {
            required property var modelData
            label: strings.t("interval." + modelData.key)
            selected: root.info.interval === modelData.key
            enabledChip: root.running === ""
            onClicked: root.run("interval", ["interval", modelData.key])
          }
        }
      }
    }
  }
}
