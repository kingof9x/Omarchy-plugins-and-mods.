import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Ui
import "HostGrammar.js" as G

// The scanner window: a range to scan, a table of what answered, and one
// action bar for the selected host.
//
// Everything about the network lives in bin/tekscan, which streams one JSON
// line per event. This file only renders those lines and hands the user's
// clicks back out — and every value it hands out (an IP, a MAC, a port) has
// to pass HostGrammar first, because a hostname is whatever a host chose to
// call itself and the terminal launcher shell-parses its arguments.
Item {
  id: root

  // ---------------- window lifecycle ---------------------------------------
  readonly property bool shown: window.visible
  property var openedOn: null

  function focusedScreen() {
    var monitor = Hyprland.focusedMonitor
    var name = monitor ? String(monitor.name || "") : ""
    if (name === "") return null
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++)
      if (String(screens[i].name) === name) return screens[i]
    return null
  }

  function show() {
    openedOn = focusedScreen()
    window.visible = true
    if (!interfacesLoaded && !ifaceProcess.running) ifaceProcess.running = true
    rangeField.forceActiveFocus()
  }
  function hide() { window.visible = false }
  function close() { hide() }

  // ---------------- palette ------------------------------------------------
  readonly property color foreground: Color.foreground
  readonly property color background: Qt.rgba(Color.popups.background.r, Color.popups.background.g, Color.popups.background.b, 1)
  readonly property color accent: Color.accent
  readonly property color urgent: Color.urgent
  readonly property color muted: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.55)
  readonly property color faint: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.32)
  readonly property color hairline: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.14)
  readonly property color ok: "#7fbf7f"
  readonly property color warn: "#d9a648"
  readonly property string fontFamily: Style.font.family

  readonly property string helperPath: String(Qt.resolvedUrl("bin/tekscan")).replace(/^file:\/\//, "")
  readonly property string termHelperPath: String(Qt.resolvedUrl("bin/tekscan-term")).replace(/^file:\/\//, "")
  readonly property string prefsPath: Quickshell.env("HOME") + "/.config/omarchy/tekscan.json"

  // ---------------- state --------------------------------------------------
  property var hosts: ({})            // ip -> host object, as the backend sent it
  property var favorites: []          // ips
  property string gateway: ""
  property string defaultRange: ""
  property bool interfacesLoaded: false
  property bool scanning: false
  property int progressDone: 0
  property int progressTotal: 0
  property int foundCount: 0
  property string status: "Enter a range and press Scan."
  property string selectedIp: ""
  property string sortKey: "ip"
  property bool sortAsc: true
  property string filterText: ""
  property bool favoritesOnly: false
  property string lastScanRange: ""
  property bool scanWhenReady: false

  // `hosts` is mutated in place as lines stream in, so nothing may bind to
  // its contents: these are assigned explicitly whenever it changes.
  property var selected: null
  readonly property int hostCount: foundCount
  onSelectedIpChanged: refreshSelected()
  function refreshSelected() { selected = (selectedIp !== "" && hosts[selectedIp]) ? hosts[selectedIp] : null }

  function isFavorite(ip) { return favorites.indexOf(ip) >= 0 }
  function toggleFavorite(ip) {
    if (!G.isIp(ip)) return
    var next = favorites.slice()
    var i = next.indexOf(ip)
    if (i >= 0) next.splice(i, 1); else next.push(ip)
    favorites = next
    savePrefs()
    scheduleRebuild()
  }

  // ---------------- prefs (favourites + last range) ------------------------
  FileView {
    id: prefsFile
    path: root.prefsPath
    printErrors: false
    onLoaded: {
      try {
        var p = JSON.parse(text())
        if (Array.isArray(p.favorites)) root.favorites = p.favorites.filter(G.isIp)
        if (typeof p.range === "string" && p.range !== "" && rangeField.text === "") rangeField.text = p.range
      } catch (e) { /* a broken prefs file is the same as none */ }
    }
  }
  function savePrefs() {
    prefsFile.setText(JSON.stringify({ favorites: favorites, range: rangeField.text }, null, 2) + "\n")
  }

  // ---------------- interfaces ---------------------------------------------
  Process {
    id: ifaceProcess
    command: ["python3", root.helperPath, "interfaces"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var info = JSON.parse(String(text))
          root.gateway = info.gateway || ""
          root.defaultRange = info.default || ""
          root.interfacesLoaded = true
          if (rangeField.text === "") rangeField.text = root.defaultRange
          if (root.scanWhenReady) root.startScan()
        } catch (e) {
          root.status = "Could not read the local interfaces."
        }
      }
    }
  }

  // ---------------- scanning -----------------------------------------------
  function startScan() {
    if (scanning) return
    var range = rangeField.text.trim()
    if (range === "") range = defaultRange
    if (range === "") {
      // Asked to scan before the interfaces were read: do it once they are.
      if (!interfacesLoaded) { scanWhenReady = true; if (!ifaceProcess.running) ifaceProcess.running = true; return }
      status = "No range to scan."
      return
    }
    scanWhenReady = false
    hosts = {}
    selectedIp = ""
    selected = null
    progressDone = 0
    progressTotal = 0
    foundCount = 0
    lastScanRange = range
    status = "Scanning " + range + "…"
    savePrefs()
    scanProcess.command = ["python3", helperPath, "scan", range]
    scanning = true
    scanProcess.running = true
    rebuild()
  }

  function stopScan() {
    if (!scanning) return
    scanProcess.running = false
    scanning = false
    status = "Stopped — " + foundCount + " hosts found in " + lastScanRange + "."
  }

  function handleLine(line) {
    var msg
    try { msg = JSON.parse(line) } catch (e) { return }
    if (!msg || typeof msg !== "object") return
    switch (msg.type) {
    case "start":
      progressTotal = msg.total || 0
      break
    case "host":
    case "update":
      if (!G.isIp(msg.ip)) return
      var next = hosts
      next[msg.ip] = msg
      hosts = next
      foundCount = Object.keys(hosts).length
      scheduleRebuild()
      break
    case "progress":
      progressDone = msg.done || 0
      progressTotal = msg.total || progressTotal
      status = "Scanning " + lastScanRange + " — " + progressDone + " / " + progressTotal + ", " + foundCount + " found"
      break
    case "done":
      status = foundCount + " hosts found in " + lastScanRange + " (" + (msg.seconds || 0) + " s)"
      progressDone = progressTotal
      break
    case "error":
      status = String(msg.message || "Scan failed.")
      break
    }
  }

  Process {
    id: scanProcess
    stdout: SplitParser { splitMarker: "\n"; onRead: function(line) { root.handleLine(line) } }
    stderr: SplitParser {
      splitMarker: "\n"
      onRead: function(line) { if (String(line).trim() !== "") console.log("tekscan: " + line) }
    }
    onExited: function(code, exitStatus) {
      var wasScanning = root.scanning
      root.scanning = false
      if (wasScanning && code !== 0 && root.status.indexOf("Scanning") === 0)
        root.status = "Scan ended unexpectedly (exit " + code + ")."
      root.rebuild()
    }
  }

  // ---------------- table model --------------------------------------------
  ListModel { id: rows }

  Timer { id: rebuildTimer; interval: 90; onTriggered: root.rebuild() }
  function scheduleRebuild() { rebuildTimer.restart() }

  function rowFor(h) {
    return {
      ip: h.ip,
      name: h.name || "",
      dns: h.dns || "", netbios: h.netbios || "", workgroup: h.workgroup || "", mdns: h.mdns || "",
      mac: h.mac || "",
      vendor: h.vendor || "",
      services: (h.services || []).join("  "),
      ports: (h.ports || []).join(" "),
      rtt: (h.rtt === null || h.rtt === undefined) ? "" : (Number(h.rtt).toFixed(1) + " ms"),
      rttNum: (h.rtt === null || h.rtt === undefined) ? 1e9 : Number(h.rtt),
      ping: !!h.ping,
      kind: h.kind || "unknown",
      fav: isFavorite(h.ip)
    }
  }

  function matchesFilter(r, q) {
    if (q === "") return true
    var hay = (r.ip + " " + r.name + " " + r.dns + " " + r.netbios + " " + r.mdns + " " + r.mac + " " + r.vendor + " " + r.services + " " + r.ports + " " + G.kindLabel(r.kind)).toLowerCase()
    var terms = q.toLowerCase().split(/\s+/)
    for (var i = 0; i < terms.length; i++) if (terms[i] !== "" && hay.indexOf(terms[i]) < 0) return false
    return true
  }

  function rebuild() {
    var q = filterText.trim()
    var list = []
    for (var ip in hosts) {
      var r = rowFor(hosts[ip])
      if (favoritesOnly && !r.fav) continue
      if (!matchesFilter(r, q)) continue
      list.push(r)
    }
    var key = sortKey
    var dir = sortAsc ? 1 : -1
    list.sort(function(a, b) {
      var x, y
      if (key === "ip") { x = G.ipKey(a.ip); y = G.ipKey(b.ip) }
      else if (key === "rtt") { x = a.rttNum; y = b.rttNum }
      else { x = String(a[key] || "").toLowerCase(); y = String(b[key] || "").toLowerCase()
             if (x === "" && y !== "") return 1; if (y === "" && x !== "") return -1 }
      if (x < y) return -dir
      if (x > y) return dir
      return G.ipKey(a.ip) - G.ipKey(b.ip)
    })
    // Patch in place where possible so the ListView does not flicker on
    // every streamed update.
    var i
    for (i = 0; i < list.length; i++) {
      if (i < rows.count) rows.set(i, list[i]); else rows.append(list[i])
    }
    while (rows.count > list.length) rows.remove(rows.count - 1)
    if (selectedIp !== "" && !hosts[selectedIp]) selectedIp = ""
    refreshSelected()
  }

  function setSort(key) {
    if (sortKey === key) sortAsc = !sortAsc
    else { sortKey = key; sortAsc = true }
    rebuild()
  }

  function selectIp(ip) {
    ip = String(ip || "").trim()
    if (!G.isIp(ip) || !hosts[ip]) return
    selectedIp = ip
    var i = selectedIndex()
    if (i >= 0) table.positionViewAtIndex(i, ListView.Contain)
  }

  function selectedIndex() {
    for (var i = 0; i < rows.count; i++) if (rows.get(i).ip === selectedIp) return i
    return -1
  }
  function moveSelection(delta) {
    if (rows.count === 0) return
    var i = selectedIndex()
    i = i < 0 ? (delta > 0 ? 0 : rows.count - 1) : Math.max(0, Math.min(rows.count - 1, i + delta))
    selectedIp = rows.get(i).ip
    table.positionViewAtIndex(i, ListView.Contain)
  }

  // ---------------- actions ------------------------------------------------
  // Every argv below is an array handed to execDetached — no shell in the
  // path. The one exception is the floating terminal launcher, which joins
  // its arguments with "$*"; that is why the helper path is quoted and the
  // only variable that reaches it is an IP that passed G.isIp.
  function openUrl(ip, port) {
    var url = G.webUrl(ip, port)
    if (url === "") return
    Quickshell.execDetached(["xdg-open", url])
    status = "Opened " + url
  }
  function inTerminal(action, ip, port) {
    if (!G.isIp(ip)) return
    var argv = ["omarchy-launch-floating-terminal-with-presentation", Util.shellQuote(termHelperPath), action, ip]
    if (port !== undefined && G.isPort(port)) argv.push(String(port))
    Quickshell.execDetached(argv)
    status = action + " " + ip + " — opened in a terminal"
  }
  function copyText(what, value) {
    if (value === undefined || value === null || String(value) === "") return
    Quickshell.execDetached(["wl-copy", "--", String(value)])
    status = "Copied " + what + ": " + value
  }
  function wake(mac) {
    if (!G.isMac(mac)) return
    Quickshell.execDetached(["python3", helperPath, "wol", mac.toLowerCase()])
    status = "Wake-on-LAN sent to " + mac
  }

  Process {
    id: exportProcess
    command: ["python3", root.helperPath, "export-csv"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var lines = String(text).trim().split("\n")
          var msg = JSON.parse(lines[lines.length - 1])
          if (msg.type === "exported") {
            root.status = "Exported " + msg.count + " hosts to " + msg.path
            Quickshell.execDetached(["notify-send", "-a", "TekScan", "Scan exported", msg.path])
          } else root.status = String(msg.message || "Export failed.")
        } catch (e) { root.status = "Export failed." }
      }
    }
  }
  function exportCsv() {
    if (hostCount === 0) { status = "Nothing to export yet."; return }
    if (scanning) { status = "Wait for the scan to finish before exporting."; return }
    exportProcess.running = true
  }

  // ---------------- table header cell --------------------------------------
  component HeaderCell: Item {
    property string label: ""
    property string key: ""
    property int cellWidth: 100
    width: cellWidth
    height: Style.space(26)
    readonly property bool sorted: key !== "" && root.sortKey === key
    MouseArea {
      anchors.fill: parent
      enabled: parent.key !== ""
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: root.setSort(parent.key)
    }
    Row {
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        text: parent.parent.label
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        font.capitalization: Font.AllUppercase
        color: parent.parent.sorted ? root.accent : root.muted
      }
      Text {
        textFormat: Text.PlainText
        visible: parent.parent.sorted
        text: root.sortAsc ? "" : ""
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        color: root.accent
      }
    }
  }

  // ---------------- window -------------------------------------------------
  PanelWindow {
    id: window
    visible: false
    screen: root.openedOn !== null ? root.openedOn : null
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "tekscan"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.45) }
    MouseArea { anchors.fill: parent; onClicked: root.hide() }

    FocusScope {
      id: focusScope
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.hide()
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Down) { root.moveSelection(1); event.accepted = true }
        else if (event.key === Qt.Key_Up) { root.moveSelection(-1); event.accepted = true }
        else if (event.key === Qt.Key_F5) { root.startScan(); event.accepted = true }
        else if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) { filterField.forceActiveFocus(); filterField.selectAll(); event.accepted = true }
        else if (event.key === Qt.Key_E && (event.modifiers & Qt.ControlModifier)) { root.exportCsv(); event.accepted = true }
      }

      Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.round(Math.min(window.width * 0.9, 2400))
        height: Math.round(window.height * 0.86)
        color: root.background
        radius: Style.cornerRadius
        border.width: 1
        border.color: root.hairline

        MouseArea { anchors.fill: parent; onClicked: focusScope.forceActiveFocus() }

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: Style.space(16)
          spacing: Style.space(10)

          // ---- toolbar ----
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(10)

            Text {
              textFormat: Text.PlainText
              text: ""
              font.family: root.fontFamily
              font.pixelSize: Style.font.iconLarge
              color: root.accent
            }
            Text {
              textFormat: Text.PlainText
              text: "TekScan"
              font.family: root.fontFamily
              font.pixelSize: Style.font.heading
              font.bold: true
              color: root.foreground
            }

            TextField {
              id: rangeField
              Layout.preferredWidth: Style.space(300)
              placeholderText: root.defaultRange !== "" ? root.defaultRange : "192.168.1.0/24"
              onAccepted: root.startScan()
              Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) { focusScope.forceActiveFocus(); event.accepted = false }
              }
            }

            Button {
              text: root.scanning ? "Stop" : "Scan"
              iconText: root.scanning ? "" : ""
              iconSpinning: false
              bordered: true
              selected: root.scanning
              onClicked: root.scanning ? root.stopScan() : root.startScan()
            }

            TextField {
              id: filterField
              Layout.preferredWidth: Style.space(240)
              placeholderText: "Filter  (Ctrl+F)"
              onTextChanged: { root.filterText = text; root.scheduleRebuild() }
              Keys.onEscapePressed: { text = ""; focusScope.forceActiveFocus() }
            }

            Button {
              text: "Favourites"
              iconText: ""
              bordered: true
              selected: root.favoritesOnly
              tooltipText: "Show only starred hosts"
              onClicked: { root.favoritesOnly = !root.favoritesOnly; root.rebuild() }
            }

            Item { Layout.fillWidth: true }

            Text {
              textFormat: Text.PlainText
              text: rows.count === root.hostCount ? (root.hostCount + " hosts") : (rows.count + " of " + root.hostCount + " hosts")
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              color: root.muted
            }

            Button {
              text: "Export CSV"
              iconText: ""
              bordered: true
              tooltipText: "Write the last scan to ~/Downloads  (Ctrl+E)"
              onClicked: root.exportCsv()
            }

            Button {
              iconText: ""
              tooltipText: "Close  (Esc)"
              onClicked: root.hide()
            }
          }

          // ---- progress ----
          Rectangle {
            Layout.fillWidth: true
            height: 3
            radius: 1.5
            color: root.hairline
            Rectangle {
              height: parent.height
              radius: parent.radius
              color: root.accent
              width: root.progressTotal > 0 ? parent.width * Math.min(1, root.progressDone / root.progressTotal) : 0
              visible: root.scanning || root.progressDone > 0
              Behavior on width { NumberAnimation { duration: 120 } }
            }
          }

          // ---- table ----
          // Column widths: fixed ones first, the rest shared by Name and Services.
          id: layout
          readonly property int wStar: Style.space(26)
          readonly property int wIcon: Style.space(30)
          readonly property int wIp: Style.space(128)
          readonly property int wMac: Style.space(150)
          readonly property int wRtt: Style.space(72)
          readonly property int wVendor: Math.max(Style.space(140), Math.round(card.width * 0.15))
          readonly property int wFlexible: card.width - Style.space(32) - wStar - wIcon - wIp - wMac - wRtt - wVendor - Style.space(8) * 7
          readonly property int wName: Math.round(wFlexible * 0.42)
          readonly property int wServices: wFlexible - wName

          Row {
            spacing: Style.space(8)
            Layout.fillWidth: true
            HeaderCell { cellWidth: layout.wStar }
            HeaderCell { cellWidth: layout.wIcon }
            HeaderCell { label: "Address"; key: "ip"; cellWidth: layout.wIp }
            HeaderCell { label: "Name"; key: "name"; cellWidth: layout.wName }
            HeaderCell { label: "MAC"; key: "mac"; cellWidth: layout.wMac }
            HeaderCell { label: "Vendor"; key: "vendor"; cellWidth: layout.wVendor }
            HeaderCell { label: "Services"; key: "services"; cellWidth: layout.wServices }
            HeaderCell { label: "Ping"; key: "rtt"; cellWidth: layout.wRtt }
          }

          Rectangle { Layout.fillWidth: true; height: 1; color: root.hairline }

          ListView {
            id: table
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: rows
            spacing: 0
            boundsBehavior: Flickable.StopAtBounds

            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              visible: rows.count === 0
              text: root.scanning ? "Scanning…"
                  : root.hostCount > 0 ? "No hosts match the filter."
                  : "Scan " + (root.defaultRange || "your network") + " to see who is on it.\n\nEnter · scan     F5 · rescan     Ctrl+F · filter     Esc · close"
              horizontalAlignment: Text.AlignHCenter
              font.family: root.fontFamily
              font.pixelSize: Style.font.subtitle
              color: root.faint
            }

            delegate: Rectangle {
              id: row
              required property int index
              required property string ip
              required property string name
              required property string dns
              required property string netbios
              required property string workgroup
              required property string mdns
              required property string mac
              required property string vendor
              required property string services
              required property string ports
              required property string rtt
              required property bool ping
              required property string kind
              required property bool fav

              width: table.width
              height: Style.space(30)
              readonly property bool current: root.selectedIp === ip
              color: current ? Style.selectedFill : (rowMouse.containsMouse ? Style.hoverFill : (index % 2 === 1 ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.025) : "transparent"))

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: function(mouse) {
                  root.selectedIp = row.ip
                  focusScope.forceActiveFocus()
                  if (mouse.button === Qt.MiddleButton) root.copyText("address", row.ip)
                }
                onDoubleClicked: {
                  // The most useful thing for the kind of box it is.
                  var h = root.hosts[row.ip]
                  if (!h) return
                  var p = h.ports || []
                  var web = [443, 8006, 11443, 5001, 5000, 80, 8443, 8080, 9443, 9000, 8123, 32400]
                  for (var i = 0; i < web.length; i++) if (p.indexOf(web[i]) >= 0) { root.openUrl(row.ip, web[i]); return }
                  if (p.indexOf(22) >= 0) { root.inTerminal("ssh", row.ip); return }
                  root.inTerminal("ping", row.ip)
                }
              }

              Row {
                anchors.fill: parent
                spacing: Style.space(8)

                Item {
                  width: layout.wStar; height: parent.height
                  Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: row.fav ? "" : ""
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    color: row.fav ? root.warn : (starMouse.containsMouse ? root.muted : root.faint)
                    opacity: row.fav || starMouse.containsMouse || row.current ? 1 : 0.5
                  }
                  MouseArea { id: starMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.toggleFavorite(row.ip) }
                }

                Item {
                  width: layout.wIcon; height: parent.height
                  Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: G.icon(row.kind)
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.icon
                    color: row.kind === "self" || row.kind === "gateway" ? root.accent : root.muted
                  }
                }

                Item {
                  width: layout.wIp; height: parent.height
                  Rectangle {
                    id: dot
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7; height: 7; radius: 3.5
                    color: row.ping ? root.ok : root.warn
                  }
                  Text {
                    textFormat: Text.PlainText
                    anchors.left: dot.right; anchors.leftMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.ip
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    color: root.foreground
                  }
                }

                Text {
                  // Every Text here is PlainText: names come off the network, and
                  // AutoText would render a device called "<img src=…>" as HTML.
                  textFormat: Text.PlainText
                  width: layout.wName; height: parent.height
                  verticalAlignment: Text.AlignVCenter
                  text: row.name !== "" ? row.name : "—"
                  elide: Text.ElideRight
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  color: row.name !== "" ? root.foreground : root.faint
                }

                Text {
                  textFormat: Text.PlainText
                  width: layout.wMac; height: parent.height
                  verticalAlignment: Text.AlignVCenter
                  text: row.mac !== "" ? row.mac : "—"
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  color: row.mac !== "" ? root.muted : root.faint
                }

                Text {
                  textFormat: Text.PlainText
                  width: layout.wVendor; height: parent.height
                  verticalAlignment: Text.AlignVCenter
                  text: row.vendor !== "" ? row.vendor : "—"
                  elide: Text.ElideRight
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  color: row.vendor !== "" ? root.muted : root.faint
                }

                Text {
                  textFormat: Text.PlainText
                  width: layout.wServices; height: parent.height
                  verticalAlignment: Text.AlignVCenter
                  text: row.services
                  elide: Text.ElideRight
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  color: root.muted
                }

                Text {
                  textFormat: Text.PlainText
                  width: layout.wRtt; height: parent.height
                  verticalAlignment: Text.AlignVCenter
                  horizontalAlignment: Text.AlignRight
                  text: row.rtt !== "" ? row.rtt : (row.ping ? "" : "no ICMP")
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  color: row.ping ? root.muted : root.warn
                }
              }
            }
          }

          Rectangle { Layout.fillWidth: true; height: 1; color: root.hairline }

          // ---- selected host: details + actions ----
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(8)
            visible: true

            ColumnLayout {
              spacing: 2
              Layout.fillWidth: true
              Layout.minimumWidth: Style.space(300)
              Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.selected
                  ? (G.icon(root.selected.kind) + "  " + root.selected.ip + (root.selected.name ? "  ·  " + root.selected.name : ""))
                  : root.status
                font.family: root.fontFamily
                font.pixelSize: Style.font.subtitle
                color: root.selected ? root.foreground : root.muted
              }
              Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                elide: Text.ElideRight
                visible: root.selected !== null
                text: root.selected ? [
                    G.kindLabel(root.selected.kind),
                    root.selected.mac ? root.selected.mac + (root.selected.vendor ? " (" + root.selected.vendor + ")" : "") : "no MAC (off-subnet)",
                    root.selected.netbios ? "NetBIOS " + root.selected.netbios + (root.selected.workgroup ? " / " + root.selected.workgroup : "") : "",
                    root.selected.mdns ? "mDNS " + root.selected.mdns : "",
                    root.selected.ports && root.selected.ports.length ? "ports " + root.selected.ports.join(", ") : "no open ports probed"
                  ].filter(function(s) { return s !== "" }).join("   ·   ") : ""
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                color: root.muted
              }
            }

            Flow {
              Layout.preferredWidth: Math.round(card.width * 0.72)
              Layout.alignment: Qt.AlignRight
              layoutDirection: Qt.RightToLeft
              spacing: Style.space(6)
              visible: root.selected !== null

              readonly property var ports: root.selected ? (root.selected.ports || []) : []
              readonly property var webPorts: ports.filter(function(p) { return G.webLabel(p) !== "" })

              Button { iconText: ""; text: root.selected && root.isFavorite(root.selected.ip) ? "Starred" : "Star"; bordered: true
                       selected: root.selected && root.isFavorite(root.selected.ip); onClicked: root.toggleFavorite(root.selectedIp) }
              Button { iconText: ""; text: "Copy MAC"; bordered: true; visible: root.selected && root.selected.mac !== ""; onClicked: root.copyText("MAC", root.selected.mac) }
              Button { iconText: ""; text: "Copy IP"; bordered: true; onClicked: root.copyText("address", root.selectedIp) }
              Button { iconText: ""; text: "Wake"; bordered: true; tooltipText: "Send a Wake-on-LAN magic packet"; visible: root.selected && G.isMac(root.selected.mac); onClicked: root.wake(root.selected.mac) }
              Button { iconText: ""; text: "Trace"; bordered: true; onClicked: root.inTerminal("traceroute", root.selectedIp) }
              Button { iconText: ""; text: "Ping"; bordered: true; onClicked: root.inTerminal("ping", root.selectedIp) }
              Button { iconText: ""; text: "Shares"; bordered: true; visible: parent.ports.indexOf(445) >= 0 || parent.ports.indexOf(139) >= 0; onClicked: root.inTerminal("shares", root.selectedIp) }
              Button { iconText: ""; text: "RDP"; bordered: true; visible: parent.ports.indexOf(3389) >= 0; onClicked: root.inTerminal("rdp", root.selectedIp) }
              Button { iconText: ""; text: "SSH"; bordered: true; visible: parent.ports.indexOf(22) >= 0; onClicked: root.inTerminal("ssh", root.selectedIp) }
              Repeater {
                model: parent.webPorts
                Button {
                  required property var modelData
                  iconText: ""
                  text: G.webLabel(modelData)
                  bordered: true
                  accent: root.accent
                  onClicked: root.openUrl(root.selectedIp, modelData)
                }
              }
            }
          }
        }
      }
    }
  }
}
