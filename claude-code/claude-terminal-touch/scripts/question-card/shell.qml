// claude-terminal-touch: Claude's question and its answers in one window.
//
// One window, drawn like the Omarchy menu (its sizes, colors and font come from
// Omarchy's own Commons, linked here as `Commons`, which read the theme and
// ~/.config/omarchy/shell.toml), so the question and the answers open, look and
// close as one card.
//
// CT_MODE=select  The question (CT_TEXT) above a light grey line, then the rows
//                 (CT_ROWS: JSON [{icon, label, detail}]). Tap a row, or use
//                 Up/Down + Enter, or 1-9. CT_MULTI=1: rows toggle, then Apply.
//                 Writes the picked index (or a JSON array of them) to CT_OUT.
//                 CT_CONTEXT (and CT_CONTEXT_FULL) above the question: see `replyText`.
// CT_MODE=input   The question, the line, and a text box with a visible cursor,
//                 filled with CT_INITIAL (an earlier answer to edit) if set.
//                 Enter or Send writes the text to CT_OUT; Back writes nothing
//                 (the question comes up again).
// Esc is the same as "Answer in the terminal" (2026-12-10, requested by kingof9x):
// it writes TERMINAL_MARK from touch.py, and the question goes to the terminal.
// The card also closes by itself if its hook run (CT_RUN) is gone, for example
// after Esc in the terminal.
// A tap outside the card doesn't close it: it hides, and waits in Clawd's
// line on the bar (claude-critter: omarchy-shell claude-waiting wait <CT_CARD>
// <pid>). Tapping Clawd calls `restore` here over qs ipc --pid. If Clawd isn't on
// the bar, a small "Claude is waiting" bar at the top stands in for it.
// To leave, pick "Answer in the terminal".
// CT_FX_ARGS (on mains power): a ttfx effect draws the card's text in place (below).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons

