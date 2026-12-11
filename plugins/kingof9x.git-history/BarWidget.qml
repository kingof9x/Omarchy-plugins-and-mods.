import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Change History: the git logs of ~/.config, /etc, ~/.agents, ~/.claude and Claude's memory, with undo by
// `git revert` (a new commit that reverses one; history is never rewritten).
// /etc is root-owned, so its undo and snapshot run through pkexec.
// The last tab, Packages, is not a repo: it lists installed software (packages.sh, read-only).
// 2026-12-10, Claude Code session, asked by kingof9x: a Tasks tab after Packages. It lists one record
// per Claude task (`tasks list --json`, ~/.agents/bin/tasks) with its parts and its undo/redo log.
// Undo and Redo open a terminal (undo-task / redo-task), so kingof9x sees the steps or reads the
// script before anything runs. Nothing is undone from the bar itself.
// 2026-12-10, Claude Code session, asked by kingof9x: a GitHub tab after Tasks. "Check" runs
// publish-repo.py check: it copies every plugin, mod and tool listed in the repo's sync/sources.tsv
// into a temporary copy of github.com/kingof9x/Omarchy-plugins-and-mods., finds new ones, removes
// private words and scans for secrets. "Publish" pushes that to a sync/ branch and opens (or updates)
// a pull request. Nothing reaches main until kingof9x merges the pull request on GitHub.
BarWidget {
  id: root
  moduleName: "kingof9x.git-history"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property var repos: [
    { key: "config", label: "Config", dir: root.home + "/.config", root: false },
    { key: "etc", label: "System", dir: "/etc", root: true },
    { key: "notes", label: "Notes", dir: root.home + "/.agents", root: false },
    { key: "claude", label: "Claude", dir: root.home + "/.claude", root: false },
    { key: "memory", label: "Memory", dir: root.home + "/.claude/projects/-home-kingof9x-Work/memory", root: false }
  ]
  property int tab: 0
  readonly property bool pkgTab: tab === repos.length
  readonly property bool tasksTab: tab === repos.length + 1
  readonly property bool repoTab: tab < repos.length
  readonly property var repo: repos[Math.min(tab, repos.length - 1)]
  readonly property int repoDirty: repoTab ? (dirty[tab] || 0) : 0

  // Tasks tab
  property var taskData: ({ tasks: [], snapshots: [] })
  property bool tasksLoaded: false
  property string openTask: ""
  function refreshTasks() { if (!tasksProc.running) tasksProc.running = true }
  // A terminal runs the command; the tag is checked first and is only [a-z0-9-].
  function taskTerminal(cmd, tag) {
    if (tag !== "" && !Model.isTag(tag)) return
    Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation",
      root.home + "/.local/bin/" + cmd + (tag !== "" ? " " + tag : "")])
    root.popupOpen = false
  }

  // GitHub tab (publish-repo.py). Runs only when kingof9x presses Check or Publish: no timer.
  readonly property bool ghTab: tab === repos.length + 2
  readonly property string ghRepoUrl: "https://github.com/kingof9x/Omarchy-plugins-and-mods."
  property var gh: Model.parsePublish("")
  property string ghState: ""        // "" | checking | checked | publishing | published | failed
  property bool ghConfirm: false
  property string ghOpenItem: ""
  readonly property bool ghBusy: ghState === "checking" || ghState === "publishing"
  readonly property bool ghCanPublish: ghState === "checked" && gh.error === "" && gh.blocks.length === 0 && gh.fileCount > 0
  function ghRun(mode) {
    if (ghProc.running) return
    ghConfirm = false
    ghOpenItem = ""
    ghState = mode === "publish" ? "publishing" : "checking"
    ghProc.command = ["/usr/bin/python3", "-I", Qt.resolvedUrl("publish-repo.py").toString().replace(/^file:\/\//, ""), mode]
    ghProc.running = true
  }
  // Opens only a URL that matches github.com/kingof9x/<repo>/pull/<n>, or the repo itself.
  function ghOpen(url) {
    if (url !== root.ghRepoUrl && !Model.isPrUrl(url)) return
    Quickshell.execDetached(["xdg-open", url])
    root.popupOpen = false
  }

  // Packages tab
  readonly property var pkgViews: [
    { key: "log", label: "Recent" },
    { key: "repo", label: "Repo" },
    { key: "aur", label: "AUR" },
    { key: "appimage", label: "AppImage" },
    { key: "sandboxed", label: "Snap / Flatpak" },
    { key: "binary", label: "Other" }
  ]
  property string pkgView: "log"
  property bool showDeps: false
  property var pkgData: ({})
  property bool pkgLoaded: false
  readonly property var pkgList: {
    var l = pkgData[pkgView] || []
    if ((pkgView === "repo" || pkgView === "aur") && !showDeps) l = l.filter(function(p) { return p.extra === "1" })
    return l
  }
  function pkgCount(key) {
    var l = pkgData[key] || []
    if ((key === "repo" || key === "aur") && !showDeps) return l.filter(function(p) { return p.extra === "1" }).length
    return l.length
  }
  function refreshPackages() { if (!pkgProc.running) pkgProc.running = true }

  property bool popupOpen: false
  function close() { popupOpen = false; resetSelection() }

  property var commits: repos.map(function() { return [] })
  property var dirty: repos.map(function() { return 0 })
  property var changes: repos.map(function() { return [] })   // uncommitted files per repo
  property string diffPath: ""        // the file whose diff is shown; "" = none
  property var diffLines: []
  property int diffTotal: 0
  property string diffError: ""
  readonly property int dirtyTotal: dirty.reduce(function(a, b) { return a + b }, 0)
  property string openSha: ""
  property string confirmSha: ""
  property bool confirmSnapshot: false
  property string message: ""
  property bool messageBad: false
  property string userName: ""
  property string userEmail: ""
  property double now: Date.now()  // ms since 1970: too big for a QML int (32-bit)
  readonly property bool anyDirty: dirtyTotal > 0

  function resetSelection() { openSha = ""; confirmSha = ""; confirmSnapshot = false; diffPath = ""; diffLines = []; diffError = "" }

  // Diff of one uncommitted file. Paths come from git status and go in as
  // arguments after "--", never through a shell.
  function diffArgs(f) {
    return f.untracked ? ["diff", "--no-index", "--", "/dev/null", f.path] : ["diff", "HEAD", "--", f.path]
  }
  function toggleDiff(f) {
    if (diffPath === f.path) { diffPath = ""; diffLines = []; return }
    diffPath = f.path
    diffLines = []
    diffTotal = 0
    diffError = ""
    diffProc.running = false
    diffProc.command = gitBase(repo).concat(["--no-pager", "-c", "color.ui=never", "-c", "core.quotePath=false"]).concat(diffArgs(f))
    diffProc.running = true
  }
  // The whole diff (or one file's) in a terminal, with less, to scroll freely.
  function diffInTerminal(f) {
    var git = ["git", "-c", "safe.directory=" + repo.dir, "-c", "color.ui=always"]
    var args = f ? diffArgs(f) : ["diff", "HEAD"]
    Quickshell.execDetached(["omarchy-launch-terminal", "--dir=" + repo.dir, "--", "env", "LESS=R"].concat(git).concat(args))
  }

  function gitBase(r) { return ["git", "-C", r.dir, "-c", "safe.directory=" + r.dir] }

  function refresh() {
    root.now = Date.now()
    for (var i = 0; i < repos.length; i++) {
      logProcs.itemAt(i).running = true
      statusProcs.itemAt(i).running = true
    }
    identityProc.running = true
    if (pkgTab) refreshPackages()
    if (tasksTab) refreshTasks()
  }

  // Runs a fixed git script for repo r, as root when the repo needs it.
  // Every value passed in is validated or comes from git config, and is
  // handed over as a positional argument, never spliced into the script.
  function runAction(r, script, args, doneText, followUp) {
    if (actionProc.running) return
    var cmd = r.root ? ["/usr/bin/pkexec", "/usr/bin/bash", "-c", script, "x"] : ["/usr/bin/bash", "-c", script, "x"]
    actionProc.repoIndex = root.tab
    actionProc.doneText = doneText
    actionProc.followUp = followUp || []
    actionProc.command = cmd.concat([r.dir, root.userName, root.userEmail]).concat(args)
    root.message = r.root ? "Waiting for your password…" : "Working…"
    root.messageBad = false
    actionProc.running = true
  }

  function undo(c) {
    if (!Model.isSha(c.sha) || root.dirty[root.tab] > 0) return
    var script = 'set -e; d=$1; n=$2; e=$3; sha=$4; '
      + 'g() { git -C "$d" -c safe.directory="$d" -c user.name="$n" -c user.email="$e" "$@"; }; '
      + 'g revert --no-edit "$sha" || { g revert --abort 2>/dev/null; echo "a later change touched the same lines" >&2; exit 1; }'
    var follow = root.repo.root ? Model.etcFollowUp(c.files) : []
    runAction(root.repo, script, [c.sha], "Undone: " + c.subject, follow)
  }

  function snapshot() {
    var script = 'set -e; d=$1; n=$2; e=$3; '
      + 'g() { git -C "$d" -c safe.directory="$d" -c user.name="$n" -c user.email="$e" "$@"; }; '
      + 'g add -A; g commit -q -m "Outside changes (not Claude): committed from Change History" -m "Committed by hand from the Change History bar widget before an undo. Not part of any Claude task."'
    runAction(root.repo, script, [], "Committed the current changes", [])
  }

  Repeater {
    id: logProcs
    model: root.repos.length
    Item {
      required property int index
      property alias running: proc.running
      Process {
        id: proc
        command: root.gitBase(root.repos[index]).concat(["log", "-n", "40",
          "--format=%x1e%H%x1f%ct%x1f%s%x1f%b%x1d", "--name-only"])
        stdout: StdioCollector {
          waitForEnd: true
          onStreamFinished: {
            var c = root.commits.slice()
            c[index] = Model.parseLog(text)
            root.commits = c
          }
        }
      }
    }
  }

  Repeater {
    id: statusProcs
    model: root.repos.length
    Item {
      required property int index
      property alias running: proc.running
      Process {
        id: proc
        command: root.gitBase(root.repos[index]).concat(["-c", "core.quotePath=false",
          "status", "--porcelain", "-uall", "--ignore-submodules=dirty"])
        stdout: StdioCollector {
          waitForEnd: true
          onStreamFinished: {
            var files = Model.parseStatus(text)
            var c = root.changes.slice()
            c[index] = files.slice(0, Model.MAX_CHANGED)
            root.changes = c
            var d = root.dirty.slice()
            d[index] = files.length
            root.dirty = d
          }
        }
      }
    }
  }

  Process {
    id: identityProc
    command: ["git", "-C", root.home + "/.config", "config", "--get-regexp", "^user\\.(name|email)$"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var lines = String(text).split("\n")
        for (var i = 0; i < lines.length; i++) {
          var m = lines[i].match(/^user\.(name|email) (.+)$/)
          if (!m) continue
          if (m[1] === "name") root.userName = m[2].slice(0, 100)
          else root.userEmail = m[2].slice(0, 200)
        }
      }
    }
  }

  Process {
    id: actionProc
    property int repoIndex: 0
    property string doneText: ""
    property var followUp: []
    stderr: StdioCollector { id: actionErr; waitForEnd: true }
    onExited: function(code) {
      if (code === 0) {
        root.message = doneText + (followUp.length ? "\n" + followUp.join("\n") : "")
        root.messageBad = followUp.length > 0
        Quickshell.execDetached(["notify-send", "Change History", root.message])
      } else if (code === 126 || code === 127) {
        root.message = "Cancelled."
        root.messageBad = false
      } else {
        var errLines = String(actionErr.text || "git failed").trim().split("\n")
        root.message = "Didn't work: " + errLines[errLines.length - 1].slice(0, 240)
        root.messageBad = true
      }
      root.resetSelection()
      root.refresh()
    }
  }

  Process {
    id: diffProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var d = Model.parseDiff(text)
        root.diffLines = d.lines
        root.diffTotal = d.total
        if (d.lines.length === 0 && root.diffError === "") root.diffError = "No differences in content (only file mode or line endings, or the file is binary)."
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: { var t = String(text).trim(); if (t !== "") root.diffError = t.split("\n").pop().slice(0, 240) }
    }
  }

  Process {
    id: pkgProc
    command: ["/usr/bin/bash", Qt.resolvedUrl("packages.sh").toString().replace(/^file:\/\//, "")]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: { root.pkgData = Model.parsePackages(text); root.pkgLoaded = true }
    }
  }

  Process {
    id: tasksProc
    command: [root.home + "/.local/bin/tasks", "list", "--json"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: { root.taskData = Model.parseTasks(text); root.tasksLoaded = true }
    }
  }

  Process {
    id: ghProc
    stdout: StdioCollector { id: ghOut; waitForEnd: true }
    stderr: StdioCollector { id: ghErr; waitForEnd: true }
    onExited: function(code) {
      var r = Model.parsePublish(ghOut.text)
      if (code !== 0 && code !== 2 && r.error === "") {
        var e = String(ghErr.text || "").trim().split("\n")
        r.error = (e[e.length - 1] || "publish-repo.py failed").slice(0, 300)
      }
      var publishing = root.ghState === "publishing"
      root.gh = r
      root.ghState = r.error !== "" ? "failed" : publishing && r.pr !== "" ? "published" : "checked"
      if (root.ghState === "published")
        Quickshell.execDetached(["notify-send", "Change History", "Sent to GitHub. Merge the pull request to finish."])
    }
  }

  Timer {
    interval: 60000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F02DA}"
    active: root.anyDirty
    tooltipText: root.anyDirty
      ? strings.t("tooltip.dirty").arg(root.dirtyTotal)
      : strings.t("tooltip")
    onPressed: function(mouseButton) {
      root.popupOpen = !root.popupOpen
      if (root.popupOpen) { root.message = ""; root.resetSelection(); root.refresh() }
    }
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
    property bool danger: false
    signal clicked()
    implicitWidth: chipText.implicitWidth + Style.space(20)
    implicitHeight: chipText.implicitHeight + Style.space(12)
    radius: Style.cornerRadius
    color: selected ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.25)
      : chipArea.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
    border.width: 1
    border.color: danger ? Commons.Color.urgent : Qt.rgba(1, 1, 1, 0.18)
    PlainText {
      id: chipText
      anchors.centerIn: parent
      text: chip.label
      color: chip.danger ? Commons.Color.urgent : Commons.Color.popups.text
      font.pixelSize: Style.font.caption
    }
    MouseArea {
      id: chipArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: chip.clicked()
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(440))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      // Flow, not Row: the tabs wrap onto a second line instead of being cut off.
      Flow {
        width: parent.width
        spacing: Style.space(6)
        Repeater {
          model: root.repos
          Chip {
            required property var modelData
            required property int index
            label: modelData.label + (root.dirty[index] > 0 ? " ●" : "")
            selected: root.tab === index
            onClicked: { root.tab = index; root.resetSelection(); root.message = "" }
          }
        }
        Chip {
          label: "Packages"
          selected: root.pkgTab
          onClicked: { root.tab = root.repos.length; root.resetSelection(); root.message = ""; root.refreshPackages() }
        }
        Chip {
          label: "Tasks"
          selected: root.tasksTab
          onClicked: { root.tab = root.repos.length + 1; root.resetSelection(); root.message = ""; root.refreshTasks() }
        }
        Chip {
          label: "GitHub"
          selected: root.ghTab
          onClicked: { root.tab = root.repos.length + 2; root.resetSelection(); root.message = "" }
        }
      }

      PlainText {
        width: parent.width
        text: root.ghTab
          ? "Omarchy-plugins-and-mods. on GitHub (public)"
            + (root.gh.last > 0 ? " · main last changed " + Model.ago(root.gh.last, root.now) : "")
          : root.tasksTab
          ? (root.tasksLoaded ? "Claude's tasks · " + root.taskData.tasks.length + " · undo or redo a whole task or parts of it" : "Reading tasks…")
          : root.pkgTab
          ? (pkgProc.running && !root.pkgLoaded ? "Reading installed software…"
             : "Installed software · " + root.pkgList.length + " shown"
               + (root.pkgView === "log" ? " (installs and removals, newest first)" : ""))
          : root.repo.dir + " · " + root.commits[root.tab].length + " latest changes"
        opacity: 0.6
        font.pixelSize: Style.font.caption
      }

      // Uncommitted changes block undo: commit them first (commit before, then after).
      Rectangle {
        visible: root.repoDirty > 0
        width: parent.width
        implicitHeight: dirtyCol.implicitHeight + Style.space(12)
        radius: Style.cornerRadius
        color: Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.12)
        Column {
          id: dirtyCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          anchors.margins: Style.space(8)
          spacing: Style.space(6)
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            font.pixelSize: Style.font.caption
            text: root.repoDirty + " uncommitted change(s). Commit them before undoing anything. Click a file to see what changed."
          }
          Repeater {
            model: root.repoTab ? root.changes[root.tab] : []
            Column {
              id: changeEntry
              required property var modelData
              readonly property bool open: root.diffPath === modelData.path
              width: dirtyCol.width
              spacing: Style.space(4)
              Rectangle {
                width: parent.width
                implicitHeight: changeText.implicitHeight + Style.space(6)
                radius: Style.cornerRadius
                color: changeArea.containsMouse || changeEntry.open ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                PlainText {
                  id: changeText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.leftMargin: Style.space(4)
                  elide: Text.ElideMiddle
                  font.pixelSize: Style.font.caption
                  text: (changeEntry.open ? "\u{F0140} " : "\u{F0142} ") + changeEntry.modelData.label + "  " + changeEntry.modelData.path
                }
                MouseArea {
                  id: changeArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.toggleDiff(changeEntry.modelData)
                }
              }
              // The diff, coloured by line: + accent, - urgent, @@ warning.
              Rectangle {
                visible: changeEntry.open
                width: parent.width
                implicitHeight: diffCol.implicitHeight + Style.space(8)
                radius: Style.cornerRadius
                color: Qt.rgba(0, 0, 0, 0.25)
                Column {
                  id: diffCol
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.top: parent.top
                  anchors.margins: Style.space(4)
                  spacing: Style.space(4)
                  PlainText {
                    visible: diffProc.running
                    font.pixelSize: Style.font.caption
                    opacity: 0.6
                    text: "Reading the diff…"
                  }
                  PlainText {
                    visible: root.diffError !== ""
                    width: parent.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: Style.font.caption
                    color: Commons.Color.warning
                    text: root.diffError
                  }
                  ListView {
                    id: diffView
                    width: parent.width
                    height: Math.min(contentHeight, Style.space(320))
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: changeEntry.open ? root.diffLines : []
                    delegate: PlainText {
                      required property var modelData
                      width: diffView.width
                      elide: Text.ElideRight
                      font.pixelSize: Style.font.caption
                      text: modelData.text === "" ? " " : modelData.text
                      color: modelData.kind === "add" ? Commons.Color.accent
                        : modelData.kind === "del" ? Commons.Color.urgent
                        : modelData.kind === "hunk" ? Commons.Color.warning
                        : Commons.Color.popups.text
                      opacity: modelData.kind === "meta" ? 0.5 : 1
                      font.bold: modelData.kind === "meta" && modelData.text.indexOf("diff ") === 0
                    }
                  }
                  PlainText {
                    visible: root.diffTotal > root.diffLines.length
                    font.pixelSize: Style.font.caption
                    opacity: 0.6
                    text: "Showing " + root.diffLines.length + " of " + root.diffTotal + " lines."
                  }
                  Chip {
                    label: "\u{F018D}  Open in terminal"
                    onClicked: root.diffInTerminal(changeEntry.modelData)
                  }
                }
              }
            }
          }
          PlainText {
            visible: root.repoDirty > Model.MAX_CHANGED
            font.pixelSize: Style.font.caption
            opacity: 0.6
            text: "… and " + (root.repoDirty - Model.MAX_CHANGED) + " more"
          }
          Row {
            spacing: Style.space(6)
          Chip {
            label: root.confirmSnapshot
              ? (root.repo.root ? "Confirm: commit (asks for password)" : "Confirm: commit them")
              : "Commit current changes"
            onClicked: {
              if (root.confirmSnapshot) root.snapshot()
              else root.confirmSnapshot = true
            }
          }
          Chip {
            label: "Full diff in terminal"
            onClicked: root.diffInTerminal(null)
          }
          }
        }
      }

      PlainText {
        visible: root.message !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.message
        color: root.messageBad ? Commons.Color.urgent : Commons.Color.popups.text
        font.pixelSize: Style.font.caption
      }

      // ------------------------------------------------ Packages tab views
      Flow {
        visible: root.pkgTab
        width: parent.width
        spacing: Style.space(6)
        Repeater {
          model: root.pkgViews
          Chip {
            required property var modelData
            label: modelData.label + " " + root.pkgCount(modelData.key)
            selected: root.pkgView === modelData.key
            onClicked: root.pkgView = modelData.key
          }
        }
        Chip {
          visible: root.pkgView === "repo" || root.pkgView === "aur"
          label: root.showDeps ? "Hide dependencies" : "Show dependencies"
          onClicked: root.showDeps = !root.showDeps
        }
      }

      PlainText {
        visible: root.pkgTab && root.pkgLoaded && root.pkgList.length === 0
        width: parent.width
        wrapMode: Text.WordWrap
        opacity: 0.6
        font.pixelSize: Style.font.caption
        text: root.pkgView === "sandboxed" ? "No Snap or Flatpak apps (neither is installed)."
          : root.pkgView === "appimage" ? "No AppImages found in ~/Applications, ~/AppImages, ~/.local/bin, ~/bin, ~/Downloads, ~/Desktop or /opt."
          : "Nothing here."
      }

      ListView {
        id: pkgListView
        visible: root.pkgTab
        width: parent.width
        height: visible ? Math.min(contentHeight, Style.space(460)) : 0
        clip: true
        spacing: Style.space(2)
        boundsBehavior: Flickable.StopAtBounds
        model: root.pkgTab ? root.pkgList : []
        delegate: Rectangle {
          id: pkgRow
          required property var modelData
          width: pkgListView.width
          implicitHeight: pkgCol.implicitHeight + Style.space(8)
          radius: Style.cornerRadius
          color: pkgArea.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
          Column {
            id: pkgCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.space(6)
            anchors.rightMargin: Style.space(6)
            spacing: Style.space(1)
            PlainText {
              width: parent.width
              elide: Text.ElideRight
              text: pkgRow.modelData.name
              opacity: pkgRow.modelData.kind === "log" && pkgRow.modelData.version === "removed" ? 0.5 : 1
              font.strikeout: pkgRow.modelData.kind === "log" && pkgRow.modelData.version === "removed"
            }
            PlainText {
              width: parent.width
              elide: Text.ElideMiddle
              opacity: 0.6
              font.pixelSize: Style.font.caption
              text: Model.pkgCaption(pkgRow.modelData, root.now)
            }
          }
          MouseArea { id: pkgArea; anchors.fill: parent; hoverEnabled: true }
        }
      }

      ListView {
        id: list
        visible: root.repoTab
        width: parent.width
        height: visible ? Math.min(contentHeight, Style.space(460)) : 0
        clip: true
        spacing: Style.space(2)
        boundsBehavior: Flickable.StopAtBounds
        model: root.repoTab ? root.commits[root.tab] : []

        delegate: Column {
          id: entry
          required property var modelData
          readonly property bool expanded: root.openSha === modelData.sha
          width: list.width
          spacing: Style.space(4)

          Rectangle {
            width: parent.width
            implicitHeight: rowCol.implicitHeight + Style.space(10)
            radius: Style.cornerRadius
            color: rowArea.containsMouse || entry.expanded ? Qt.rgba(1, 1, 1, 0.07) : "transparent"

            Column {
              id: rowCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(6)
              anchors.rightMargin: Style.space(6)
              spacing: Style.space(2)
              PlainText {
                width: parent.width
                elide: Text.ElideRight
                text: entry.modelData.subject
                opacity: entry.modelData.undone ? 0.5 : 1
                font.strikeout: entry.modelData.undone
              }
              PlainText {
                width: parent.width
                elide: Text.ElideRight
                opacity: 0.6
                font.pixelSize: Style.font.caption
                text: Model.ago(entry.modelData.time, root.now) + " · " + entry.modelData.short
                  + " · " + entry.modelData.fileCount + (entry.modelData.fileCount === 1 ? " file" : " files")
                  + (entry.modelData.undone ? " · undone" : "")
                  + (entry.modelData.reverts ? " · an undo" : "")
              }
            }
            MouseArea {
              id: rowArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.confirmSha = ""
                root.openSha = entry.expanded ? "" : entry.modelData.sha
              }
            }
          }

          Column {
            visible: entry.expanded
            width: parent.width
            leftPadding: Style.space(10)
            spacing: Style.space(4)

            Repeater {
              model: entry.expanded ? entry.modelData.files : []
              PlainText {
                required property var modelData
                width: entry.width - Style.space(10)
                elide: Text.ElideMiddle
                font.pixelSize: Style.font.caption
                opacity: 0.8
                text: modelData
              }
            }
            PlainText {
              visible: entry.modelData.fileCount > entry.modelData.files.length
              font.pixelSize: Style.font.caption
              opacity: 0.6
              text: "… and " + (entry.modelData.fileCount - entry.modelData.files.length) + " more"
            }
            Row {
              spacing: Style.space(6)
              topPadding: Style.space(2)
              bottomPadding: Style.space(6)
              Chip {
                visible: root.repoDirty === 0 && !actionProc.running
                danger: root.confirmSha === entry.modelData.sha
                label: root.confirmSha === entry.modelData.sha
                  ? (root.repo.root ? "Confirm undo (asks for password)" : "Confirm undo")
                  : "\u{F054C}  Undo this change"
                onClicked: {
                  if (root.confirmSha === entry.modelData.sha) root.undo(entry.modelData)
                  else root.confirmSha = entry.modelData.sha
                }
              }
              Chip {
                visible: root.confirmSha === entry.modelData.sha
                label: "Cancel"
                onClicked: root.confirmSha = ""
              }
            }
          }
        }
      }

      // ------------------------------------------------ Tasks tab
      Column {
        visible: root.tasksTab
        width: parent.width
        spacing: Style.space(6)

        // Snapshots with notes; Take snapshot opens a terminal that asks for the note.
        Rectangle {
          width: parent.width
          implicitHeight: snapCol.implicitHeight + Style.space(12)
          radius: Style.cornerRadius
          color: Qt.rgba(1, 1, 1, 0.05)
          Column {
            id: snapCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.space(8)
            spacing: Style.space(3)
            PlainText {
              width: parent.width
              font.pixelSize: Style.font.caption
              font.bold: true
              text: "Snapshots taken with a note (newest 3 kept; all are in Menu > System > Snapshots)"
              wrapMode: Text.WordWrap
            }
            Repeater {
              model: root.taskData.snapshots
              PlainText {
                required property var modelData
                width: snapCol.width
                elide: Text.ElideRight
                font.pixelSize: Style.font.caption
                opacity: 0.8
                text: "#" + modelData.number + "  " + modelData.note + "  · " + Model.shortTime(modelData.time)
              }
            }
            PlainText {
              visible: root.taskData.snapshots.length === 0
              font.pixelSize: Style.font.caption
              opacity: 0.6
              text: "None yet."
            }
            Chip {
              label: "\u{F0100}  Take snapshot…"
              onClicked: root.taskTerminal("snapshot-note", "")
            }
          }
        }

        PlainText {
          visible: root.tasksLoaded && root.taskData.tasks.length === 0
          width: parent.width
          wrapMode: Text.WordWrap
          opacity: 0.6
          font.pixelSize: Style.font.caption
          text: "No tasks yet. Tasks from before 2026-12-10 have no record: see the repo tabs and ~/.agents/system-changes.md."
        }

        ListView {
          id: taskList
          width: parent.width
          height: root.tasksTab ? Math.min(contentHeight, Style.space(460)) : 0
          clip: true
          spacing: Style.space(2)
          boundsBehavior: Flickable.StopAtBounds
          model: root.tasksTab ? root.taskData.tasks : []

          delegate: Column {
            id: task
            required property var modelData
            readonly property bool expanded: root.openTask === modelData.tag
            readonly property bool canUndo: modelData.status === "done" || modelData.status === "partly undone"
            readonly property bool canRedo: modelData.status === "undone" || modelData.status === "partly undone"
            width: taskList.width
            spacing: Style.space(4)

            Rectangle {
              width: parent.width
              implicitHeight: taskHead.implicitHeight + Style.space(10)
              radius: Style.cornerRadius
              color: taskArea.containsMouse || task.expanded ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
              Column {
                id: taskHead
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(6)
                spacing: Style.space(2)
                PlainText {
                  width: parent.width
                  elide: Text.ElideRight
                  text: task.modelData.title
                  opacity: task.modelData.status === "undone" ? 0.5 : 1
                  font.strikeout: task.modelData.status === "undone"
                }
                PlainText {
                  width: parent.width
                  elide: Text.ElideRight
                  opacity: 0.6
                  font.pixelSize: Style.font.caption
                  color: task.modelData.status === "done" ? Commons.Color.popups.text
                    : task.modelData.status === "in progress" ? Commons.Color.popups.text : Commons.Color.warning
                  text: task.modelData.status + " · " + Model.shortTime(task.modelData.created) + " · "
                    + task.modelData.items.length + (task.modelData.items.length === 1 ? " part" : " parts")
                    + (task.modelData.log.length > 1 ? " · " + (task.modelData.log.length - 1) + " undo/redo" : "")
                }
              }
              MouseArea {
                id: taskArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openTask = task.expanded ? "" : task.modelData.tag
              }
            }

            Column {
              visible: task.expanded
              width: parent.width
              leftPadding: Style.space(10)
              spacing: Style.space(4)
              readonly property real innerWidth: task.width - Style.space(10)

              PlainText {
                width: parent.innerWidth
                wrapMode: Text.WordWrap
                font.pixelSize: Style.font.caption
                opacity: 0.8
                text: "Why: " + task.modelData.why + (task.modelData.askedBy ? "  (asked by " + task.modelData.askedBy + ")" : "")
                  + "\nTask: " + task.modelData.tag
                  + (task.modelData.snapshot ? "\nSnapshot before it: #" + task.modelData.snapshot.number + " " + task.modelData.snapshot.note : "")
              }
              PlainText {
                font.pixelSize: Style.font.caption
                font.bold: true
                text: "Parts"
              }
              Repeater {
                model: task.expanded ? task.modelData.items : []
                PlainText {
                  required property var modelData
                  width: task.width - Style.space(10)
                  elide: Text.ElideMiddle
                  font.pixelSize: Style.font.caption
                  opacity: modelData.state === "undone" ? 0.5 : 0.85
                  font.strikeout: modelData.state === "undone"
                  text: (modelData.state === "undone" ? "\u{F054C} " : modelData.state === "pending" ? "\u{F0150} " : "\u{F012C} ") + modelData.label
                }
              }
              PlainText {
                visible: task.modelData.log.length > 0
                font.pixelSize: Style.font.caption
                font.bold: true
                text: "Log (newest first)"
              }
              Repeater {
                model: task.expanded ? task.modelData.log : []
                Column {
                  id: logEntry
                  required property var modelData
                  width: task.width - Style.space(10)
                  spacing: Style.space(1)
                  PlainText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: Style.font.caption
                    color: logEntry.modelData.action === "undo" ? Commons.Color.warning : Commons.Color.popups.text
                    text: Model.shortTime(logEntry.modelData.time) + "  " + logEntry.modelData.action
                      + (logEntry.modelData.route ? " (" + logEntry.modelData.route + ")" : "")
                      + (logEntry.modelData.note ? ": " + logEntry.modelData.note : "")
                  }
                  Repeater {
                    model: logEntry.modelData.items
                    PlainText {
                      required property var modelData
                      width: logEntry.width
                      leftPadding: Style.space(10)
                      wrapMode: Text.WordWrap
                      font.pixelSize: Style.font.caption
                      opacity: 0.75
                      text: modelData.id + " " + modelData.status + ": " + modelData.reason
                        + (modelData.redo ? "\n  To put it back: " + modelData.redo : "")
                    }
                  }
                }
              }
              Flow {
                width: parent.innerWidth
                spacing: Style.space(6)
                topPadding: Style.space(2)
                bottomPadding: Style.space(6)
                Chip {
                  visible: task.canUndo
                  label: "\u{F054C}  Undo…"
                  onClicked: root.taskTerminal("undo-task", task.modelData.tag)
                }
                Chip {
                  visible: task.canRedo
                  label: "\u{F044E}  Redo…"
                  onClicked: root.taskTerminal("redo-task", task.modelData.tag)
                }
                Chip {
                  label: "\u{F0219}  Open record"
                  onClicked: {
                    if (!Model.isTag(task.modelData.tag)) return
                    Quickshell.execDetached(["omarchy-launch-editor", root.home + "/.agents/tasks/" + task.modelData.tag + "/TASK.md"])
                    root.popupOpen = false
                  }
                }
              }
            }
          }
        }
      }

      // ------------------------------------------------ GitHub tab
      // 2026-12-10, Claude Code session, asked by kingof9x: send new and changed plugins, mods and
      // tools to the public repo as a pull request. Check first; Publish needs a second tap.
      Column {
        visible: root.ghTab
        width: parent.width
        spacing: Style.space(6)

        PlainText {
          width: parent.width
          wrapMode: Text.WordWrap
          font.pixelSize: Style.font.caption
          opacity: 0.8
          text: root.ghState === "" ? "Check copies every plugin, mod and tool from this machine into a temporary copy of the repo, finds new ones, and scans for private words and secrets. Nothing is sent until you publish, and nothing reaches main until you merge the pull request."
            : root.ghState === "checking" ? "Checking… (copying and scanning, a few seconds)"
            : root.ghState === "publishing" ? "Sending to GitHub…"
            : root.ghState === "failed" ? "Didn't work: " + root.gh.error
            : root.ghState === "published" ? "Sent. Open the pull request, look at Files changed, and merge it."
            : root.gh.nothing !== "" || root.gh.fileCount === 0 ? "Nothing to send: the repo already matches this machine."
            : root.gh.blocks.length > 0 ? "Stopped: the scan found something that must not go to a public repo. Fix the lines below, then check again."
            : root.gh.itemCount + (root.gh.itemCount === 1 ? " item" : " items") + " to send, " + root.gh.fileCount
              + (root.gh.fileCount === 1 ? " file" : " files")
              + (root.gh.newCount > 0 ? ", " + root.gh.newCount + " new (they get a README to fill in)" : "")
              + (Model.isPrUrl(root.gh.base) ? ". Adds to the open sync pull request." : ". Opens a new pull request.")
          color: root.ghState === "failed" || root.gh.blocks.length > 0 ? Commons.Color.urgent : Commons.Color.popups.text
        }

        // What the scan stopped on: file and line only, never the value.
        Repeater {
          model: root.ghTab ? root.gh.blocks : []
          PlainText {
            required property var modelData
            width: parent.width
            elide: Text.ElideMiddle
            font.pixelSize: Style.font.caption
            color: Commons.Color.urgent
            text: "\u{F0026}  " + modelData.where + " · " + modelData.why
          }
        }
        Repeater {
          model: root.ghTab ? root.gh.warns : []
          PlainText {
            required property var modelData
            width: parent.width
            wrapMode: Text.WordWrap
            font.pixelSize: Style.font.caption
            color: Commons.Color.warning
            text: modelData
          }
        }

        ListView {
          id: ghList
          width: parent.width
          height: root.ghTab ? Math.min(contentHeight, Style.space(360)) : 0
          clip: true
          spacing: Style.space(2)
          boundsBehavior: Flickable.StopAtBounds
          model: root.ghTab && (root.ghState === "checked" || root.ghState === "published") ? root.gh.items : []
          delegate: Column {
            id: ghItem
            required property var modelData
            readonly property bool expanded: root.ghOpenItem === modelData.dest
            width: ghList.width
            spacing: Style.space(2)
            Rectangle {
              width: parent.width
              implicitHeight: ghItemText.implicitHeight + Style.space(8)
              radius: Style.cornerRadius
              color: ghArea.containsMouse || ghItem.expanded ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
              PlainText {
                id: ghItemText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Style.space(6)
                elide: Text.ElideMiddle
                font.pixelSize: Style.font.caption
                color: ghItem.modelData.status === "new" ? Commons.Color.accent : Commons.Color.popups.text
                text: (ghItem.expanded ? "\u{F0140} " : "\u{F0142} ") + (ghItem.modelData.status === "new" ? "NEW  " : "")
                  + ghItem.modelData.dest + "  · " + ghItem.modelData.count + (ghItem.modelData.count === 1 ? " file" : " files")
              }
              MouseArea {
                id: ghArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.ghOpenItem = ghItem.expanded ? "" : ghItem.modelData.dest
              }
            }
            Repeater {
              model: ghItem.expanded ? ghItem.modelData.files : []
              PlainText {
                required property var modelData
                width: ghItem.width
                leftPadding: Style.space(16)
                elide: Text.ElideMiddle
                font.pixelSize: Style.font.caption
                opacity: 0.75
                text: Model.fileStatusWord(modelData.status) + "  " + modelData.path
              }
            }
          }
        }

        Flow {
          width: parent.width
          spacing: Style.space(6)
          Chip {
            visible: !root.ghBusy
            label: root.ghState === "" ? "\u{F0450}  Check for changes" : "\u{F0450}  Check again"
            onClicked: root.ghRun("check")
          }
          Chip {
            visible: root.ghCanPublish
            danger: root.ghConfirm
            label: root.ghConfirm ? "Confirm: send to the public repo" : "\u{F0552}  Publish to GitHub"
            onClicked: {
              if (root.ghConfirm) root.ghRun("publish")
              else root.ghConfirm = true
            }
          }
          Chip {
            visible: root.ghConfirm && !root.ghBusy
            label: "Cancel"
            onClicked: root.ghConfirm = false
          }
          Chip {
            visible: root.gh.pr !== "" || Model.isPrUrl(root.gh.base)
            label: "\u{F04C2}  Open pull request"
            onClicked: root.ghOpen(root.gh.pr !== "" ? root.gh.pr : root.gh.base)
          }
          Chip {
            label: "\u{F02A4}  Open repo"
            onClicked: root.ghOpen(root.ghRepoUrl)
          }
        }
      }
    }
  }
}
