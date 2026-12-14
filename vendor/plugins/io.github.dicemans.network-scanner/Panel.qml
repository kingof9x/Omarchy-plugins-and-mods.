import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Model.js" as Model

// Who is on your network: one click sweeps the local subnet and lists every
// device — compact (IP and latency) or extended (name, MAC, vendor, rDNS).
//
// All probing goes through bin/netscan-ctl. Keeping the shell out of ping,
// ip and avahi output formats means a broken assumption is fixed in a script
// you can run in a terminal, not in a QML file that only misbehaves once the
// bar is up. Scans run only when asked: no periodic traffic, ever.
Panel {
  id: root
  moduleName: "io.github.dicemans.network-scanner"
  ipcTarget: "io.github.dicemans.network-scanner"
  manageIpc: false

  // ---------------------------------------------------------------- settings
  // Tolerant of both the boolean the settings UI writes and the string an
  // `omarchy bar set` from the terminal leaves behind.
  readonly property bool extendedDefault: String(setting("extendedView", false)) === "true"
  readonly property bool showCount: String(setting("showCount", true)) !== "false"

  // ------------------------------------------------------------------- state
  property var rows: []
  property var network: null
  property string scanError: ""
  property bool scanning: false
  property string scannedAt: ""
  property string notice: ""
  property var brokenDeps: []
  property bool fixBusy: false

  // The view the user toggles; starts on the configured default.
  property bool extendedView: root.extendedDefault

  property int selectedIndex: 0
  property bool cursorActive: false
  property int scanElapsed: 0

  // The copy menu: which row it belongs to (null = closed) and the keyboard
  // cursor within it.
  property var copyMenuRow: null
  property int copyMenuIndex: 0
  readonly property bool copyMenuOpen: root.copyMenuRow !== null

  // The helper ships inside the plugin, so its path is derived from this
  // file's own location rather than assumed to be on PATH.
  readonly property string helperPath: {
    var url = String(Qt.resolvedUrl("bin/netscan-ctl"))
    return url.indexOf("file://") === 0 ? url.substring(7) : url
  }

  readonly property bool hasScanned: root.scannedAt !== ""
  readonly property string countBadge: root.showCount && root.hasScanned && !button.vertical
    ? String(root.rows.length) : ""

  readonly property color hoverFill: bar ? Style.hoverFillFor(bar.foreground, Color.accent) : "transparent"
  readonly property color selectedFill: bar ? Style.selectedFillFor(bar.foreground, Color.accent) : "transparent"

  // --------------------------------------------------------------- behaviour
  function rowAt(index) {
    return index >= 0 && index < rows.length ? rows[index] : null
  }

  function refreshNetwork() {
    if (!netProc.running) netProc.running = true
    if (!depsProc.running) depsProc.running = true
  }

  // The setup repair goes through polkit, so the click may be answered by a
  // password dialog rather than a result. Its own busy slot: it must not
  // block, or be blocked by, a scan.
  function fixDeps() {
    if (fixProc.running) return
    scanError = ""
    fixBusy = true
    fixProc.running = true
  }

  function scan() {
    if (scanProc.running) return
    closeCopyMenu()
    scanError = ""
    notice = ""
    scanElapsed = 0
    scanning = true
    scanProc.running = true
  }

  function applyScan(raw) {
    rows = Model.parseScan(raw)
    scannedAt = Qt.formatTime(new Date(), "HH:mm")
    selectedIndex = Model.clampIndex(selectedIndex, rows.length)
  }

  // A click on a device does not copy anything yet: it asks what to copy.
  function openCopyMenu(row) {
    if (!row) return
    copyMenuRow = row
    copyMenuIndex = 0
  }

  function closeCopyMenu() {
    copyMenuRow = null
  }

  function activateCopyMenu() {
    var options = Model.copyOptions(copyMenuRow)
    if (copyMenuIndex < 0 || copyMenuIndex >= options.length) return
    var option = options[copyMenuIndex]
    closeCopyMenu()
    copyValue(option)
  }

  // Both copyable values were validated by the helper before they ever
  // reached a row — a dotted-quad IP, a colon-hex MAC — so nothing
  // attacker-shaped reaches the clipboard command line.
  function copyValue(option) {
    if (!option || option.value === "") return
    Quickshell.execDetached(["wl-copy", "--", option.value])
    notice = option.value + " copied to clipboard"
  }

  function moveCursor(dy) {
    if (!cursorActive) { cursorActive = true; return }
    if (dy !== 0) selectedIndex = Model.clampIndex(selectedIndex + dy, rows.length)
  }

  function activateCursor() {
    // With nothing scanned yet there is exactly one thing Enter can mean,
    // so it works before the cursor is revealed.
    if (rows.length === 0) { scan(); return }
    if (!cursorActive) { cursorActive = true; return }
    openCopyMenu(rowAt(selectedIndex))
  }

  function focusRow(index) {
    cursorActive = true
    selectedIndex = index
  }

  IpcHandler {
    target: "io.github.dicemans.network-scanner"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.toggle() }

    // Starts a sweep without opening the panel — bindable to a key.
    function scan(): void { root.scan() }
  }

  // ---------------------------------------------------------------- processes
  Process {
    id: netProc
    command: [root.helperPath, "network"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.network = Model.parseNetwork(text) }
    stderr: StdioCollector { waitForEnd: true; onStreamFinished: if (text.trim() !== "") root.scanError = Model.clipDiag(text) }
  }

  Process {
    id: depsProc
    command: [root.helperPath, "deps"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.brokenDeps = Model.parseDeps(text) }
    stderr: StdioCollector { waitForEnd: true; onStreamFinished: {} }
  }

  Process {
    id: fixProc
    command: [root.helperPath, "fix-deps"]
    stderr: StdioCollector { waitForEnd: true; onStreamFinished: root.scanError = Model.clipDiag(text) }
    onExited: {
      root.fixBusy = false
      root.refreshNetwork()
    }
  }

  Process {
    id: scanProc
    command: [root.helperPath, "scan"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.applyScan(text) }
    stderr: StdioCollector { waitForEnd: true; onStreamFinished: root.scanError = Model.clipDiag(text) }
    onExited: root.scanning = false
  }

  Timer {
    interval: 5000
    running: root.notice !== ""
    repeat: false
    onTriggered: root.notice = ""
  }

  // The seconds counter under the progress bar: a sweep has no percentage to
  // report, but "8 s" moving is the difference between working and stuck.
  Timer {
    interval: 1000
    running: root.scanning
    repeat: true
    onTriggered: root.scanElapsed++
  }

  onOpenedChanged: {
    if (!opened) { closeCopyMenu(); return }
    refreshNetwork()
    cursorActive = false
    selectedIndex = Model.clampIndex(selectedIndex, rows.length)
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.countBadge !== ""
      ? root.countBadge + " " + Model.GLYPH.network
      : Model.GLYPH.network
    slotSize: Style.bar.iconSlot * (root.countBadge !== "" ? 2 : 1)
    tooltipText: root.scanError !== ""
      ? Model.errorText(root.scanError)
      : Model.summary(root.rows, root.network, root.scannedAt)
    onPressed: function (mouseButton) { root.toggle() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(root.extendedView ? 420 : 300))
    // The copy menu is drawn inside the panel, so the panel must be tall
    // enough to hold it even when the list behind is short.
    contentHeight: panel.fittedContentHeight(
      root.copyMenuOpen ? Math.max(column.implicitHeight, Style.space(200)) : column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function (dx, dy) {
        // While the copy menu is up it owns the keys: up/down walk its
        // rows, nothing reaches the device list behind it.
        if (root.copyMenuOpen) {
          if (dy !== 0) root.copyMenuIndex = Model.clampIndex(
            root.copyMenuIndex + dy, Model.copyOptions(root.copyMenuRow).length)
          return
        }
        root.moveCursor(dy)
      }
      onActivateRequested: {
        if (root.copyMenuOpen) root.activateCopyMenu()
        else root.activateCursor()
      }
      onCloseRequested: {
        if (root.copyMenuOpen) root.closeCopyMenu()
        else root.close()
      }
      onTextKey: function (key) {
        if (root.copyMenuOpen) return
        if (key === "s" || key === "r") { root.scan(); return }
        if (key === "v") { root.extendedView = !root.extendedView; return }
      }
      onTabRequested: function (direction) { if (!root.copyMenuOpen) root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(12)

        // ---------- Hero: icon · title/summary · view toggle ----------
        Item {
          width: parent.width
          implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight)

          Text {
            textFormat: Text.PlainText
            id: heroIcon
            text: Model.GLYPH.network
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.display
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Column {
            id: heroLabels
            anchors.left: heroIcon.right
            anchors.leftMargin: Style.space(14)
            anchors.right: viewToggle.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              textFormat: Text.PlainText
              text: "Network Scanner"
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              textFormat: Text.PlainText
              text: {
                if (root.scanError !== "") return Model.errorText(root.scanError).toUpperCase()
                if (root.scanning) return "SCANNING…"
                if (root.hasScanned) return Model.summary(root.rows, root.network, root.scannedAt).toUpperCase()
                return Model.networkText(root.network).toUpperCase()
              }
              color: root.scanError !== "" ? root.bar.urgent : Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.2
              elide: Text.ElideRight
              width: parent.width
            }
          }

          PanelActionButton {
            id: viewToggle
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            iconText: root.extendedView ? Model.GLYPH.collapse : Model.GLYPH.expand
            tooltipText: (root.extendedView
              ? "Compact view — IP and latency only"
              : "Extended view — name, MAC, vendor, reverse DNS") + "  ·  key: v"
            foreground: root.bar.foreground
            hoverColor: root.bar.foreground
            fontFamily: root.bar.fontFamily
            onClicked: root.extendedView = !root.extendedView
          }
        }

        PanelSeparator { foreground: root.bar.foreground }

        // ---------- The scan button: the panel's one verb ----------
        BorderSurface {
          id: scanButton
          readonly property color tone: root.scanning ? Util.alpha(root.bar.foreground, 0.38) : Color.accent

          width: Math.min(parent.width, Style.space(240))
          height: Style.space(38)
          anchors.horizontalCenter: parent.horizontalCenter
          radius: Style.cornerRadius
          color: scanMouse.containsMouse && !root.scanning ? Util.alpha(Color.accent, 0.12) : "transparent"
          borderSpec: Border.flat(scanButton.tone, Style.normalBorderWidth)

          Row {
            anchors.centerIn: parent
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: Model.GLYPH.scan
              color: scanButton.tone
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.heading
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              textFormat: Text.PlainText
              text: root.scanning ? "Scanning…" : (root.hasScanned ? "Scan again" : "Scan network")
              color: root.scanning ? Qt.darker(root.bar.foreground, 1.4) : root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          MouseArea {
            id: scanMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !root.scanning
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.scan()
          }

          PanelToolTip {
            visible: scanMouse.containsMouse
            text: root.scanning
              ? "Probing the local subnet"
              : "Ping-sweep the local subnet and list every answering device. Local traffic only, a few seconds.  ·  key: s"
            fontFamily: root.bar.fontFamily
          }
        }

        // ---------- Setup: offer the fix, not just the diagnosis ----------
        // The scan runs regardless — this card is about what a fresh
        // machine is silently missing: device names, vendors, clipboard.
        Column {
          width: parent.width
          spacing: Style.space(8)
          visible: root.brokenDeps.length > 0 && !root.scanning

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: Model.depsText(root.brokenDeps)
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          BorderSurface {
            id: fixButton
            readonly property color tone: root.fixBusy ? Util.alpha(root.bar.foreground, 0.38) : Color.accent

            width: Math.min(parent.width, Style.space(240))
            height: Style.space(34)
            anchors.horizontalCenter: parent.horizontalCenter
            radius: Style.cornerRadius
            color: fixMouse.containsMouse && !root.fixBusy ? Util.alpha(Color.accent, 0.12) : "transparent"
            borderSpec: Border.flat(fixButton.tone, Style.normalBorderWidth)

            Row {
              anchors.centerIn: parent
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: Model.GLYPH.fix
                color: fixButton.tone
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.heading
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: root.fixBusy ? "Setting up…" : "Install missing pieces"
                color: root.fixBusy ? Qt.darker(root.bar.foreground, 1.4) : root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.body
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            MouseArea {
              id: fixMouse
              anchors.fill: parent
              hoverEnabled: true
              enabled: !root.fixBusy
              cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: root.fixDeps()
            }

            // Installing packages is a real system change: the tooltip says
            // exactly what the click will do with root before it is clicked.
            PanelToolTip {
              visible: fixMouse.containsMouse
              text: root.fixBusy
                ? "Installing and activating"
                : Model.depsText(root.brokenDeps)
                  + " Installs from the official repos and enables avahi-daemon when needed (asks for authorization)."
              fontFamily: root.bar.fontFamily
            }
          }
        }

        // ---------- Scan in progress: the old list steps aside ----------
        Column {
          width: parent.width
          spacing: Style.space(8)
          visible: root.scanning

          // No percentage exists for a sweep, so the bar is honest about it:
          // an accent segment shuttling across the track, with the elapsed
          // seconds underneath doing the real reassurance.
          Rectangle {
            id: progressTrack
            width: parent.width
            height: Style.space(6)
            radius: height / 2
            color: Util.alpha(root.bar.foreground, 0.15)

            Rectangle {
              id: progressSegment
              readonly property real travel: progressTrack.width - width
              width: progressTrack.width / 3
              height: parent.height
              radius: height / 2
              color: Color.accent

              SequentialAnimation on x {
                loops: Animation.Infinite
                running: root.scanning
                NumberAnimation { from: 0; to: progressSegment.travel; duration: 900; easing.type: Easing.InOutQuad }
                NumberAnimation { from: progressSegment.travel; to: 0; duration: 900; easing.type: Easing.InOutQuad }
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "Probing the subnet… " + root.scanElapsed + " s"
            color: Qt.darker(root.bar.foreground, 1.4)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
          }
        }

        // ---------- Empty state ----------
        Text {
          textFormat: Text.PlainText
          visible: !root.scanning && root.scanError === "" && root.rows.length === 0
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: root.hasScanned ? "No devices answered" : "Nothing scanned yet"
          color: Qt.darker(root.bar.foreground, 1.5)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.body
          wrapMode: Text.WordWrap
        }

        // ---------- Device rows ----------
        // ListView, not Repeater+Column: seventy devices must scroll inside
        // a capped viewport, not push the panel past the screen edge. Hidden
        // while a scan runs so stale rows never sit under the progress bar.
        ListView {
          id: deviceList
          width: parent.width
          height: Math.min(contentHeight, Style.space(380))
          visible: !root.scanning && root.rows.length > 0
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          interactive: contentHeight > height
          model: root.rows
          currentIndex: root.cursorActive ? root.selectedIndex : -1
          onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)

          ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

          delegate: DeviceRow {
            required property var modelData
            required property int index
            width: ListView.view.width
            row: modelData
            rowIndex: index
          }
        }

        // ---------- Errors and good news ----------
        Text {
          textFormat: Text.PlainText
          visible: root.scanError !== ""
          width: parent.width
          text: Model.errorText(root.scanError)
          color: root.bar.urgent
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        Text {
          textFormat: Text.PlainText
          visible: root.notice !== ""
          width: parent.width
          text: root.notice
          color: Color.accent
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }

      // ---------- Copy menu ----------
      // Drawn over the list, like a dialog: pick what the click copies. The
      // caption under each label shows the exact value that will land on
      // the clipboard, so there is never a surprise paste.
      Rectangle {
        id: copyMenu
        anchors.fill: parent
        z: 20
        visible: root.copyMenuOpen
        color: Util.alpha(root.bar ? root.bar.background : Color.background, 0.78)

        MouseArea { anchors.fill: parent; onClicked: root.closeCopyMenu() }

        BorderSurface {
          width: Math.min(parent.width - Style.space(24), Style.space(300))
          height: menuCol.implicitHeight + Style.space(24)
          anchors.centerIn: parent
          clip: true
          color: root.bar ? root.bar.background : Color.background
          borderSpec: Border.flat(Color.accent, Style.normalBorderWidth)
          radius: Style.cornerRadius

          MouseArea { anchors.fill: parent; onClicked: {} }

          Column {
            id: menuCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(12)
            spacing: Style.space(3)

            Text {
              textFormat: Text.PlainText
              text: {
                if (!root.copyMenuRow) return ""
                var name = Model.displayName(root.copyMenuRow)
                return name !== "" ? name : root.copyMenuRow.ip
              }
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
              bottomPadding: Style.space(4)
            }

            Repeater {
              model: root.copyMenuOpen ? Model.copyOptions(root.copyMenuRow) : []

              CursorSurface {
                id: menuRow
                required property var modelData
                required property int index

                width: menuCol.width
                implicitHeight: menuText.implicitHeight + Style.space(12)
                hasCursor: root.copyMenuIndex === index
                foreground: root.bar.foreground
                fill: root.hoverFill

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onContainsMouseChanged: if (containsMouse) root.copyMenuIndex = menuRow.index
                  onClicked: { root.copyMenuIndex = menuRow.index; root.activateCopyMenu() }
                }

                Column {
                  id: menuText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)
                  spacing: Style.space(1)

                  Text {
                    textFormat: Text.PlainText
                    text: menuRow.modelData.label
                    color: root.bar.foreground
                    font.family: root.bar.fontFamily
                    font.pixelSize: Style.font.body
                    width: parent.width
                    elide: Text.ElideRight
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: menuRow.modelData.value
                    color: Qt.darker(root.bar.foreground, 1.5)
                    font.family: root.bar.fontFamily
                    font.pixelSize: Style.font.caption
                    width: parent.width
                    elide: Text.ElideRight
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  // One device. Compact is a single line — IP left, latency right, nothing
  // else, as promised. Extended adds the name on the first line and a detail
  // line under it. Visuals come from CursorSurface state, never
  // containsMouse, so keyboard cursor and mouse can never paint two
  // highlights.
  component DeviceRow: CursorSurface {
    id: rowItem

    required property var row
    required property int rowIndex

    readonly property bool rowSelected: root.cursorActive && root.selectedIndex === rowItem.rowIndex
    readonly property string badge: Model.rowGlyph(rowItem.row)
    readonly property string name: Model.displayName(rowItem.row)

    hasCursor: rowSelected
    current: rowItem.row && (rowItem.row.self || rowItem.row.gateway)
    foreground: root.bar.foreground
    fill: root.hoverFill
    currentFill: root.selectedFill

    implicitHeight: rowContent.implicitHeight + Style.spacing.rowPaddingX

    // The whole row is the click target: with one gesture per device, making
    // it the row itself beats hunting a small icon. The click opens the
    // copy menu rather than copying outright.
    MouseArea {
      id: rowMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: if (containsMouse) root.focusRow(rowItem.rowIndex)
      onClicked: root.openCopyMenu(rowItem.row)
    }

    Item {
      id: rowContent
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Style.space(10)
      anchors.rightMargin: Style.space(10)
      implicitHeight: Math.max(rowInfo.implicitHeight, rowRight.implicitHeight)

      Column {
        id: rowInfo
        spacing: Style.space(1)
        anchors.left: parent.left
        anchors.right: rowRight.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter

        Row {
          spacing: Style.space(6)
          width: parent.width

          Text {
            textFormat: Text.PlainText
            visible: rowItem.badge !== ""
            text: rowItem.badge
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            text: rowItem.row ? rowItem.row.ip : ""
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            visible: root.extendedView && rowItem.name !== ""
            text: rowItem.name
            color: Qt.darker(root.bar.foreground, 1.3)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: root.extendedView
          text: Model.detailText(rowItem.row)
          color: Qt.darker(root.bar.foreground, 1.5)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
          width: parent.width
        }
      }

      Text {
        id: rowRight
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: Model.latencyText(rowItem.row)
        color: rowItem.row && rowItem.row.latency >= 0
          ? root.bar.foreground
          : Qt.darker(root.bar.foreground, 1.6)
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
  }
}
