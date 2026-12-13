import QtQuick
import Quickshell
import Quickshell.Io

// The always-on half: owns the scanner window (loaded on first use), the
// `tekscan` IPC target, and the launcher entry.
//
//   omarchy-shell tekscan toggle | show | hide | scan | select <ip>
//
// The window lives here rather than in the bar widget so that the launcher
// entry and IPC keep working with no bar button at all.
Scope {
  id: root

  property string omarchyPath: ""
  property var shell: null

  readonly property bool opened: windowLoader.item ? windowLoader.item.shown : false
  readonly property bool scanning: windowLoader.item ? windowLoader.item.scanning : false

  function show() { windowLoader.active = true; if (windowLoader.item) windowLoader.item.show() }
  function hide() { if (windowLoader.item) windowLoader.item.hide() }
  function open() { show() }
  function close() { hide() }
  function toggle() { if (opened) hide(); else show() }

  // Open and start a scan of the default range in one go — the bar button's
  // right-click, and `omarchy-shell tekscan scan`.
  property bool pendingScan: false
  function showAndScan() {
    pendingScan = true
    show()
    applyPendingScan()
  }
  function applyPendingScan() {
    if (!pendingScan || !windowLoader.item) return
    pendingScan = false
    windowLoader.item.startScan()
  }

  IpcHandler {
    target: "tekscan"
    function show(): void { root.show() }
    function hide(): void { root.hide() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.toggle() }
    function scan(): void { root.showAndScan() }
    function select(ip: string): void { root.show(); if (windowLoader.item) windowLoader.item.selectIp(ip) }
  }

  Loader {
    id: windowLoader
    active: false
    asynchronous: true
    source: Qt.resolvedUrl("ScannerWindow.qml")
    onLoaded: {
      if (item) item.show()
      root.applyPendingScan()
    }
  }

  // ---------------- launcher entry -----------------------------------------
  // Same approach as OmaSettings: Omarchy has no manifest field for a
  // launcher entry, so the service writes one on enable and removes it on
  // disable. Only a file carrying the X-TekScan-Managed marker is ever
  // written or deleted; symlinks at either path are left alone.

  readonly property string dest: Quickshell.env("HOME") + "/.local/share/applications/tekscan.desktop"
  readonly property string marker: "^X-TekScan-Managed=true$"

  readonly property string installScript:
      '[ -f "$1" ] || exit 0\n'
    + '[ -L "$2" ] && exit 0\n'
    + 'if [ -e "$2" ] && ! grep -q "$3" "$2"; then exit 0; fi\n'
    + 'mkdir -p "${2%/*}" || exit 0\n'
    + 'tmp=$(mktemp "$2.tekscan.XXXXXX") || exit 0\n'
    + 'sed "s|@ICON@|$4|" "$1" >"$tmp" || { rm -f "$tmp"; exit 0; }\n'
    + 'chmod 644 "$tmp"\n'
    + 'if cmp -s "$tmp" "$2"; then rm -f "$tmp"; else mv -f "$tmp" "$2"; fi\n'

  readonly property string removeScript:
      '[ -L "$1" ] && exit 0\n'
    + 'grep -q "$2" "$1" 2>/dev/null && rm -f "$1"\n'

  property bool installed: false
  readonly property string sourceDir: String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "").replace(/\/$/, "")

  // The shell strips __sourceDir from third-party manifests, so the plugin
  // locates its own files by where this QML was loaded from.
  Component.onCompleted: {
    if (installed || sourceDir === "") return
    installed = true
    Quickshell.execDetached(["sh", "-c", installScript, "sh",
                             sourceDir + "/tekscan.desktop", dest, marker, sourceDir + "/icon.png"])
  }

  Component.onDestruction: {
    if (installed) Quickshell.execDetached(["sh", "-c", removeScript, "sh", dest, marker])
  }
}