ShellRoot {
  id: shell
  readonly property var st: Commons.Style
  readonly property bool inputMode: Quickshell.env("CT_MODE") === "input"
  readonly property bool multi: Quickshell.env("CT_MULTI") === "1"
  readonly property string question: Quickshell.env("CT_TEXT") || ""
  // Claude's reply above the question (2026-12-11, asked by kingof9x: to see why
  // Claude asks). CT_CONTEXT is the reply, or a short summary of a long reply;
  // CT_CONTEXT_FULL (if set) is the full reply, shown with "Show the full reply".
  readonly property string replyText: Quickshell.env("CT_CONTEXT") || ""
  readonly property string replyFull: Quickshell.env("CT_CONTEXT_FULL") || ""
  property bool showFull: false

  // ---- The effect that draws the card (CT_FX_ARGS from scripts/fx.py, mains power only).
  // The card opens with its frame, rows and buttons, but its text hidden. Once laid
  // out, every visible text line (Text items marked fxPart) is measured and put on a
  // grid in the same order and place; ttfx runs over that grid, and its frames are
  // drawn character by character in each line's own font, so the effect builds this
  // window's real text. Then the real text fades in underneath. A tap or key skips.
  readonly property var fxArgs: { try { return JSON.parse(Quickshell.env("CT_FX_ARGS") || "null") } catch (e) { return null } }
  property bool intro: !!fxArgs && !st.reduceMotion   // text hidden while true
  property var fxLines: []     // grid rows: [{y, segs: [{col, xs, x, font, color, n}]}]
  property var fxFrames: []    // frames: rows of [col, char, color]
  property int fxFrame: 0
  property real textOpacity: intro ? 0 : 1
  // After the effect: its last frame stays on screen, in the colours it drew, over each
  // text it drew (that text stays hidden) until the text changes or the card scrolls.
  property bool fxKeep: false
  Behavior on textOpacity { NumberAnimation { duration: shell.st.duration(200); easing.type: Easing.OutCubic } }
  function endIntro() {   // also a skip: jump to the last frame and keep it
    fxTimer.stop(); fxHold.stop(); fxGiveUp.stop(); fxProc.running = false
    if (fxFrames.length > 0) { fxFrame = fxFrames.length - 1; fxKeep = true }
    intro = false
  }

  TextMetrics { id: tm }
  function advance(font, str) { tm.font = font; tm.text = str; return tm.advanceWidth }
  // Greedy word wrap, as Text.Wrap does it.
  function wrapLines(font, text, width) {
    const out = []
    for (const para of String(text).split("\n")) {
      let line = ""
      for (const word of para.split(/ +/)) {
        const tryLine = line ? line + " " + word : word
        if (line && advance(font, tryLine) > width) { out.push(line); line = word } else line = tryLine
      }
      out.push(line)
    }
    return out
  }
  // A string's characters (an icon past U+FFFF is one, not two halves).
  function codePoints(str) {
    const out = []
    for (let i = 0; i < str.length; ) {
      const ch = String.fromCodePoint(str.codePointAt(i))
      out.push(ch)
      i += ch.length
    }
    return out
  }
  function collect(item, found) {
    if (!item || !item.visible) return
    if (item.fxPart && typeof item.text === "string" && item.text !== "") found.push(item)
    const kids = item.children || []
    for (let i = 0; i < kids.length; i++) collect(kids[i], found)
  }
  function prepareFx() {
    if (!intro || fxProc.running || fxFrames.length > 0) return
    const items = []
    collect(card, items)
    const cwBase = advance(Qt.font({ family: shell.font, pixelSize: st.font.heading }), "M") || 10
    const lines = []   // {y, h, x, text, font, color}
    for (const t of items) {
      const p = t.mapToItem(card, 0, 0)
      const wrapped = t.wrapMode !== undefined && t.wrapMode !== Text.NoWrap && t.width > 0
      let texts = wrapped ? wrapLines(t.font, t.text, t.width) : [t.text]
      if (!wrapped && t.width > 0 && t.elide !== undefined && t.elide !== Text.ElideNone) {
        let s = texts[0]   // elided: keep what fits
        while (s.length > 1 && advance(t.font, s) > t.width) s = s.slice(0, -1)
        texts = [s]
      }
      const lh = texts.length > 1 ? t.contentHeight / texts.length : t.contentHeight
      let y0 = p.y
      if (t.verticalAlignment === Text.AlignVCenter) y0 += (t.height - t.contentHeight) / 2
      for (let i = 0; i < texts.length; i++) {
        const w = advance(t.font, texts[i])
        let x = p.x
        if (t.horizontalAlignment === Text.AlignHCenter) x += (t.width - w) / 2
        else if (t.horizontalAlignment === Text.AlignRight) x += t.width - w
        // Where the line sits inside its item, so a kept frame follows the item when it moves.
        lines.push({ y: y0 + i * lh, h: lh, x: x, text: texts[i], font: t.font, color: t.color, op: t.fxOpacity || 1,
                     item: t, dx: x - p.x, dy: y0 + i * lh - p.y })
      }
    }
    lines.sort((a, b) => a.y - b.y || a.x - b.x)
    // Lines level with each other (an icon and its label) share a grid row.
    const rows = []
    for (const l of lines) {
      const r = rows.length ? rows[rows.length - 1] : null
      if (r && Math.abs((l.y + l.h / 2) - (r.y + r.h / 2)) < Math.min(l.h, r.h) / 2) r.segs.push(l)
      else rows.push({ y: l.y, h: l.h, segs: [l] })
    }
    let cols = 0
    const text = []
    for (const r of rows) {
      r.segs.sort((a, b) => a.x - b.x)
      let line = "", lineCols = 0, end = 0
      for (const sg of r.segs) {
        const chars = shell.codePoints(sg.text)   // characters, as ttfx counts columns
        sg.col = Math.max(end, Math.round(sg.x / cwBase))
        sg.n = chars.length
        sg.xs = []
        for (let k = 0; k <= sg.n; k++) sg.xs.push(advance(sg.font, chars.slice(0, k).join("")))
        line += " ".repeat(sg.col - lineCols) + sg.text
        lineCols = sg.col + sg.n
        end = lineCols + 1
      }
      cols = Math.max(cols, lineCols)
      text.push(line)
    }
    if (!rows.length) { endIntro(); return }
    for (const t of items) t.fxDrawn = t.text
    fxLines = rows
    const a = fxArgs
    fxProc.environment = { CT_FX_TEXT: text.join("\n") }
    fxProc.command = ["sh", "-c", 'printf %s "$CT_FX_TEXT" | ttfx "$@" | head -c 25165824', "sh"]
      .concat(a.pre || [], ["--canvas-width", String(cols + 2), "--canvas-height", String(rows.length),
              "--ignore-terminal-dimensions", "--frame-rate", "0", a.effect], a.post || [])
    fxProc.running = true
    fxGiveUp.start()
  }
  // The nearest theme colour (CT_FX_ARGS.theme) to an RGB colour, weighted for the eye.
  property var snapCache: ({})
  function snap(r, g, b) {
    const key = r + "," + g + "," + b
    if (snapCache[key] !== undefined) return snapCache[key]
    const list = (fxArgs && fxArgs.theme) || []
    let best = "", bestD = 1e12
    for (const h of list) {
      const hr = parseInt(h.slice(0, 2), 16), hg = parseInt(h.slice(2, 4), 16), hb = parseInt(h.slice(4, 6), 16)
      const rm = (r + hr) / 2, dr = r - hr, dg = g - hg, db = b - hb
      const d = (2 + rm / 256) * dr * dr + 4 * dg * dg + (2 + (255 - rm) / 256) * db * db
      if (d < bestD) { bestD = d; best = "#" + h }
    }
    if (!best) best = "#" + [r, g, b].map(v => ("0" + Math.max(0, Math.min(255, v)).toString(16)).slice(-2)).join("")
    snapCache[key] = best
    return best
  }
  function parseFrames(out) {
    let chunks = out.split(/\x1b7\x1b\[\d+A/).slice(1)
    if (chunks.length < 2) return []
    const keep = 96
    if (chunks.length > keep) {
      const step = (chunks.length - 1) / (keep - 1), sel = []
      for (let i = 0; i < keep; i++) sel.push(chunks[Math.round(i * step)])
      chunks = sel
    }
    const frames = []
    for (let c of chunks) {
      c = c.replace(/\x1b8/g, "")
      if (c.charAt(0) === "\n") c = c.slice(1)
      const rows = c.split("\n").slice(0, fxLines.length).map(function(line) {
        const cells = []
        let col = 0, color = "", i = 0
        while (i < line.length) {
          if (line.charCodeAt(i) === 27) {
            const m = /^\x1b\[([0-9;]*)m/.exec(line.slice(i, i + 24))
            if (m) {
              const p = m[1].split(";").map(Number)
              if (!m[1] || (p.length === 1 && p[0] === 0)) color = ""
              else if (p[0] === 38 && p[1] === 2) color = shell.snap(p[2], p[3], p[4])
              i += m[0].length
              continue
            }
            const o = /^\x1b(\[[0-9;?]*[A-Za-z]|[78])/.exec(line.slice(i, i + 16))
            i += o ? o[0].length : 1
            continue
          }
          const cp = line.codePointAt(i)
          const ch = String.fromCodePoint(cp)
          if (ch !== " ") cells.push([col, ch, color])
          col++
          i += ch.length
        }
        return cells
      })
      frames.push(rows)
    }
    return frames
  }
  Process {
    id: fxProc
    stdout: StdioCollector {
      onStreamFinished: {
        fxGiveUp.stop()
        if (!shell.intro) return
        const f = shell.parseFrames(text)
        if (f.length < 2) { shell.endIntro(); return }
        shell.fxFrames = f
        shell.fxFrame = 0
        fxTimer.start()
      }
    }
  }
  Timer { id: fxGiveUp; interval: 2500; onTriggered: shell.endIntro() }   // ttfx too slow: just show it
  Timer { id: fxLayout; interval: 60; onTriggered: shell.prepareFx() }      // after the first layout
  Timer {
    id: fxTimer
    interval: 16
    repeat: true
    onTriggered: {
      if (shell.fxFrame < shell.fxFrames.length - 1) shell.fxFrame++
      else { stop(); fxHold.start() }
    }
  }
  Timer { id: fxHold; interval: 120; onTriggered: shell.endIntro() }
  readonly property string prompt: Quickshell.env("CT_PROMPT") || ""
  readonly property var rows: { try { return JSON.parse(Quickshell.env("CT_ROWS") || "[]") } catch (e) { return [] } }

  // Colors and font, as the menu uses them.
  readonly property color bg: Commons.Color.menu.background
  readonly property color fg: Commons.Color.menu.text
  readonly property color edge: Commons.Color.menu.border
  readonly property color accent: Commons.Color.menu.selectedText
  readonly property color selectedBg: Commons.Color.menu.selectedBackground
  readonly property color dim: Qt.rgba(fg.r, fg.g, fg.b, 0.6)    // question: darker text
  readonly property color rule: Qt.rgba(fg.r, fg.g, fg.b, 0.32)  // divider: light grey
  readonly property string font: st.font.menuFamily

  // Sizes, as Menu.qml computes them.
  readonly property int menuWidth: Number(Quickshell.env("CT_MENU_WIDTH") || 900)
  readonly property int border: Math.max(1, st.space(2))
  readonly property int margin: st.spacing.panelPadding
  readonly property int headerHeight: Math.max(st.space(34), st.font.title + st.spacing.controlPaddingY * 2)
  readonly property int baseRow: Math.max(st.space(50), st.font.body + st.spacing.rowPaddingX * 2)
  readonly property int detailRow: Math.max(st.space(58), st.font.body + st.font.caption + st.spacing.rowPaddingX * 2)
  readonly property int rowSpacing: st.spacing.xs
  readonly property int gap: st.spacing.md

  // Hidden cards wait in Clawd's line on the bar (the claude-critter widget,
  // IPC target claude-waiting). CT_START=hidden: start there (a fullscreen app is
  // focused, the queue is on, or another card is open; touch.py decides).
  property bool minimized: Quickshell.env("CT_START") === "hidden"
  property bool usePill: false     // Clawd isn't on the bar: show our own pill
  property int myPid: 0            // this card's quickshell pid: Clawd reopens it by pid
  readonly property string cardPath: Quickshell.env("CT_CARD") || ""
  readonly property int run: Number(Quickshell.env("CT_RUN") || 0)   // the hook run: Clawd's line entry
  Process {
    running: true
    command: ["sh", "-c", "echo $PPID"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: { shell.myPid = Number(String(text).trim()) || 0; shell.tellBar() }
    }
  }
  function tellBar() {
    if (!cardPath || myPid <= 0 || run <= 0) { if (minimized) usePill = true; return }
    barCall.command = ["omarchy-shell", "claude-waiting", minimized ? "wait" : "opened", cardPath, String(run), String(myPid)]
    barCall.running = false
    barCall.running = true
  }
  function minimize() {
    minimized = true
    usePill = false
    tellBar()
  }
  function restore() {
    minimized = false
    tellBar()
  }
  // A card that started hidden opens by itself when you switch to the terminal
  // it came from (touch.py passes its window: CT_TERM_ADDR, and CT_TERM_TITLE when
  // that terminal holds other sessions too), unless another question is open.
  // Once shown, it doesn't: hiding it again (a tap outside) puts focus back on that terminal.
  readonly property string termAddr: Quickshell.env("CT_TERM_ADDR") || ""
  readonly property string termTitle: Quickshell.env("CT_TERM_TITLE") || ""
  property bool autoOpen: Quickshell.env("CT_START") === "hidden" && termAddr !== ""
  onMinimizedChanged: if (!minimized) autoOpen = false
  Timer {
    interval: 800
    repeat: true
    running: shell.autoOpen && shell.minimized && !focusCheck.running && !lineCheck.running
    onTriggered: focusCheck.running = true
  }
  Process {
    id: focusCheck
    command: ["hyprctl", "activewindow", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        let win = null
        try { win = JSON.parse(String(text)) } catch (e) { return }
        if (!win || win.address !== shell.termAddr) return
        if (shell.termTitle && String(win.title || "").indexOf(shell.termTitle) < 0) return
        lineCheck.running = true
      }
    }
  }
  Process {
    id: lineCheck
    command: ["omarchy-shell", "claude-waiting", "list"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        let line = []
        try { line = JSON.parse(String(text).trim() || "[]") } catch (e) { line = [] }
        if (!Array.isArray(line)) line = []
        if (line.some(e => e && e.open && e.run !== shell.run)) return
        if (shell.autoOpen && shell.minimized) shell.restore()
      }
    }
  }
  Process {
    id: barCall
    stdout: StdioCollector { id: barOut }
    onExited: function(code) { if (shell.minimized && (code !== 0 || barOut.text.trim() !== "ok")) shell.usePill = true }
  }
  IpcHandler {
    target: "claudeTouch"
    function restore(): void { shell.restore() }
  }
  property int cursor: 0
  property var picked: []      // multi: indexes of ticked rows
  readonly property int count: rows.length + (multi ? 1 : 0)  // + Apply

  function finish(value) {
    writer.command = ["sh", "-c", 'printf %s "$1" > "$2"', "sh", value, Quickshell.env("CT_OUT") || "/dev/null"]
    writer.running = true
  }
  function choose(i) {
    if (i < 0 || i >= count) return
    if (multi) {
      if (i === rows.length) { finish(JSON.stringify(picked)); return }  // Apply
      const p = picked.slice()
      const at = p.indexOf(i)
      if (at >= 0) p.splice(at, 1); else p.push(i)
      picked = p
      return
    }
    finish(String(i))
  }
  function send() {
    const text = field.text.trim()
    if (text) finish(text)
  }
  function back() { finish("") }  // empty answer: the question is asked again
  function toTerminal() { finish("@@terminal@@") }  // touch.py TERMINAL_MARK: answer in the terminal
  // Nobody waits for this card any more (the hook was stopped): close it.
  Timer {
    interval: 2000
    repeat: true
    running: shell.run > 0 && !runCheck.running
    onTriggered: runCheck.running = true
  }
  Process {
    id: runCheck
    command: ["sh", "-c", '[ -d "/proc/$1" ]', "sh", String(shell.run)]
    onExited: function(code) { if (code === 1) Qt.quit() }
  }
  Process { id: writer; onExited: Qt.quit() }

  PanelWindow {
    id: win
    visible: !shell.minimized
    onVisibleChanged: if (visible) {
      Qt.callLater(() => (shell.inputMode ? field : keys).forceActiveFocus())
      if (shell.intro && shell.fxFrames.length === 0 && !fxProc.running) fxLayout.start()   // started hidden
    }
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "claude-touch"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: Commons.Color.menu.scrim

    MouseArea { anchors.fill: parent; onClicked: shell.minimize() }  // tap outside: shrink to the bar

    Item {
      id: keys
      focus: !shell.inputMode
      Keys.onPressed: function(event) {
        if (shell.intro) {   // a real key press skips the effect, once it is playing
          const mod = [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R].indexOf(event.key) >= 0
          if (shell.fxFrames.length > 0 && !event.isAutoRepeat && !mod) shell.endIntro()
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Escape) { shell.toTerminal(); event.accepted = true }
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
          shell.cursor = (shell.cursor + 1) % shell.count; event.accepted = true
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
          shell.cursor = (shell.cursor + shell.count - 1) % shell.count; event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
          shell.choose(shell.cursor); event.accepted = true
        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
          const i = event.key - Qt.Key_1
          if (i < shell.rows.length) { shell.cursor = i; shell.choose(i) }
          event.accepted = true
        }
      }
    }

    Rectangle {
      id: card
      width: Math.min(shell.st.space(shell.menuWidth), win.width - shell.st.gapsOut * 2)
      height: Math.min(content.implicitHeight + shell.margin * 2, win.height - shell.st.gapsOut * 2)
      anchors.centerIn: parent
      color: shell.bg
      border.color: shell.edge
      border.width: shell.border
      radius: shell.st.cornerRadius

      MouseArea { anchors.fill: parent }  // taps on the card don't cancel

      // The effect, drawn over the card in each text line's own place and font.
      Canvas {
        id: fxCanvas
        anchors.fill: parent
        visible: (shell.intro || shell.fxKeep) && shell.fxFrames.length > 0
        z: 2
        Connections { target: shell; function onFxFrameChanged() { fxCanvas.requestPaint() } }
        Timer { interval: 150; repeat: true; running: shell.fxKeep && !shell.minimized; onTriggered: fxCanvas.requestPaint() }
        onHeightChanged: requestPaint()   // the card grew (a long answer): lines moved
        onPaint: {
          const ctx = getContext("2d")
          ctx.reset()
          const frame = shell.fxFrames[shell.fxFrame]
          if (!frame) return
          ctx.textBaseline = "top"
          for (let r = 0; r < frame.length && r < shell.fxLines.length; r++) {
            const row = shell.fxLines[r]
            const segs = row.segs
            for (const cell of frame[r]) {
              const col = cell[0]
              // The segment this column belongs to (or the nearest one, for loose particles).
              let sg = segs[0]
              for (const s2 of segs) if (col >= s2.col) sg = s2
              if (!shell.intro && !(sg.item && sg.item.visible && sg.item.text === sg.item.fxDrawn)) continue
              const k = col - sg.col
              const avg = sg.n ? sg.xs[sg.n] / sg.n : 10
              const at = sg.item ? sg.item.mapToItem(fxCanvas, 0, 0) : null
              const x = (at ? at.x + sg.dx : sg.x) + (k >= 0 && k < sg.n ? sg.xs[k] : k * avg)
              const y = at ? at.y + sg.dy : sg.y
              ctx.font = (sg.font.bold || sg.font.weight >= Font.DemiBold ? "bold " : "") +
                         sg.font.pixelSize + "px '" + sg.font.family + "'"
              ctx.globalAlpha = cell[2] ? 1 : sg.op
              ctx.fillStyle = cell[2] || sg.color
              ctx.fillText(cell[1], x, y)
            }
          }
        }
        MouseArea { anchors.fill: parent; enabled: shell.intro; onClicked: shell.endIntro() }
      }

      Flickable {
        id: flick
        onContentYChanged: if (contentY !== 0) shell.fxKeep = false   // kept frame can't scroll
        anchors.fill: parent
        anchors.margins: shell.margin
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: content
          width: parent.width
          spacing: shell.gap

          // Claude's reply (or its summary), then a light grey line. Not part of the effect.
          Column {
            width: parent.width
            spacing: shell.gap + 4
            visible: shell.replyText !== ""
            Column {
              width: parent.width
              spacing: 4
              Text {
                text: shell.replyFull !== "" && !shell.showFull ? "Claude said (summary)" : "Claude said"
                opacity: shell.textOpacity
                color: shell.accent
                font.family: shell.font
                font.pixelSize: 11
                font.letterSpacing: -0.4
              }
              Text {
                width: parent.width
                text: shell.showFull ? shell.replyFull : shell.replyText
                opacity: shell.textOpacity
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: shell.dim
                font.family: shell.font
                font.pixelSize: 12
                font.letterSpacing: -0.6
                lineHeight: 1.0
              }
              Text {
                visible: shell.replyFull !== ""
                text: shell.showFull ? "Show less" : "Show the full reply"
                opacity: shell.textOpacity
                color: shell.accent
                font.family: shell.font
                font.pixelSize: 12
                font.underline: true
                topPadding: 6
                bottomPadding: 6
                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -8  // a bigger target for a finger
                  onClicked: { shell.fxKeep = false; shell.showFull = !shell.showFull }
                }
              }
            }
            Rectangle { width: parent.width; height: 1; color: shell.rule }
          }

          // The question: smaller, darker, tighter; then a light grey line.
          Column {
            width: parent.width
            spacing: shell.gap + 4
            visible: shell.question !== ""
            Column {
              width: parent.width
              spacing: 4
              Text {
                text: Quickshell.env("CT_TITLE") || "Claude asks"
                property bool fxPart: true
                property real fxOpacity: 1
                property string fxDrawn: ""
                opacity: (shell.fxKeep && fxDrawn !== "" && fxDrawn === text) ? 0 : shell.textOpacity * fxOpacity
                color: shell.accent
                font.family: shell.font
                font.pixelSize: 11  // "Claude asks" (set by the user)
                font.letterSpacing: -0.4
              }
              Text {
                width: parent.width
                text: shell.question
                property bool fxPart: true
                property real fxOpacity: 1
                property string fxDrawn: ""
                opacity: (shell.fxKeep && fxDrawn !== "" && fxDrawn === text) ? 0 : shell.textOpacity * fxOpacity
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: shell.dim
                font.family: shell.font
                font.pixelSize: 14  // the question (set by the user; answers use the menu heading size)
                font.letterSpacing: -0.8
                lineHeight: 1.0
              }
            }
            Rectangle { width: parent.width; height: 1; color: shell.rule }
          }

          // The prompt line, as the menu shows it.
          Text {
            width: parent.width
            height: shell.headerHeight
            visible: shell.prompt !== "" && !shell.inputMode
            text: shell.prompt + "…"
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            color: shell.fg
            property bool fxPart: true
            property real fxOpacity: 0.58
            property string fxDrawn: ""
                opacity: (shell.fxKeep && fxDrawn !== "" && fxDrawn === text) ? 0 : shell.textOpacity * fxOpacity
            font.family: shell.font
            font.pixelSize: shell.st.font.heading
          }

          // The answers.
          Column {
            width: parent.width
            spacing: shell.rowSpacing
            visible: !shell.inputMode
            Repeater {
              model: shell.count
              delegate: Rectangle {
                id: row
                required property int index
                readonly property bool isApply: shell.multi && index === shell.rows.length
                readonly property var item: isApply
                  ? { "icon": "", "label": "Apply", "detail": shell.picked.length + " selected" }
                  : shell.rows[index]
                readonly property bool hasCursor: shell.cursor === index
                readonly property bool ticked: shell.picked.indexOf(index) >= 0
                width: parent.width
                // Tall enough for the label and its description, however many lines they wrap to.
                height: Math.max(item.detail ? shell.detailRow : shell.baseRow,
                                 textCol.implicitHeight + shell.st.spacing.rowPaddingX * 2)
                color: hasCursor ? shell.selectedBg : "transparent"
                radius: shell.st.cornerRadius

                Text {
                  id: icon
                  property bool fxPart: true
                  property real fxOpacity: 1
                  property string fxDrawn: ""
                opacity: (shell.fxKeep && fxDrawn !== "" && fxDrawn === text) ? 0 : shell.textOpacity * fxOpacity
                  width: shell.st.space(36)
                  anchors.left: parent.left
                  anchors.leftMargin: shell.st.space(8)
                  // Level with the label's first line.
                  y: textCol.y + (label.contentHeight / Math.max(1, label.lineCount) - height) / 2
                  horizontalAlignment: Text.AlignHCenter
                  text: shell.multi && !row.isApply ? (row.ticked ? "✓" : "○") : (row.item.icon || "")
                  color: row.hasCursor ? shell.accent : shell.fg
                  font.family: shell.font
                  font.pixelSize: shell.st.font.iconLarge
                }
                Column {
                  id: textCol
                  anchors.left: icon.right
                  anchors.leftMargin: shell.st.space(6)
                  anchors.right: parent.right
                  anchors.rightMargin: shell.st.space(6)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: shell.st.space(3)
                  Text {
                    id: label
                    property bool fxPart: true
                    property real fxOpacity: 1
                    property string fxDrawn: ""
                opacity: (shell.fxKeep && fxDrawn !== "" && fxDrawn === text) ? 0 : shell.textOpacity * fxOpacity
                    width: parent.width
                    text: row.item.label || ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: row.hasCursor ? shell.accent : shell.fg
                    font.family: shell.font
                    font.pixelSize: shell.st.font.heading
                    font.weight: Font.Medium
                  }
                  Text {
                    width: parent.width
                    visible: !!row.item.detail
                    text: row.item.detail || ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: shell.fg
                    property bool fxPart: true
                    property real fxOpacity: 0.52
                    property string fxDrawn: ""
                opacity: (shell.fxKeep && fxDrawn !== "" && fxDrawn === text) ? 0 : shell.textOpacity * fxOpacity
                    font.family: shell.font
                    font.pixelSize: shell.st.font.bodySmall
                  }
                }
                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  onEntered: shell.cursor = row.index
                  onClicked: { shell.cursor = row.index; shell.choose(row.index) }
                }
              }
            }
          }

          // Input mode: a text box with a visible, blinking cursor. Enter sends;
          // Shift+Enter adds a line.
          Column {
            width: parent.width
            spacing: shell.gap
            visible: shell.inputMode
            TextEdit {   // several lines: Shift+Enter starts a new one, Enter sends
              id: field
              width: parent.width
              // An earlier answer to edit (CT_INITIAL), with the cursor at its end.
              text: Quickshell.env("CT_INITIAL") || ""
              Component.onCompleted: cursorPosition = text.length
              focus: shell.inputMode
              color: shell.fg
              selectionColor: shell.accent
              selectedTextColor: shell.bg
              font.family: shell.font
              font.pixelSize: shell.st.font.heading
              wrapMode: TextEdit.Wrap
              textFormat: TextEdit.PlainText
              cursorVisible: true
              cursorDelegate: Rectangle {
                width: 2
                color: shell.accent
                SequentialAnimation on opacity {
                  loops: Animation.Infinite
                  running: true
                  NumberAnimation { to: 0; duration: 500; easing.type: Easing.InOutQuad }
                  NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutQuad }
                }
              }
              Text {
                visible: !field.text
                text: shell.prompt || "Type your answer"
                property bool fxPart: true
                property real fxOpacity: 1
                property string fxDrawn: ""
                opacity: (shell.fxKeep && fxDrawn !== "" && fxDrawn === text) ? 0 : shell.textOpacity * fxOpacity
                color: shell.dim
                font: field.font
                x: 6
              }
              Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                  if (event.modifiers & Qt.ShiftModifier) { field.insert(field.cursorPosition, "\n") }
                  else shell.send()
                  event.accepted = true
                } else if (event.key === Qt.Key_Escape) { shell.toTerminal(); event.accepted = true }
              }
            }
            // Big buttons for touch: Back to the question, Send the answer.
            Row {
              width: parent.width
              spacing: shell.gap
              Repeater {
                model: [{ "icon": "\u{F004D}", "label": "Back", "act": "back" },
                        { "icon": "\u{F048A}", "label": "Send", "act": "send" }]
                delegate: Rectangle {
                  id: btn
                  required property var modelData
                  readonly property bool primary: modelData.act === "send"
                  readonly property bool enabledNow: !primary || field.text.trim() !== ""
                  width: (parent.width - shell.gap) / 2
                  height: shell.baseRow
                  radius: shell.st.cornerRadius
                  color: primary && enabledNow ? shell.selectedBg : "transparent"
                  border.color: shell.edge
                  border.width: shell.border
                  opacity: enabledNow ? 1 : 0.45
                  Text {
                    anchors.centerIn: parent
                    text: btn.modelData.icon + "  " + btn.modelData.label
                    property bool fxPart: true
                    property real fxOpacity: 1
                    property string fxDrawn: ""
                opacity: (shell.fxKeep && fxDrawn !== "" && fxDrawn === text) ? 0 : shell.textOpacity * fxOpacity
                    textFormat: Text.PlainText
                    color: btn.primary && btn.enabledNow ? shell.accent : shell.fg
                    font.family: shell.font
                    font.pixelSize: shell.st.font.heading
                  }
                  MouseArea {
                    anchors.fill: parent
                    onClicked: btn.modelData.act === "send" ? shell.send() : shell.back()
                  }
                }
              }
            }
          }
        }
      }
    }

    Component.onCompleted: {
      (shell.inputMode ? field : keys).forceActiveFocus()
      if (shell.intro && win.visible) fxLayout.start()
    }
  }

  // Fallback while hidden, when the bar widget isn't there: a small bar at the
  // top of the screen. Tap it to come back.
  PanelWindow {
    visible: shell.minimized && shell.usePill
    anchors.top: true
    margins.top: shell.st.space(40)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "claude-touch-waiting"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    implicitWidth: pill.width
    implicitHeight: pill.height
    Rectangle {
      id: pill
      width: pillText.implicitWidth + shell.st.space(48)
      height: Math.max(shell.baseRow, pillText.implicitHeight + shell.st.space(20))
      color: shell.bg
      border.color: shell.accent
      border.width: shell.border
      radius: shell.st.cornerRadius
      Text {
        id: pillText
        anchors.centerIn: parent
        text: "Claude is waiting for your answer  ·  tap to open"
        color: shell.accent
        font.family: shell.font
        font.pixelSize: shell.st.font.heading
      }
      MouseArea { anchors.fill: parent; onClicked: shell.restore() }
    }
  }
}
