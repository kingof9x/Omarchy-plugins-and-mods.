import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The little Claude Code critter, roaming the whole bar.
//
// Its slot in the bar is its bed. While no `claude` process runs it walks
// home and sleeps there. While one does, it lives the session out across the
// full width of the bar, acting out what Claude Code is doing, as reported by
// the hooks in claude-hook.sh:
//
//   idle      wanders, stops to look around, sits down, blinks, hops
//   thinking  paces slowly, eyes up, Claude's spinner turning by its head
//   reading   walks slowly, eyes down, scanning (Read, Grep, web)
//   typing    stands and taps away with both arms (Edit, Write)
//   running   sprints back and forth (Bash)
//   working   trots about (any other tool, subagents)
//
// Each subagent Claude spawns pops out of it as a smaller critter in that
// agent's colour, the same colour Claude Code gives the agent in the
// terminal. The little ones never write code: they think (pacing, spinner)
// or run around while their agent works, then run back into the big one and
// vanish when it finishes.
//   waiting   faces you, waves and hops with a "!" (permission prompt)
//   done      a little arms-up double hop, then idle
//
// Local change (kingof9x, see ~/.config/omarchy/plugin-patches/): while a
// claude-terminal-touch question card is hidden, it calls
// `omarchy-shell claude-waiting show <card>` and the critter goes into help
// mode: it runs back to its bed and jumps there waving, with a "!" and a speech bubble.
// Tapping it reopens the card (`qs ipc -p <card> call claudeTouch restore`).
// Otherwise a click opens the Claude Pulse panel (omarchy-shell claude-pulse toggle).
//
// kingof9x: with Hyprland animations off (power-saver on battery) it stays on
// its bed but keeps animating there: blinks, looks about, waves, hops, types.
// Right-click the bed for a menu: "Clawd animations" lets it roam anyway
// (saved in ~/.local/state/claude-critter/settings.json) and "Ghostty cursor
// FX" switches cursor-fx on or off (cursor-fx.sh).
//
// The sprite is the banner from Claude Code's welcome screen, read pixel by
// pixel out of its quadrant block characters:
//    ▐▛███▜▌
//   ▝▜█████▛▘
//     ▘▘ ▝▝
BarWidget {
  id: root
  moduleName: "airtzro.claude-critter"

  implicitWidth: bed.implicitWidth
  implicitHeight: bed.implicitHeight

  // ---------------------------------------------------------------- state

  property bool alive: false
  property string reported: "idle"
  // kingof9x: a hidden claude-terminal-touch card waiting on you (its shell.qml path).
  // kingof9x: question cards waiting for you, oldest first (claude-terminal-touch).
  // Each is {card: shell.qml path, pid: its quickshell pid (0 = an older card that
  // gave none), open: shown now, t: when it first arrived}.
  property var cards: []
  readonly property var waitingCards: cards.filter(c => !c.open)
  readonly property int waitingCount: waitingCards.length
  readonly property bool helping: waitingCount > 0
  property bool draining: false   // you opened one from the line: open the next when it's done
  property bool queueAll: false   // "Enable queue": every card waits here instead of popping up
  // kingof9x (2026-12-10, a Claude Code session, requested by kingof9x): a card
  // that is open on screen also means Claude waits for you. Before, the critter
  // showed "done" and idled while the Stop hook's question card was open.
  readonly property bool cardOpen: cards.some(c => c.open)
  readonly property string mood: helping ? "waiting" : !alive ? "sleep" : cardOpen ? "waiting" : (reported === "done" ? "idle" : reported)
  property string lastMood: "sleep"

  // kingof9x: on battery (UPower) it
  // stays on its bed but still animates there, at normal speed. `motion` is
  // in-place animation (always on); roaming is canRoam. It roams when plugged
  // in and stays home on battery. "Clawd animations" in the right-click
  // menu overrides that until the next plug or unplug.
  readonly property bool motion: true
  // On battery, from UPower: Hyprland's animation switch is not seen until a config reload.
  readonly property bool lowPower: UPower.onBattery
  property var roamOverride: null   // null: follow power; true/false: the menu's choice
  onLowPowerChanged: roamOverride = null
  readonly property bool clawdAnimations: roamOverride !== null ? roamOverride : !lowPower
  property bool themeColor: true
  function dur(ms) { return ms }
  readonly property var busyMoods: ["thinking", "reading", "typing", "running", "working"]
  readonly property bool busy: busyMoods.indexOf(mood) >= 0

  // Pose.
  property int look: 0            // -1 left, 0 at you, 1 right
  property string gaze: "mid"     // mid, up, down
  property string arms: "down"    // down, left, right, both
  property bool sitting: true
  property bool blinking: false
  property int legFrame: 0
  property real hopOffset: 0
  property int legInterval: 110

  // kingof9x: the active theme's accent (live on theme change), or Claude
  // orange with "Follow theme colour" off in the right-click menu.
  readonly property color bodyColor: themeColor ? Commons.Color.accent : "#D97757"
  readonly property int colW: 2
  readonly property int rowH: 3

  // Geometry in the bar window's coordinates.
  property Item host: null
  property real homeX: 0
  property real groundY: 0
  property real minX: 0
  property real maxX: 0
  readonly property bool canRoam: host !== null && !vertical && clawdAnimations

  // The clock/weather cluster in the middle of the bar is never walked
  // over: crossing it goes through a portal at each end.
  property bool hasGate: false
  property real gateL: 0
  property real gateR: 0
  readonly property real leftDoor: gateL - critter.width - 7
  readonly property real rightDoor: gateR + 7
  property real routeTarget: NaN
  property real routeSpeed: 40
  property bool warping: false
  property real warp: 0          // 0 whole, 1 gone into the portal
  property real portalOpen: 0
  property int portalDir: 1
  property bool warpEntering: true
  property real warpFromX: 0
  property real warpToX: 0
  property real exitFromX: 0
  property real exitToX: 0

  // ---------------------------------------------------------------- code trail
  //
  // While Claude writes code, the critter walks left to right and leaves a
  // line of syntax-highlighted (fake) code behind it. Walking right to left
  // over code, in any mood, it eats it. Leftovers get eaten when idle, and
  // fade away when it falls asleep.
  //
  // Coding = an Edit/Write is running, or one ran in the last 45 s and Claude
  // is thinking (that is when it composes the next edit).
  property bool coding: false
  property string codePhase: "write"   // next pass: write (go right) or eat (come back)
  property real passStart: 0
  property real eatPlan: NaN
  property bool munching: false
  property real penX: NaN

  // ---------------------------------------------------------------- subagents
  //
  // One small critter per running subagent: {aid, colour, mood, leaving}.
  ListModel { id: minis }

  // Claude Code's own subagent colours (its dark theme).
  readonly property var subPalette: ({ red: "#dc2626", blue: "#6a9bcc", green: "#16a34a", yellow: "#ca8a04",
                                       purple: "#827dbd", orange: "#d97757", pink: "#c46686", cyan: "#0891b2" })

  function syncMinis(subs) {
    for (var i = minis.count - 1; i >= 0; i--) {
      var m = minis.get(i)
      var s = subs[m.aid]
      delete subs[m.aid]
      if (m.leaving) continue
      if (!s) minis.setProperty(i, "leaving", true)
      else if (m.mood !== s.mood) minis.setProperty(i, "mood", s.mood)
    }
    for (var id in subs)
      if (minis.count < 8) minis.append({ aid: id, colour: subs[id].colour, mood: subs[id].mood, leaving: false })
  }

  function dropMini(aid) {
    for (var i = 0; i < minis.count; i++)
      if (minis.get(i).aid === aid) { minis.remove(i); return }
  }

  ListModel { id: codeTokens }   // live code, ordered by x: {tx, w, k, txt}
  ListModel { id: crumbs }       // tokens being eaten, for their exit animation

  readonly property real charW: Math.max(3, codeMetrics.advanceWidth("0"))
  readonly property real codeY: groundY + critter.height - codeMetrics.height + 1
  FontMetrics { id: codeMetrics; font.family: "monospace"; font.pixelSize: 9 }

  // Syntax colours, from the current Omarchy theme's colors.toml.
  property var syn: ({ k: "#c97fd6", f: "#7591d8", s: "#86c29b", n: "#e8895c",
                       t: "#e6c172", c: "#827c90", i: "#dcd5c6", p: "#c9c1b2" })

  FileView {
    id: themeColors
    path: Commons.Color.currentThemePath + "/colors.toml"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.loadSyntax(text())
  }
  Connections {
    target: Commons.Color
    function onForegroundChanged() { themeColors.reload() }
    function onAccentChanged() { themeColors.reload() }
  }

  function loadSyntax(raw) {
    var c = {}
    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var m = lines[i].match(/^\s*([A-Za-z0-9_]+)\s*=\s*["']?(#[0-9A-Fa-f]{6})/)
      if (m) c[m[1]] = m[2]
    }
    function pick() {
      for (var j = 0; j < arguments.length; j++) if (c[arguments[j]]) return c[arguments[j]]
      return null
    }
    var fg = pick("foreground", "color7") || syn.i
    syn = {
      k: pick("magenta", "color5") || syn.k,
      f: pick("blue", "color4") || syn.f,
      s: pick("green", "color2") || syn.s,
      n: pick("orange", "red", "color1") || syn.n,
      t: pick("yellow", "color3") || syn.t,
      c: pick("dark_foreground", "muted", "color8") || syn.c,
      i: fg,
      p: pick("light_foreground") || fg
    }
  }

  // Fake code, one statement at a time. type:text, split on "|".
  readonly property var codeLines: [
    "k:const |i:$n |p:= |f:$f|p:(|n:$N|p:);",
    "k:def |f:$f|p:(|i:self|p:, |i:$n|p:):",
    "k:if |i:$n |p:< |n:$N|p::",
    "k:return |i:$n|p:.|f:$f|p:()",
    "k:let |k:mut |i:$n|p:: |t:$T |p:= |t:$T|p:::|f:new|p:();",
    "c:// TODO: $n",
    "c:# feed the critter",
    "k:for |i:i |k:in |f:range|p:(|n:$N|p:):",
    "f:print|p:(|s:\"$n\"|p:)",
    "k:import |i:$n",
    "k:fn |f:$f|p:() -> |t:bool |p:{",
    "k:while |k:true |p:{",
    "p:}",
    "k:async |k:function |f:$f|p:(|i:$n|p:) {",
    "k:await |f:$f|p:(|s:'$n'|p:);",
    "t:$T |p:{ |i:id|p:: |i:$n |p:}",
    "i:$n |p:+= |n:$N",
    "k:match |i:$n |p:{ |t:Some|p:(|i:x|p:) => |i:x|p:, _ => |n:0 |p:}",
    "k:class |t:$T|p::",
    "k:try |p:{ |f:$f|p:() } |k:catch |p:{}",
    "k:echo |s:\"$n\" |p:> |i:/dev/null"
  ]
  readonly property var codeNames: ["x", "n", "mood", "node", "snack", "pixel", "crumb", "paws", "buf", "todo", "line", "tail", "nap", "yum"]
  readonly property var codeFuncs: ["eat", "nibble", "render", "parse", "walk", "hop", "think", "build", "fetch", "chomp", "update", "emit"]
  readonly property var codeTypes: ["Critter", "Token", "Vec", "Mood", "Pixel", "Snack", "Bar"]
  property var tokQueue: []

  function pickOf(list) { return list[Math.floor(Math.random() * list.length)] }

  function peekTok() {
    if (tokQueue.length === 0) {
      var parts = pickOf(codeLines).split("|")
      for (var i = 0; i < parts.length; i++) {
        var cut = parts[i].indexOf(":")
        var t = parts[i].slice(cut + 1)
          .replace("$n", pickOf(codeNames)).replace("$f", pickOf(codeFuncs))
          .replace("$T", pickOf(codeTypes)).replace("$N", String(Math.floor(Math.random() * 100)))
        tokQueue.push({ k: parts[i].slice(0, cut), t: t })
      }
      tokQueue.push({ k: "p", t: "  " })
    }
    return tokQueue[0]
  }

  function lastEnd() {
    if (codeTokens.count === 0) return NaN
    var t = codeTokens.get(codeTokens.count - 1)
    return t.tx + t.w
  }

  // Lay code behind the critter while it writes, walking right.
  function writeTick() {
    if (!coding || !mover.running || look <= 0 || warping) return
    var rear = critter.x - 1
    var end = lastEnd()
    if (!isNaN(end) && end > rear + 2) return   // still walking over its own code
    // The pen stays put while the critter walks away from it; it only
    // restarts at its back after a gap.
    if (isNaN(penX) || penX > rear + 2 || rear - penX > 120)
      penX = (!isNaN(end) && end >= rear - 120) ? end : rear
    var pen = penX
    var guard = 0
    while (codeTokens.count < 400 && guard++ < 8) {
      var tok = peekTok()
      var w = tok.t.length * charW
      if (pen + w > rear) break
      tokQueue.shift()
      if (tok.t.trim().length > 0) codeTokens.append({ tx: pen, w: w, k: tok.k, txt: tok.t })
      else if (codeTokens.count > 0) codeTokens.setProperty(codeTokens.count - 1, "w", codeTokens.get(codeTokens.count - 1).w + w)
      pen += w
    }
    penX = pen
  }

  // Eat code under the mouth while walking left.
  function eatTick() {
    if (!mover.running || look >= 0 || warping) return
    var mouth = critter.x + 1
    var reach = critter.x + critter.width * 0.55
    for (var i = codeTokens.count - 1; i >= 0; i--) {
      var t = codeTokens.get(i)
      if (t.tx >= reach) continue
      if (t.tx + t.w <= mouth) break
      eatToken(i, true)
    }
  }

  function eatToken(i, bite) {
    var t = codeTokens.get(i)
    crumbs.append({ tx: t.tx, k: t.k, txt: t.txt })
    codeTokens.remove(i)
    crumbsClear.restart()
    if (bite) { munching = true; munchOff.restart() }
  }

  // Code never sits under the centre cluster or off the roaming range.
  function purgeTrail() {
    for (var i = codeTokens.count - 1; i >= 0; i--) {
      var t = codeTokens.get(i)
      if ((hasGate && t.tx < gateR && t.tx + t.w > gateL) || t.tx < minX - 2 || t.tx + t.w > maxX + critter.width)
        eatToken(i, false)
    }
  }

  function fadeTrail() {
    if (codeTokens.count > 0 && !trailFade.running) trailFade.restart()
  }

  SequentialAnimation {
    id: trailFade
    NumberAnimation { target: trail; property: "opacity"; to: 0; duration: root.dur(900); easing.type: Easing.OutCubic }
    ScriptAction { script: { codeTokens.clear(); trail.opacity = 1 } }
  }

  Timer {
    interval: 40
    repeat: true
    running: root.host !== null && root.alive && root.canRoam
    onTriggered: { root.writeTick(); root.eatTick() }
  }
  Timer { id: crumbsClear; interval: 400; onTriggered: crumbs.clear() }
  Timer { id: munchOff; interval: 260; onTriggered: root.munching = false }

  function sideBounds(x) {
    if (!hasGate) return [minX, maxX]
    return sideOf(x) < 0 ? [minX, leftDoor] : [rightDoor, maxX]
  }

  // Writing passes: right, laying code; back left, eating it; again.
  function codeStep() {
    var x = critter.x
    var b = sideBounds(x)
    gaze = "down"
    if (codePhase === "eat") {
      codePhase = "write"
      walkTo(Math.max(b[0], passStart), rand(38, 50))
      return
    }
    var room = b[1] - x
    if (room < 60) {
      // Out of room: back up (eating as it goes), then write.
      walkTo(Math.max(b[0], x - rand(150, 300)), 45)
      return
    }
    if (Math.random() < 0.2) { look = 0; pause(rand(400, 900)); codePhase = "start"; return }
    passStart = x
    codePhase = "eat"
    walkTo(x + rand(Math.min(room, 120), Math.min(room, 380)), rand(22, 30))
  }

  onCodingChanged: {
    if (!alive) return
    if (!canRoam) { gaze = coding ? "down" : "mid"; return }
    mover.stop()
    cancelWarp()
    codePhase = "write"
    eatPlan = NaN
    gaze = coding ? "down" : "mid"
    brain.interval = 150
    brain.restart()
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ---------------------------------------------------------------- options menu
  //
  // kingof9x: right-click the bed. "Clawd animations" lets it roam (for the
  // current power state), "Follow theme colour" picks its colour, and
  // "Ghostty cursor FX" switches cursor-fx on or off.
  property bool menuOpen: false
  property string cursorFx: "missing"   // active effect, "off", or "missing"
  readonly property bool cursorFxOn: cursorFx !== "off" && cursorFx !== "missing"
  function close() { menuOpen = false }
  function toggleMenu() {
    menuOpen = !menuOpen
    if (menuOpen && !cursorProbe.running) cursorProbe.running = true
  }

  readonly property string scriptDir: decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^file:\/\//, ""))
  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/claude-critter"

  Process {
    id: cursorProbe
    command: ["sh", root.scriptDir + "cursor-fx.sh", "state"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var v = String(text || "").trim()
        root.cursorFx = /^[a-z0-9_-]{1,32}$/.test(v) ? v : "missing"
      }
    }
  }
  Process {
    id: cursorSwitch
    onExited: if (!cursorProbe.running) cursorProbe.running = true
  }
  function setCursorFx(on) {
    if (cursorSwitch.running) return
    cursorFx = on ? "on" : "off"   // shown at once; the probe after the switch corrects it
    cursorSwitch.command = ["sh", scriptDir + "cursor-fx.sh", on ? "on" : "off"]
    cursorSwitch.running = true
  }

  // Made at start, so the first save has somewhere to go.
  Process { id: mkStateDir; running: true; command: ["mkdir", "-p", root.stateDir] }
  FileView {
    id: settingsFile
    path: root.stateDir + "/settings.json"
    blockLoading: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      try {
        var d = JSON.parse(text())
        if (typeof d.themeColor === "boolean") root.themeColor = d.themeColor
        if (typeof d.queue === "boolean") root.queueAll = d.queue
      } catch (e) {}
    }
  }
  function saveSettings() {
    // claude-terminal-touch reads "queue" from this file too.
    settingsFile.setText(JSON.stringify({ themeColor: themeColor, queue: queueAll }) + "\n")
  }
  function setClawdAnimations(on) { roamOverride = on }
  function setQueueAll(on) {
    queueAll = on
    saveSettings()
  }
  function setThemeColor(on) {
    themeColor = on
    saveSettings()
  }

  PopupCard {
    id: menu
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.menuOpen
    contentWidth: menu.fittedContentWidth(Math.max(Style.space(200), queueRow.contentWidth, animRow.contentWidth, colorRow.contentWidth, fxRow.contentWidth))
    contentHeight: menu.fittedContentHeight(menuColumn.implicitHeight)

    Column {
      id: menuColumn
      width: parent.width

      PopupMenuRow {
        id: queueRow
        text: strings.t("menu.queue")
        checked: root.queueAll
        onTriggered: { root.setQueueAll(!root.queueAll); root.close() }
      }
      PopupMenuRow {
        id: animRow
        text: strings.t("menu.animations")
        checked: root.clawdAnimations
        onTriggered: { root.setClawdAnimations(!root.clawdAnimations); root.close() }
      }
      PopupMenuRow {
        id: colorRow
        text: strings.t("menu.themeColor")
        checked: root.themeColor
        onTriggered: { root.setThemeColor(!root.themeColor); root.close() }
      }
      PopupMenuRow {
        id: fxRow
        visible: root.cursorFx !== "missing"
        text: strings.t("menu.cursorFx")
        checked: root.cursorFxOn
        onTriggered: { root.setCursorFx(!root.cursorFxOn); root.close() }
      }
    }
  }

  // ---------------------------------------------------------------- polling
  //
  // One small shell a second: which sessions are alive, and what their mood
  // files say. A session is alive while the `claude` process the hook
  // recorded in <session>.pid still runs; a dead one's files are swept.
  // A session left idle for 15 minutes dozes off too.
  Process {
    id: probe
    running: false
    command: ["sh", "-c",
      "d=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/claude-critter; [ -d \"$d\" ] || exit 0; cd \"$d\" || exit 0; " +
      "for p in *.pid; do [ -f \"$p\" ] || continue; s=${p%.pid}; pid=$(cat \"$p\" 2>/dev/null); " +
      "if [ -n \"$pid\" ] && [ \"$(cat /proc/$pid/comm 2>/dev/null)\" = claude ]; then " +
      "w=$(cat \"$s\" 2>/dev/null); " +
      "if [ \"$w\" = idle ] || [ \"$w\" = done ]; then [ -n \"$(find \"$s\" -mmin -15 2>/dev/null)\" ] || continue; fi; " +
      "echo alive; echo \"$w\"; cat \"$s.wrote\" \"$s\".sub.* 2>/dev/null; " +
      "else rm -f \"$p\" \"$s\" \"$s.wrote\" \"$s\".sub.*; fi; done; true"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyProbe(text)
    }
  }

  Timer {
    interval: 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!probe.running) probe.running = true
  }

  // Clicking its bed brings the Claude Code window forward: focus-claude.sh
  // finds the busiest live session's terminal in Hyprland. The critter hops
  // on the click; if no window can be found it also dims a moment, which
  // shows even with reduced motion. Asleep it only stirs (opens its eyes,
  // stops snoring): a session idle for a while still gets focused, and with
  // none it dozes off again.
  Process {
    id: focuser
    running: false
    command: ["sh", decodeURIComponent(Qt.resolvedUrl("focus-claude.sh").toString().replace(/^file:\/\//, ""))]
    onExited: (exitCode, exitStatus) => { if (exitCode !== 0 && root.mood !== "sleep") root.nudge() }
  }

  // kingof9x: help mode. Questions from claude-terminal-touch wait here in a line,
  // oldest first. Each is one hook run (run = its pid; it may show several cards in
  // turn: a question, its text box, the next question), with pid = the quickshell
  // pid of its current card, or 0 for an older card that gives only its path.
  // Tapping opens the oldest; when its run ends, the next one opens.
  Process { id: cardCaller }
  function openCard(c) {
    if (c.pid <= 0 && c.run > 0) return
    cardCaller.command = c.pid > 0
      ? ["qs", "ipc", "--pid", String(c.pid), "call", "claudeTouch", "restore"]
      : ["qs", "ipc", "-n", "-p", c.card, "call", "claudeTouch", "restore"]
    cardCaller.running = true
    put(c.run, c.card, c.pid, true)
  }
  function reopenCard() {
    if (!helping || cardCaller.running) return false
    draining = true
    openCard(waitingCards[0])
    return true
  }
  function same(c, run, card) { return run > 0 ? c.run === run : (c.run === 0 && c.card === card) }
  function put(run, card, pid, open) {
    let found = false
    const next = cards.map(c => {
      if (!same(c, run, card)) return c
      found = true
      return Object.assign({}, c, { card: card || c.card, pid: pid > 0 ? pid : c.pid, open: open })
    })
    if (!found) next.push({ card: card, run: run, pid: pid, open: open, t: Date.now() })
    next.sort((a, b) => a.t - b.t)
    cards = next
  }
  function drop(run, card) {
    const was = cards.find(c => same(c, run, card))
    cards = cards.filter(c => !same(c, run, card))
    // You just answered the open question: open the next waiting one (with "Enable
    // queue" on, only while working through the line from a tap on Clawd).
    if (was && was.open && (draining || !queueAll)) {
      if (helping) Qt.callLater(() => { if (!cardCaller.running && root.helping) root.openCard(root.waitingCards[0]) })
      else draining = false
    }
  }
  function validCard(path) { return path.startsWith("/") && path.endsWith("/shell.qml") && path.length <= 1024 }
  // Hook runs that ended without saying so (killed, timed out) leave the line.
  Process {
    id: cardSweep
    property var runs: []
    command: ["sh", "-c", 'for p in "$@"; do [ -d /proc/$p ] || echo "$p"; done', "sh"].concat(runs.map(String))
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: String(text).split("\n").filter(x => x).forEach(p => root.drop(Number(p), ""))
    }
  }
  Timer {
    interval: 5000; repeat: true
    running: root.cards.some(c => c.run > 0)
    onTriggered: if (!cardSweep.running) { cardSweep.runs = root.cards.filter(c => c.run > 0).map(c => c.run); cardSweep.running = true }
  }
  IpcHandler {
    target: "claude-waiting"
    // A new question (hook run) asks how to start, and takes its place at once so
    // two arriving together never both pop up: "wait" (join the line: the queue
    // is on, or another question is open or waiting) or "show". hidden=1: it
    // will start hidden anyway (a fullscreen app is focused).
    function policy(path: string, run: int, hidden: int): string {
      if (!validCard(path) || run <= 0) return "show"
      const wait = hidden === 1 || root.queueAll || root.cards.some(c => c.run !== run)
      root.put(run, path, 0, !wait)
      return wait ? "wait" : "show"
    }
    // Its card hid itself or started hidden: it waits in the line.
    function wait(path: string, run: int, pid: int): string {
      if (!validCard(path) || run <= 0 || pid <= 0) return "refused"
      if (root.cards.some(c => root.same(c, run, path) && c.open)) root.draining = false   // you put it away
      root.put(run, path, pid, false)
      return "ok"
    }
    // Its card is on screen (it opened, or you brought it back).
    function opened(path: string, run: int, pid: int): string {
      if (!validCard(path) || run <= 0 || pid <= 0) return "refused"
      root.put(run, path, pid, true)
      return "ok"
    }
    // The question is answered (or given up): it leaves the line.
    function done(run: int): void { root.drop(run, "") }
    // Older cards: show(path) / hide().
    function show(path: string): string {
      if (!validCard(path)) return "refused"
      root.put(0, path, 0, false)
      return "ok"
    }
    function hide(): void { root.cards = root.cards.filter(c => c.run !== 0) }
    function ping(): string { return "ok" }
    // For checking: the line as JSON.
    function list(): string { return JSON.stringify(root.cards.map(c => ({ run: c.run, pid: c.pid, open: c.open }))) }
  }

  // kingof9x: a click opens the Claude Pulse panel (io.github.iammhador.claude-pulse)
  // right under the critter (patched Pulse: openAt x width, in bar-window coordinates);
  // if Pulse isn't on the bar, it focuses Claude Code's window as before.
  Process {
    id: pulseToggle
    onExited: function(code) { if (code !== 0 && !focuser.running) focuser.running = true }
  }
  function openPulse() {
    var win = critter.QsWindow.window
    var p = win ? critter.mapToItem(win.contentItem, 0, 0) : null
    var cmd = ["omarchy-shell", "claude-pulse", "toggle"]
    if (p && p.x >= 0) cmd = ["omarchy-shell", "claude-pulse", "openAt", String(Math.round(p.x)), String(Math.round(critter.width))]
    pulseToggle.command = cmd
    pulseToggle.running = true
  }

  function focusClaude() {
    if (reopenCard()) { hop(); return }
    if (mood === "sleep") stir()
    else hop()
    if (!pulseToggle.running) openPulse()
  }

  // "Nothing to focus": a dim long enough not to read as a flicker, no
  // motion needed.
  property bool nudged: false
  Timer { id: nudgeTimer; interval: 900; onTriggered: root.nudged = false }
  function nudge() {
    nudged = true
    nudgeTimer.restart()
  }

  // The topmost mouse-taking item under a window point, other than the
  // critter: a widget's own MouseArea, or the bar's slot handler over it.
  function clickableUnder(item, sx, sy) {
    var kids = item ? item.children : []
    for (var i = kids.length - 1; i >= 0; i--) {
      var c = kids[i]
      if (!c || c === critter || !c.visible || c.opacity === 0) continue
      var hit = clickableUnder(c, sx, sy)
      if (hit) return hit
      if (c.enabled === false || String(c).indexOf("MouseArea") < 0) continue
      var q = c.mapFromItem(null, sx, sy)
      if (q.x >= 0 && q.y >= 0 && q.x < c.width && q.y < c.height) return c
    }
    return null
  }

  // Poked while asleep: eyes open for a moment.
  property bool stirring: false
  Timer { id: stirTimer; interval: 1400; onTriggered: root.stirring = false }
  function stir() {
    stirring = true
    stirTimer.restart()
  }

  // Busiest first.
  readonly property var priority: ["waiting", "typing", "running", "reading", "working", "thinking", "done", "idle"]

  function applyProbe(text) {
    var lines = String(text || "").split("\n")
    var isAlive = false
    var best = priority.length - 1
    var wrote = 0
    var subs = {}
    for (var i = 0; i < lines.length && i < 256; i++) {
      var word = lines[i].trim()
      if (word === "alive") { isAlive = true; continue }
      if (word.indexOf("sub ") === 0) {
        var f = word.split(/\s+/)
        if (f.length >= 4 && subPalette[f[2]]) subs[f[1]] = { colour: f[2], mood: f[3] }
        continue
      }
      if (word.indexOf("wrote ") === 0) { wrote = Math.max(wrote, Number(word.slice(6)) || 0); continue }
      var rank = priority.indexOf(word)
      if (rank >= 0 && rank < best) best = rank
    }
    alive = isAlive
    reported = priority[best]
    var now = Date.now() / 1000
    coding = isAlive && (reported === "typing" || (reported === "thinking" && now - wrote < 45))
    syncMinis(isAlive ? subs : {})
  }

  // ---------------------------------------------------------------- moods

  onMoodChanged: {
    var previous = lastMood
    lastMood = mood
    react(previous)
  }

  onReportedChanged: if (reported === "done" && alive && !cardOpen) celebrate()   // kingof9x: no hop while a card asks

  function react(previous) {
    mover.stop()
    brain.stop()
    cancelWarp()
    look = 0
    gaze = coding ? "down" : mood === "thinking" ? "up" : (mood === "reading" || mood === "typing" ? "down" : "mid")
    arms = "down"
    codePhase = "write"
    eatPlan = NaN

    if (mood === "sleep") {
      fadeTrail()
      if (host && Math.abs(critter.x - homeX) > 2) {
        sitting = false
        walkTo(homeX, 55)
      } else {
        settleAsleep()
      }
      return
    }

    sitting = false
    if (previous === "sleep") hop()
    if (!canRoam && goHome()) return
    brain.interval = previous === "sleep" ? 450 : 120
    brain.restart()
  }

  function settleAsleep() {
    if (host) critter.x = homeX
    sitting = true
    look = 0
    gaze = "mid"
    arms = "down"
  }

  function celebrate() {
    if (!motion) return
    arms = "both"
    hopAnim.loops = 2
    hopAnim.restart()
    celebrateEnd.restart()
  }

  Timer { id: celebrateEnd; interval: 700; onTriggered: if (root.mood !== "waiting") root.arms = "down" }

  // The brain: one decision each time the critter finishes what it was doing.
  Timer {
    id: brain
    repeat: false
    onTriggered: root.step()
  }

  function rand(a, b) { return a + Math.random() * (b - a) }
  function clampX(x) { return Math.max(minX, Math.min(maxX, x)) }

  function pause(ms) {
    brain.interval = Math.max(60, ms)
    brain.restart()
  }

  // -1 left of the cluster, 1 right of it.
  function sideOf(x) { return x + critter.width / 2 < (gateL + gateR) / 2 ? -1 : 1 }

  function walkTo(target, speed) {
    target = clampX(target)
    if (hasGate && canRoam) {
      // Never stop over the cluster: snap to the nearer door.
      if (target > leftDoor && target < rightDoor)
        target = target - leftDoor < rightDoor - target ? leftDoor : rightDoor
      target = clampX(target)
      // Crossing it: walk to this side's portal first.
      if (sideOf(critter.x) !== sideOf(target)) {
        routeTarget = target
        routeSpeed = speed
        target = sideOf(critter.x) < 0 ? leftDoor : rightDoor
      }
    }
    var distance = Math.abs(target - critter.x)
    if (distance < 1) { arrive(); return }
    look = target > critter.x ? 1 : -1
    legInterval = speed > 90 ? 65 : (speed > 45 ? 100 : 150)
    mover.to = target
    mover.duration = root.dur(Math.max(120, distance / speed * 1000))
    mover.restart()
  }

  function arrive() {
    legFrame = 0
    if (!isNaN(routeTarget)) { startWarp(); return }
    if (mood === "sleep") { settleAsleep(); return }
    step()
  }

  // ---------------------------------------------------------------- portals

  function startWarp() {
    var dir = routeTarget > critter.x ? 1 : -1
    look = dir
    portalDir = dir
    warpFromX = critter.x
    warpToX = critter.x + dir * 9
    exitToX = dir > 0 ? rightDoor : leftDoor
    exitFromX = exitToX - dir * 9
    warping = true
    warpEntering = true
    warpSeq.restart()
  }

  function finishWarp() {
    warping = false
    var target = routeTarget, speed = routeSpeed
    routeTarget = NaN
    if (isNaN(target)) return
    if (mood === "sleep") { walkTo(homeX, 55); return }
    walkTo(target, speed)
  }

  function cancelWarp() {
    routeTarget = NaN
    if (!warping) return
    warpSeq.stop()
    warping = false
    warp = 0
    portalOpen = 0
    // Never left standing over the cluster.
    if (hasGate && critter.x > leftDoor && critter.x < rightDoor)
      critter.x = critter.x - leftDoor < rightDoor - critter.x ? leftDoor : rightDoor
  }

  SequentialAnimation {
    id: warpSeq
    // Both portals open.
    NumberAnimation { target: root; property: "portalOpen"; from: 0; to: 1; duration: root.dur(180); easing.type: Easing.OutCubic }
    // In it goes, squeezing into the near portal.
    ParallelAnimation {
      NumberAnimation { target: root; property: "warp"; from: 0; to: 1; duration: root.dur(220); easing.type: Easing.OutCubic }
      NumberAnimation { target: critter; property: "x"; from: root.warpFromX; to: root.warpToX; duration: root.dur(220); easing.type: Easing.OutCubic }
    }
    ScriptAction { script: { root.warpEntering = false; critter.x = root.exitFromX } }
    PauseAnimation { duration: root.dur(90) }
    // And out of the far one.
    ParallelAnimation {
      NumberAnimation { target: root; property: "warp"; from: 1; to: 0; duration: root.dur(220); easing.type: Easing.OutCubic }
      NumberAnimation { target: critter; property: "x"; from: root.exitFromX; to: root.exitToX; duration: root.dur(220); easing.type: Easing.OutCubic }
    }
    NumberAnimation { target: root; property: "portalOpen"; to: 0; duration: root.dur(120); easing.type: Easing.OutCubic }
    ScriptAction { script: root.finishWarp() }
  }

  function step() {
    if (mood === "sleep") return
    if (!canRoam) { fidget(); return }
    var x = critter.x
    var r = Math.random()
    sitting = false

    if (coding && mood !== "waiting") { codeStep(); return }

    switch (mood) {
    case "idle":
      gaze = "mid"
      if (mover.running) return
      // Leftover code: go to its end, then eat back along it.
      if (!isNaN(eatPlan)) { var plan = eatPlan; eatPlan = NaN; walkTo(plan, 40); brain.stop(); return }
      if (codeTokens.count > 0 && r < 0.75) {
        var end = lastEnd()
        var b = sideBounds(end - 1)
        var first = end
        for (var k = codeTokens.count - 1; k >= 0; k--) {
          var tk = codeTokens.get(k)
          if (tk.tx < b[0] - 2) break
          first = tk.tx
        }
        var back = Math.max(b[0], first - 3)
        if (x + critter.width * 0.5 < end) { eatPlan = back; walkTo(end + 1, 45) }
        else walkTo(back, 40)
        brain.stop()
        return
      }
      if (r < 0.5) { walkTo(rand(minX, maxX), rand(22, 48)); brain.stop(); return }
      if (r < 0.75) { look = 0; pause(rand(1200, 3500)); return }
      if (r < 0.92) { sitting = true; look = 0; pause(rand(3000, 8000)); return }
      hop(); pause(900); return

    case "thinking":
      gaze = "up"
      if (r < 0.6) { walkTo(x + (Math.random() < 0.5 ? -1 : 1) * rand(10, 32), 16); return }
      look = Math.random() < 0.5 ? -1 : 1
      pause(rand(700, 1600)); return

    case "reading":
      gaze = "down"
      if (r < 0.7) { walkTo(x + (Math.random() < 0.5 ? -1 : 1) * rand(20, 70), 22); return }
      pause(rand(400, 900)); return

    case "typing":
      gaze = "down"
      look = 0
      pause(1500); return

    case "running":
      gaze = "mid"
      var target = rand(minX, maxX)
      if (Math.abs(target - x) < 80) target = x < (minX + maxX) / 2 ? maxX - rand(0, 60) : minX + rand(0, 60)
      if (r < 0.85) { walkTo(target, rand(110, 150)); return }
      hop(); pause(rand(200, 400)); return

    case "working":
      gaze = "mid"
      if (r < 0.75) { walkTo(x + rand(-160, 160), 60); return }
      pause(rand(300, 800)); return

    case "waiting":
      gaze = "mid"
      if (helping) {
        // Run home to its bed and jump and wave there, so it's easy to tap.
        if (mover.running) return
        if (Math.abs(x - homeX) > 2) { walkTo(homeX, 140); return }
        look = 0
        hop()
        pause(rand(550, 800)); return
      }
      look = 0
      hop()
      pause(1400); return
    }
  }

  // kingof9x: not roaming any more: walk back to the bed (no portals, no code).
  // True while it is on its way.
  function goHome() {
    if (!host) return false
    if (Math.abs(critter.x - homeX) <= 2) { critter.x = homeX; return false }
    sitting = false
    walkTo(homeX, 70)
    return true
  }

  // kingof9x: on its bed, not roaming (power-saver): act the mood out in place.
  function fidget() {
    if (mover.running || warping) return
    if (goHome()) return
    var r = Math.random()
    if (coding && mood !== "waiting") { sitting = false; gaze = "down"; look = 0; pause(rand(1500, 3000)); return }
    switch (mood) {
    case "idle":
      gaze = "mid"
      if (r < 0.45) { sitting = false; look = Math.floor(rand(-1, 2)); pause(rand(1500, 4000)); return }
      if (r < 0.85) { sitting = true; look = 0; pause(rand(3000, 8000)); return }
      sitting = false; hop(); pause(1200); return
    case "thinking":
      sitting = false; gaze = "up"
      look = Math.floor(rand(-1, 2)); pause(rand(900, 2000)); return
    case "reading":
      sitting = false; gaze = "down"
      look = r < 0.5 ? -1 : 1; pause(rand(600, 1400)); return
    case "typing":
      sitting = false; gaze = "down"; look = 0; pause(1500); return
    case "running":
      sitting = false; gaze = "mid"
      look = look === 1 ? -1 : 1
      if (r < 0.35) hop()
      pause(rand(350, 700)); return
    case "working":
      sitting = false; gaze = "mid"
      look = Math.floor(rand(-1, 2))
      if (r < 0.2) hop()
      pause(rand(600, 1400)); return
    case "waiting":
      sitting = false; gaze = "mid"; look = 0
      hop()
      pause(helping ? rand(550, 800) : 1400); return
    }
  }

  function hop() {
    if (!motion || hopAnim.running) return
    hopAnim.loops = 1
    hopAnim.restart()
  }

  // ---------------------------------------------------------------- motion

  NumberAnimation {
    id: mover
    target: critter
    property: "x"
    easing.type: Easing.Linear
    onFinished: root.arrive()
  }

  SequentialAnimation {
    id: hopAnim
    NumberAnimation { target: root; property: "hopOffset"; to: -5; duration: root.dur(140); easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "hopOffset"; to: 0; duration: root.dur(170); easing.type: Easing.OutQuad }
  }

  // Legs while walking.
  Timer {
    interval: root.legInterval
    repeat: true
    running: mover.running
    onTriggered: root.legFrame = 1 - root.legFrame
    onRunningChanged: if (!running) root.legFrame = 0
  }

  // Looking around while standing.
  Timer {
    interval: 800
    repeat: true
    running: root.motion && !mover.running && !root.sitting && !root.coding
      && (root.mood === "idle" || root.mood === "thinking" || root.mood === "reading")
    onTriggered: {
      var r = Math.random()
      root.look = r < 0.33 ? -1 : (r < 0.66 ? 0 : 1)
    }
  }

  // Tapping away at the keyboard.
  Timer {
    interval: 95
    repeat: true
    running: root.motion && root.coding && !root.munching && root.mood !== "waiting"
    onTriggered: root.arms = root.arms === "left" ? "right" : "left"
    onRunningChanged: if (!running && root.arms !== "both") root.arms = "down"
  }

  // Munching code, hand to mouth.
  Timer {
    interval: 120
    repeat: true
    running: root.motion && root.munching
    onTriggered: root.arms = root.arms === "left" ? "down" : "left"
    onRunningChanged: if (!running && root.arms !== "both") root.arms = "down"
  }

  // Waving for attention.
  Timer {
    interval: 280
    repeat: true
    running: root.motion && root.mood === "waiting" && !root.munching
    onTriggered: root.arms = root.arms === "right" ? "down" : "right"
    onRunningChanged: if (!running && root.arms !== "both") root.arms = "down"
  }

  // Blinking, every few seconds while awake.
  Timer {
    id: blinker
    repeat: true
    interval: 3500
    running: root.motion && root.alive
    onTriggered: {
      root.blinking = true
      unblink.restart()
      interval = 2200 + Math.random() * 4000
    }
  }
  Timer { id: unblink; interval: 130; onTriggered: root.blinking = false }

  // ---------------------------------------------------------------- geometry

  // The critter is drawn in the bar window's own content item, so it can
  // walk past the slot over the whole bar strip. It only takes a click over
  // empty bar; over a widget the click goes to that widget.
  function attach() {
    var win = root.QsWindow ? root.QsWindow.window : null
    var item = win && win.contentItem ? win.contentItem : null
    if (!item) { attachRetry.restart(); return }
    if (host !== item) {
      critter.parent = item
      trail.parent = item
      minisLayer.parent = item
      helpBubble.parent = item
      portalLeft.parent = item
      portalRight.parent = item
      host = item
    }
    refreshGeometry()
    critter.x = homeX
  }

  Timer { id: attachRetry; interval: 500; onTriggered: root.attach() }

  function refreshGeometry() {
    if (!host || !bed.visible) return
    var p = host.mapFromItem(bed, 0, 0)
    homeX = Math.round(p.x + (bed.width - critter.width) / 2)
    groundY = Math.round(p.y + (bed.height - critter.height) / 2)
    if (vertical) {
      minX = homeX
      maxX = homeX
    } else {
      // It roams between the workspace numbers on the left and its bed on
      // the right, never over either end's widgets.
      var left = leftLimit()
      if (left > homeX + critter.width / 2) {
        // kingof9x: its bed is in the left section itself. Roam the open bar
        // to its right instead, up to where the centre widgets (clock...) start.
        measureGate()
        // gateL is set whenever the centre widgets were found, even when the
        // portals are off (hasGate false).
        var right = gateL > homeX ? gateL : host.width - 2
        minX = homeX
        maxX = Math.max(homeX, Math.round(right - critter.width - 4))
        hasGate = false   // never cross the centre from here
      } else {
        minX = Math.min(left, homeX)
        maxX = Math.max(minX, homeX)
      }
      // Workspaces grew under it: step clear.
      if (critter.x < minX && !mover.running && !warping) {
        if (canRoam && mood !== "sleep") walkTo(minX + 4, 40)
        else critter.x = minX
      }
    }
    if (!(leftLimit() > homeX + critter.width / 2)) measureGate()  // kingof9x: see above
    purgeTrail()
    collectObstacles()
    if (!mover.running && !warping && critter.x > maxX) critter.x = maxX
    if ((mood === "sleep" || !canRoam) && !mover.running && !warping) critter.x = homeX
  }

  // The span of the bar's centre sections (indicators, clock, weather...)
  // on this bar's own window, padded a little.
  // A plugin's bar API only lists its own widgets, so the centre sections are
  // found in the bar window's item tree instead: the bar's CenterSections
  // item is the one with `boxStart` and `besideRight`. Its children are the
  // centerBegin list, the center box and the centerEnd list.
  property Item centerSections: null

  function findItem(item, depth, test) {
    if (!item || depth > 12) return null
    if (test(item)) return item
    var kids = item.children
    for (var i = 0; i < kids.length; i++) {
      var found = findItem(kids[i], depth + 1, test)
      if (found) return found
    }
    return null
  }

  function findCenterSections(item, depth) {
    return findItem(item, depth, function(it) {
      // kingof9x: Omarchy 4.6's CenterSections has no boxStart any more; match
      // it by besideRight + pool + window instead (either shape works).
      return it.besideRight !== undefined && it.active === true
        && (it.boxStart !== undefined || (it.pool !== undefined && it.window !== undefined))
    })
  }

  // The left section (menu and workspace numbers) is off limits too: it
  // roams from just past its right edge. It is the bar's ModuleList whose
  // region is "left".
  property Item leftSection: null

  // kingof9x: every other bar widget's span on this bar window, [x0, x1] in
  // host coordinates, so the help bubble can stay clear of them. Bar widgets
  // (built-in and plugins) all carry `moduleName`; the critter's own bed is left out.
  property var obstacles: []
  function collectObstacles() {
    if (!host || vertical) { obstacles = []; return }
    var out = []
    var mine = []   // the bed and the bar's slot around it
    for (var a = root; a; a = a.parent) mine.push(a)
    function walk(item, depth) {
      if (!item || depth > 14 || !item.visible) return
      if (mine.indexOf(item) < 0 && item.moduleName !== undefined && item.width > 0) {
        var p = host.mapFromItem(item, 0, 0)
        out.push([Math.round(p.x), Math.round(p.x + item.width)])
        return
      }
      var kids = item.children
      for (var i = 0; i < kids.length; i++)
        if (kids[i] !== critter && kids[i] !== trail && kids[i] !== minisLayer && kids[i] !== helpBubble) walk(kids[i], depth + 1)
    }
    walk(host, 0)
    if (JSON.stringify(out) !== JSON.stringify(obstacles)) obstacles = out
  }
  // How many pixels of [a, b] are covered by widgets or fall off the bar.
  function blocked(a, b) {
    var w = host ? host.width : 0
    var cost = Math.max(0, 2 - a) + Math.max(0, b - (w - 2))
    for (var i = 0; i < obstacles.length; i++)
      cost += Math.max(0, Math.min(b, obstacles[i][1]) - Math.max(a, obstacles[i][0]))
    return cost
  }

  function leftLimit() {
    if (!leftSection || !leftSection.visible || leftSection.region !== "left")
      leftSection = findItem(host, 0, function(it) {
        return it.region === "left" && it.keys !== undefined && it.visible && it.width > 0
      })
    if (!leftSection || leftSection.width <= 0) return 2
    return Math.round(host.mapFromItem(leftSection, leftSection.width, 0).x + 6)
  }

  function measureGate() {
    if (!host || vertical) { hasGate = false; return }
    if (!centerSections || !centerSections.visible || centerSections.active !== true)
      centerSections = findCenterSections(host, 0)
    if (!centerSections) { hasGate = false; return }
    var lo = Infinity, hi = -Infinity
    var kids = centerSections.children
    for (var i = 0; i < kids.length; i++) {
      var w = kids[i]
      if (!w || !w.visible || w.width <= 0) continue
      var p = host.mapFromItem(w, 0, 0)
      lo = Math.min(lo, p.x)
      hi = Math.max(hi, p.x + w.width)
    }
    if (lo === Infinity || hi - lo < 4) { hasGate = false; return }
    gateL = Math.round(lo - 2)
    gateR = Math.round(hi + 2)
    // Only worth a portal if there is room to stand on both sides.
    hasGate = leftDoor >= minX && rightDoor <= maxX
  }

  // Widgets around the bed come and go, so its place is checked now and then.
  Timer {
    interval: 1000
    repeat: true
    running: root.host !== null
    onTriggered: root.refreshGeometry()
  }

  Component.onCompleted: Qt.callLater(attach)
  Component.onDestruction: { critter.visible = false; trail.visible = false; minisLayer.visible = false; helpBubble.visible = false; portalLeft.visible = false; portalRight.visible = false }
  onCanRoamChanged: {
    if (canRoam) { if (mood !== "sleep") { brain.interval = 200; brain.restart() } return }
    // Roaming off: walk back to bed, code trail gone; keep fidgeting there.
    mover.stop()
    brain.stop()
    cancelWarp()
    legFrame = 0
    eatPlan = NaN
    fadeTrail()
    if (goHome()) return
    if (mood === "sleep") settleAsleep()
    else { brain.interval = 200; brain.restart() }
  }

  // ---------------------------------------------------------------- the bed

  WidgetButton {
    id: bed
    anchors.fill: parent
    bar: root.bar
    hasVisualContent: true
    labelVisible: false
    // Clickable (focuses Claude Code), but the bed doesn't squash on press.
    pressable: true
    pressFeedbackButtons: Qt.NoButton
    fixedWidth: root.vertical ? -1 : 36
    fixedHeight: root.vertical ? root.barSize : -1
    tooltipText: root.helping ? strings.t("tooltip.help")
      : strings.t("tooltip." + (root.coding && root.mood !== "waiting" ? "coding" : root.mood))
    // Left click focuses Claude Code; right click opens the options menu.
    onPressed: function(button) {
      if (button === Qt.LeftButton) root.focusClaude()
      else if (button === Qt.RightButton) root.toggleMenu()
      else root.hop()
    }
    onWidthChanged: root.refreshGeometry()
    onXChanged: root.refreshGeometry()

    // A little mat.
    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.round((parent.height + 5 * root.rowH) / 2) - 1
      width: 16 * root.colW + 2
      height: 2
      radius: 1
      color: root.bodyColor
      opacity: root.mood === "sleep" ? 0.35 : 0.18
    }
  }

  // ---------------------------------------------------------------- portals
  //
  // Blue on the left of the cluster, orange on the right, the way it should
  // be. Shut and invisible except while it is going through.
  component Portal: Item {
    id: portal
    property color tint: "#5aa9ff"
    property real centerX: 0
    property real centerY: 0
    property real open: 0
    property bool animate: true
    z: 1001
    width: 8
    height: 20
    x: Math.round(centerX - width / 2)
    y: Math.round(centerY - height / 2)
    visible: open > 0
    opacity: open
    transform: Scale {
      origin.x: portal.width / 2
      origin.y: portal.height / 2
      yScale: 0.35 + 0.65 * portal.open
      xScale: 0.6 + 0.4 * portal.open
    }

    // Glow.
    Rectangle {
      anchors.centerIn: parent
      width: parent.width + 6
      height: parent.height + 4
      radius: width / 2
      color: portal.tint
      opacity: 0.18
    }
    // The swirl inside.
    Rectangle {
      id: swirl
      anchors.centerIn: parent
      width: parent.width - 2
      height: parent.height - 2
      radius: width / 2
      color: portal.tint
      SequentialAnimation on opacity {
        running: portal.visible && portal.animate
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: root.dur(160); easing.type: Easing.OutCubic }
        NumberAnimation { to: 0.25; duration: root.dur(160); easing.type: Easing.OutCubic }
      }
    }
    // Rim.
    Rectangle {
      anchors.fill: parent
      radius: width / 2
      color: "transparent"
      border.width: 2
      border.color: Qt.lighter(portal.tint, 1.25)
    }
  }

  Portal {
    id: portalLeft
    tint: "#5aa9ff"
    centerX: root.gateL - 3
    centerY: root.groundY + critter.height / 2
    open: root.portalOpen
    animate: root.motion
  }
  Portal {
    id: portalRight
    tint: "#ff9d3a"
    centerX: root.gateR + 3
    centerY: root.groundY + critter.height / 2
    open: root.portalOpen
    animate: root.motion
  }

  // The code trail, drawn on the bar strip just under the critter.
  Item {
    id: trail
    z: 999

    Repeater {
      model: codeTokens
      delegate: Text {
        id: tok
        property real drop: 0
        x: model.tx
        y: root.codeY + drop
        textFormat: Text.PlainText
        text: model.txt
        color: root.syn[model.k] || root.syn.i
        font.family: "monospace"
        font.pixelSize: 9
        // Dropped out from behind.
        Component.onCompleted: if (root.motion) popIn.start()
        ParallelAnimation {
          id: popIn
          NumberAnimation { target: tok; property: "drop"; from: -5; to: 0; duration: root.dur(180); easing.type: Easing.OutCubic }
          NumberAnimation { target: tok; property: "opacity"; from: 0; to: 1; duration: root.dur(140); easing.type: Easing.OutCubic }
        }
      }
    }

    // Eaten: pulled up into the mouth and gone.
    Repeater {
      model: crumbs
      delegate: Text {
        id: crumb
        x: model.tx
        y: root.codeY
        textFormat: Text.PlainText
        text: model.txt
        color: root.syn[model.k] || root.syn.i
        font.family: "monospace"
        font.pixelSize: 9
        transformOrigin: Item.Right
        Component.onCompleted: gulp.start()
        ParallelAnimation {
          id: gulp
          NumberAnimation { target: crumb; property: "y"; to: root.codeY - 4; duration: root.dur(160); easing.type: Easing.OutCubic }
          NumberAnimation { target: crumb; property: "scale"; to: 0.2; duration: root.dur(160); easing.type: Easing.OutCubic }
          NumberAnimation { target: crumb; property: "opacity"; to: 0; duration: root.dur(160); easing.type: Easing.OutCubic }
        }
      }
    }
  }

  // ---------------------------------------------------------------- little critters
  //
  // The subagents. Same sprite at half size, in their agent's colour. They
  // share the big one's ground, range and portals (they blink through the
  // centre cluster instead of opening the big portals).
  Item {
    id: minisLayer
    z: 998
    visible: root.canRoam

    Repeater {
      model: minis
      delegate: Item {
        id: mini
        readonly property string aid: model.aid
        readonly property string mm: model.mood
        readonly property bool leaving: model.leaving
        readonly property color tint: root.subPalette[model.colour] || root.subPalette.blue
        readonly property bool moving: walker.running
        property int look: 0
        property string gaze: "up"
        property int legFrame: 0
        property bool blink: false
        property real hop: 0
        property real warp: 0
        property real appear: 0
        property real routeTarget: NaN
        property real routeSpeed: 40
        property int legMs: 120

        width: 16
        height: 10
        y: root.groundY + critter.height - height + (legFrame === 1 ? -1 : 0) + hop
        opacity: appear * (1 - 0.85 * warp)
        transform: Scale {
          origin.x: mini.width / 2
          origin.y: mini.height
          xScale: (0.4 + 0.6 * mini.appear) * (1 - 0.8 * mini.warp)
          yScale: (0.4 + 0.6 * mini.appear) * (1 - 0.3 * mini.warp)
        }

        function rnd(a, b) { return a + Math.random() * (b - a) }
        function side(v) { return v + width / 2 < (root.gateL + root.gateR) / 2 ? -1 : 1 }
        function doorFor(s) { return s < 0 ? root.leftDoor + critter.width - width : root.rightDoor }

        function walkTo(target, speed) {
          target = root.clampX(target)
          if (root.hasGate) {
            var lo = doorFor(-1), hi = doorFor(1)
            if (target > lo && target < hi) target = target - lo < hi - target ? lo : hi
            if (side(x) !== side(target)) {
              routeTarget = target
              routeSpeed = speed
              target = doorFor(side(x))
            }
          }
          var d = Math.abs(target - x)
          if (d < 1) { arrive(); return }
          look = target > x ? 1 : -1
          legMs = speed > 90 ? 60 : (speed > 45 ? 90 : 140)
          walker.to = target
          walker.duration = root.dur(Math.max(100, d / speed * 1000))
          walker.restart()
        }

        function arrive() {
          legFrame = 0
          if (!isNaN(routeTarget)) { blinkThrough.restart(); return }
          if (leaving) { goodbye.restart(); return }
          step()
        }

        function wait(ms) { brain.interval = Math.max(60, ms); brain.restart() }

        function step() {
          if (leaving || !root.canRoam || goodbye.running) return
          var r = Math.random()
          var dir = Math.random() < 0.5 ? -1 : 1
          if (mm === "thinking") {
            gaze = "up"
            if (r < 0.55) walkTo(x + dir * rnd(8, 28), 14)
            else { look = Math.floor(rnd(-1, 2)); wait(rnd(600, 1500)) }
          } else if (mm === "reading") {
            gaze = "down"
            if (r < 0.7) walkTo(x + dir * rnd(20, 70), 26)
            else wait(rnd(400, 900))
          } else if (mm === "running") {
            gaze = "mid"
            var t = rnd(root.minX, root.maxX)
            if (Math.abs(t - x) < 70) t = x < (root.minX + root.maxX) / 2 ? root.maxX - rnd(0, 60) : root.minX + rnd(0, 60)
            walkTo(t, rnd(100, 140))
          } else {
            gaze = "mid"
            if (r < 0.8) walkTo(x + rnd(-150, 150), rnd(55, 75))
            else { jump.restart(); wait(rnd(300, 700)) }
          }
        }

        // Back into the big critter, then gone.
        function leave() {
          brain.stop()
          walker.stop()
          if (!blinkThrough.running) headHome()   // else once through
        }

        function headHome() { walkTo(critter.x + (critter.width - width) / 2, 120) }

        onLeavingChanged: if (leaving && !arrival.running) leave()
        onMmChanged: {
          if (leaving || arrival.running || blinkThrough.running) return
          walker.stop()
          routeTarget = NaN
          wait(120)
        }

        Component.onCompleted: {
          x = critter.x + (critter.width - width) / 2
          arrival.start()
        }

        NumberAnimation {
          id: walker
          target: mini
          property: "x"
          easing.type: Easing.Linear
          onFinished: mini.arrive()
        }

        Timer { id: brain; onTriggered: mini.step() }

        // Pops out of the big one.
        SequentialAnimation {
          id: arrival
          ParallelAnimation {
            NumberAnimation { target: mini; property: "appear"; to: 1; duration: root.dur(220); easing.type: Easing.OutCubic }
            NumberAnimation { target: mini; property: "hop"; to: -6; duration: root.dur(160); easing.type: Easing.OutCubic }
          }
          NumberAnimation { target: mini; property: "hop"; to: 0; duration: root.dur(160); easing.type: Easing.OutQuad }
          ScriptAction { script: mini.leaving ? mini.leave() : mini.step() }
        }

        SequentialAnimation {
          id: jump
          NumberAnimation { target: mini; property: "hop"; to: -4; duration: root.dur(120); easing.type: Easing.OutCubic }
          NumberAnimation { target: mini; property: "hop"; to: 0; duration: root.dur(150); easing.type: Easing.OutQuad }
        }

        // Through the centre cluster in a blink.
        SequentialAnimation {
          id: blinkThrough
          NumberAnimation { target: mini; property: "warp"; to: 1; duration: root.dur(180); easing.type: Easing.OutCubic }
          ScriptAction { script: mini.x = mini.doorFor(mini.side(mini.routeTarget)) }
          NumberAnimation { target: mini; property: "warp"; to: 0; duration: root.dur(180); easing.type: Easing.OutCubic }
          ScriptAction {
            script: {
              var t = mini.routeTarget
              mini.routeTarget = NaN
              if (mini.leaving) mini.headHome()
              else mini.walkTo(t, mini.routeSpeed)
            }
          }
        }

        SequentialAnimation {
          id: goodbye
          NumberAnimation { target: mini; property: "hop"; to: -3; duration: root.dur(110); easing.type: Easing.OutCubic }
          ParallelAnimation {
            NumberAnimation { target: mini; property: "hop"; to: 0; duration: root.dur(160); easing.type: Easing.OutQuad }
            NumberAnimation { target: mini; property: "appear"; to: 0; duration: root.dur(200); easing.type: Easing.OutCubic }
          }
          ScriptAction { script: Qt.callLater(root.dropMini, mini.aid) }
        }

        Timer {
          interval: mini.legMs
          repeat: true
          running: walker.running
          onTriggered: mini.legFrame = 1 - mini.legFrame
          onRunningChanged: if (!running) mini.legFrame = 0
        }

        // Looking around while it stands and thinks.
        Timer {
          interval: 700
          repeat: true
          running: root.motion && !walker.running && mini.mm === "thinking" && !mini.leaving
          onTriggered: mini.look = Math.floor(mini.rnd(-1, 2))
        }

        Timer {
          interval: 3000 + Math.random() * 3000
          repeat: true
          running: root.motion
          onTriggered: { mini.blink = true; unblinkMini.restart() }
        }
        Timer { id: unblinkMini; interval: 120; onTriggered: mini.blink = false }

        Canvas {
          id: miniSprite
          width: 16
          height: 10
          antialiasing: false
          readonly property bool pumping: mini.moving && mini.mm !== "thinking" && mini.mm !== "reading"
          readonly property string pose: [mini.look, mini.gaze, mini.legFrame, mini.blink, pumping, mini.tint].join(",")
          onPoseChanged: requestPaint()

          onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.fillStyle = mini.tint
            function cells(c, r, n) { ctx.fillRect(c, r * 2, n, 2) }
            cells(2, 0, 12)
            cells(2, 1, 12)
            cells(2, 2, 12)
            cells(2, 3, 12)
            // Arms swing while it runs.
            var up = pumping ? mini.legFrame : -1
            cells(0, up === 0 ? 1 : 2, 2)
            cells(14, up === 1 ? 1 : 2, 2)
            var legs = mini.legFrame === 0 ? [3, 5, 10, 12] : [4, 6, 9, 11]
            for (var i = 0; i < legs.length; i++) cells(legs[i], 4, 1)
            var eyes = [4 + mini.look, 11 + mini.look]
            for (var j = 0; j < eyes.length; j++) {
              if (mini.blink) continue
              if (mini.gaze === "up") ctx.clearRect(eyes[j], 2, 1, 1)
              else if (mini.gaze === "down") ctx.clearRect(eyes[j], 3, 1, 1)
              else ctx.clearRect(eyes[j], 2, 1, 2)
            }
          }
        }

        // Its own little spinner while it thinks.
        Text {
          id: miniSpin
          property int frame: 0
          readonly property var glyphs: ["·", "✢", "✶", "✻", "✽", "✻", "✶", "✢"]
          visible: mini.mm === "thinking" && !mini.leaving
          textFormat: Text.PlainText
          text: glyphs[frame % glyphs.length]
          color: mini.tint
          font.pixelSize: 7
          font.bold: true
          x: mini.look > 0 ? -6 : mini.width
          y: -5
          Timer {
            interval: 130
            repeat: true
            running: miniSpin.visible && root.motion
            onTriggered: miniSpin.frame = (miniSpin.frame + 1) % miniSpin.glyphs.length
          }
        }
      }
    }
  }

  // kingof9x: comic speech bubble in help mode, drawn on the bar over the other
  // widgets (like the critter, in the bar window's content item; attach() moves
  // it there). It sits to the critter's right with its tail pointing at him,
  // follows him as he walks, and flips to his left where there's no room.
  Item {
    id: helpBubble
    z: 1001
    // kingof9x (2026-12-11, a Claude Code session, asked by kingof9x): the bubble
    // shows whenever Claude needs you, not only while a hidden card waits in the
    // line: also for a permission prompt or a question in the terminal. It stays
    // away while a question card is open on screen (you already see it).
    readonly property bool needsYou: root.helping || (root.alive && root.mood === "waiting" && !root.cardOpen)
    readonly property bool shown: needsYou && !!root.host
    // A new first-person line each time the bubble comes up, and every 25 s while
    // it stays up. The lines are the keys bubble.help.1, bubble.help.2, ... in i18n.
    property int line: 1
    readonly property int lines: {
      var n = 0
      while (n < 60 && strings.t("bubble.help." + (n + 1), "") !== "") n++
      return n
    }
    function nextLine() {
      if (lines < 2) { line = 1; return }
      var pick = line
      while (pick === line) pick = 1 + Math.floor(Math.random() * lines)
      line = pick
    }
    onShownChanged: if (shown) nextLine()
    Timer { interval: 25000; repeat: true; running: helpBubble.shown; onTriggered: helpBubble.nextLine() }
    readonly property real tailW: 6
    readonly property real gap: 3
    // Right of the critter (clear of its "!") unless that side is more covered
    // by other widgets or runs off the bar; re-chosen as it walks.
    readonly property real rightX: critter.x + critter.width + 8
    readonly property real leftX: critter.x - gap - width
    readonly property bool onLeft: root.obstacles, root.blocked(leftX, leftX + width) < root.blocked(rightX, rightX + width)
    width: bubbleBody.width + tailW
    height: bubbleBody.height
    x: onLeft ? leftX : rightX
    y: Math.round(root.groundY + critter.height / 2 - height / 2)
    visible: opacity > 0
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.95
    transformOrigin: onLeft ? Item.Right : Item.Left
    Behavior on opacity { NumberAnimation { duration: helpBubble.shown ? 180 : 120; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

    readonly property color ink: root.bar ? root.bar.urgent : Commons.Color.urgent
    readonly property color paper: Commons.Color.foreground

    // The tail: a small triangle from the body's edge to the critter.
    Canvas {
      id: bubbleTail
      width: helpBubble.tailW + 2
      height: 10
      x: helpBubble.onLeft ? bubbleBody.width - 1 : 0
      y: helpBubble.height / 2 - height / 2
      readonly property string key: [helpBubble.onLeft, helpBubble.ink, helpBubble.paper].join(",")
      onKeyChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var w = width, h = height, left = !helpBubble.onLeft
        ctx.beginPath()
        if (left) { ctx.moveTo(w, 1); ctx.lineTo(0, h / 2); ctx.lineTo(w, h - 1) }
        else { ctx.moveTo(0, 1); ctx.lineTo(w, h / 2); ctx.lineTo(0, h - 1) }
        ctx.closePath()
        ctx.fillStyle = helpBubble.paper
        ctx.fill()
        ctx.lineWidth = 1.5
        ctx.strokeStyle = helpBubble.ink
        ctx.beginPath()
        if (left) { ctx.moveTo(w, 1); ctx.lineTo(0, h / 2); ctx.lineTo(w, h - 1) }
        else { ctx.moveTo(0, 1); ctx.lineTo(w, h / 2); ctx.lineTo(0, h - 1) }
        ctx.stroke()
      }
    }

    Rectangle {
      id: bubbleBody
      x: helpBubble.onLeft ? 0 : helpBubble.tailW
      width: helpText.implicitWidth + 12 + (countBadge.visible ? countBadge.width + 4 : 0)
      height: Math.min(helpText.implicitHeight + 4, Math.max(14, root.barSize - 4))
      radius: height / 2
      color: helpBubble.paper
      border.width: 1.5
      border.color: helpBubble.ink
      Text {
        id: helpText
        anchors.verticalCenter: parent.verticalCenter
        x: 6
        textFormat: Text.PlainText
        text: helpBubble.lines > 0 ? strings.t("bubble.help." + helpBubble.line) : strings.t("bubble.help")
        color: Commons.Color.background
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }
      // How many questions are waiting: tap for the oldest.
      Rectangle {
        id: countBadge
        visible: root.waitingCount > 0
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: 3
        height: Math.max(10, parent.height - 4)
        width: Math.max(height, countText.implicitWidth + 6)
        radius: height / 2
        color: helpBubble.ink
        Text {
          id: countText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(root.waitingCount)
          color: Commons.Color.background
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }
    }
    // Covers the tail seam so body and tail read as one outline.
    Rectangle {
      x: helpBubble.onLeft ? bubbleBody.width - 2 : helpBubble.tailW - 1
      y: helpBubble.height / 2 - 3.5
      width: 3; height: 7
      color: helpBubble.paper
    }
    MouseArea {
      anchors.fill: parent
      enabled: helpBubble.shown
      cursorShape: Qt.PointingHandCursor
      // kingof9x: a waiting card opens; with none (a prompt in the terminal), go to
      // that terminal.
      onClicked: { if (!root.reopenCard()) focuser.running = true }
    }
  }

  // ---------------------------------------------------------------- critter

  Item {
    id: critter
    z: 1000
    width: sprite.width
    height: sprite.height
    // kingof9x: a soft drop shadow, so it reads as walking above the bar's widgets.
    layer.enabled: true
    layer.effect: MultiEffect {
      shadowEnabled: true
      shadowColor: "#000000"
      shadowOpacity: 0.85
      shadowBlur: 0.45
      shadowHorizontalOffset: 1.5
      shadowVerticalOffset: 2
      autoPaddingEnabled: true
    }
    y: root.groundY + (root.legFrame === 1 ? -1 : 0) + root.hopOffset
    opacity: (1 - 0.85 * root.warp) * (root.nudged ? 0.35 : 1)
    // Squeezed toward the portal it is going into or coming out of.
    transform: Scale {
      origin.x: (root.warpEntering === (root.portalDir > 0)) ? critter.width : 0
      origin.y: critter.height / 2
      xScale: 1 - 0.85 * root.warp
      yScale: 1 - 0.3 * root.warp
    }

    // Clicking the critter itself focuses Claude Code too, but only over
    // empty bar: over another widget the press is passed on to that widget.
    MouseArea {
      anchors.fill: parent
      anchors.margins: -3
      cursorShape: Qt.PointingHandCursor
      onPressed: function(mouse) {
        var p = mapToItem(null, mouse.x, mouse.y)
        var under = root.clickableUnder(critter.parent, p.x, p.y)
        mouse.accepted = !under
      }
      onClicked: root.focusClaude()
    }

    Canvas {
      id: sprite
      width: 16 * root.colW
      height: 5 * root.rowH
      antialiasing: false

      readonly property string pose: [root.look, root.gaze, root.arms, root.sitting, root.blinking,
        root.legFrame, root.mood === "sleep", root.stirring, root.bodyColor].join(",")
      onPoseChanged: requestPaint()

      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = root.bodyColor
        var w = root.colW, h = root.rowH
        var down = root.sitting ? 1 : 0
        function cells(c, r, n) { ctx.fillRect(c * w, (r + down) * h, n * w, h) }

        cells(2, 0, 12)   // head
        cells(2, 1, 12)   // eye row
        cells(2, 2, 12)   // chest
        cells(2, 3, 12)   // belly

        // Arms: out to the sides, or raised a row.
        var left = root.arms === "left" || root.arms === "both"
        var right = root.arms === "right" || root.arms === "both"
        cells(0, left ? 1 : 2, 2)
        cells(14, right ? 1 : 2, 2)

        if (!root.sitting) {
          var legs = root.legFrame === 0 ? [3, 5, 10, 12] : [4, 6, 9, 11]
          for (var i = 0; i < legs.length; i++) cells(legs[i], 4, 1)
        }

        // Eyes are holes in the body: full when looking ahead, the top or
        // bottom two pixels when looking up or down, a slit when shut.
        var shut = root.blinking || (root.mood === "sleep" && !root.stirring)
        var eyes = [4 + root.look, 11 + root.look]
        for (var j = 0; j < eyes.length; j++) {
          var ex = eyes[j] * w, ey = (1 + down) * h
          if (shut) ctx.clearRect(ex, ey + h - 1, w, 1)
          else if (root.gaze === "up") ctx.clearRect(ex, ey, w, h - 1)
          else if (root.gaze === "down") ctx.clearRect(ex, ey + 1, w, h - 1)
          else ctx.clearRect(ex, ey, w, h)
        }
      }
    }

    // Side of the head the bubbles go: trailing behind when it walks.
    readonly property real bubbleX: root.look > 0 ? -9 : width + 1

    // Claude Code's own spinner, turning while it works.
    Text {
      id: spinner
      property int frame: 0
      // No ✳: the bar font has none, and the fallback is a green emoji.
      readonly property var glyphs: ["·", "✢", "✶", "✻", "✽", "✻", "✶", "✢"]
      visible: root.busy
      textFormat: Text.PlainText
      text: glyphs[frame % glyphs.length]
      color: root.bodyColor
      font.pixelSize: 9
      font.bold: true
      x: critter.bubbleX
      y: -4 + (root.sitting ? root.rowH : 0)

      Timer {
        interval: 120
        repeat: true
        running: spinner.visible && root.motion
        onTriggered: spinner.frame = (spinner.frame + 1) % spinner.glyphs.length
      }
    }

    // "!" while a prompt waits on you.
    Text {
      id: bang
      visible: root.mood === "waiting"
      textFormat: Text.PlainText
      text: "!"
      color: root.bar ? root.bar.urgent : Commons.Color.urgent
      font.pixelSize: 11
      font.bold: true
      x: critter.width + 1
      y: -5
      SequentialAnimation on opacity {
        running: bang.visible && root.motion
        loops: Animation.Infinite
        NumberAnimation { to: 0.35; duration: root.dur(350); easing.type: Easing.OutCubic }
        NumberAnimation { to: 1; duration: root.dur(350); easing.type: Easing.OutCubic }
      }
    }

    // Snoring.
    Text {
      id: zee
      visible: root.mood === "sleep" && root.motion && !mover.running && !root.stirring
      textFormat: Text.PlainText
      text: "z"
      color: root.bar ? root.bar.barForeground : Commons.Color.foreground
      font.pixelSize: 8
      font.bold: true
      x: critter.width - 3
      opacity: 0

      SequentialAnimation {
        running: zee.visible
        loops: Animation.Infinite
        PropertyAction { target: zee; property: "y"; value: 2 }
        PropertyAction { target: zee; property: "opacity"; value: 0 }
        ParallelAnimation {
          NumberAnimation { target: zee; property: "y"; to: -6; duration: root.dur(1400); easing.type: Easing.OutCubic }
          SequentialAnimation {
            NumberAnimation { target: zee; property: "opacity"; to: 0.9; duration: root.dur(300); easing.type: Easing.OutCubic }
            NumberAnimation { target: zee; property: "opacity"; to: 0; duration: root.dur(1100); easing.type: Easing.OutCubic }
          }
        }
        PauseAnimation { duration: root.dur(1200) }
      }
    }
  }
}
