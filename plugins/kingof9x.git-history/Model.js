.pragma library
// Parsing for `git log --format=%x1e%H%x1f%ct%x1f%s%x1f%b%x1d --name-only`.
// Fields are untrusted text: shown as plain text only, capped in size.

var MAX_COMMITS = 40
var MAX_FILES = 30

function isSha(s) { return /^[0-9a-f]{40}$/.test(String(s)) }

function parseLog(text) {
  var out = []
  var records = String(text || "").split("\x1e")
  for (var i = 0; i < records.length && out.length < MAX_COMMITS; i++) {
    var rec = records[i]
    if (rec.trim() === "") continue
    var end = rec.indexOf("\x1d")
    var head = end >= 0 ? rec.slice(0, end) : rec
    var tail = end >= 0 ? rec.slice(end + 1) : ""
    var f = head.split("\x1f")
    if (f.length < 4 || !isSha(f[0])) continue
    var files = tail.split("\n").map(function(l) { return l.trim() }).filter(function(l) { return l !== "" })
    var body = String(f[3] || "")
    var m = body.match(/This reverts commit ([0-9a-f]{40})/)
    out.push({
      sha: f[0],
      short: f[0].slice(0, 7),
      time: parseInt(f[1], 10) || 0,
      subject: String(f[2] || "").slice(0, 200),
      files: files.slice(0, MAX_FILES),
      fileCount: files.length,
      reverts: m ? m[1] : ""
    })
  }
  // Mark commits a later commit reverted.
  var undone = {}
  for (var j = 0; j < out.length; j++) if (out[j].reverts) undone[out[j].reverts] = true
  for (var k = 0; k < out.length; k++) out[k].undone = !!undone[out[k].sha]
  return out
}

function countLines(text) {
  return String(text || "").split("\n").filter(function(l) { return l.trim() !== "" }).length
}

function ago(seconds, now) {
  var d = Math.max(0, Math.round((now - seconds * 1000) / 1000))
  if (d < 60) return "just now"
  if (d < 3600) return Math.floor(d / 60) + " min ago"
  if (d < 86400) return Math.floor(d / 3600) + " h ago"
  if (d < 86400 * 7) return Math.floor(d / 86400) + " d ago"
  var t = new Date(seconds * 1000)
  return t.toISOString().slice(0, 10)
}

// What an undo of these /etc files may need afterwards.
function etcFollowUp(files) {
  var notes = []
  var boot = files.some(function(f) { return /^(kernel\/cmdline|cmdline\.d\/|mkinitcpio\.conf)/.test(f) })
  var units = files.some(function(f) { return /^systemd\//.test(f) })
  var fstab = files.indexOf("fstab") >= 0
  if (boot) notes.push("Boot files changed: run omarchy-boot-rebuild, then reboot.")
  if (units) notes.push("Service files changed: run sudo systemctl daemon-reload (and restart or disable the service).")
  if (fstab) notes.push("fstab changed: check it with sudo findmnt --verify before rebooting.")
  return notes
}

// ------------------------------------------------------------- Packages tab
// Parses packages.sh output: kind, name, version, epoch, source, extra (tabs).
// Text is untrusted (package names, file names): plain text only, capped.
var PKG_KINDS = ["log", "repo", "aur", "appimage", "snap", "flatpak", "binary"]
var MAX_PER_KIND = 2000

function parsePackages(text) {
  var out = {}
  for (var k = 0; k < PKG_KINDS.length; k++) out[PKG_KINDS[k]] = []
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var f = lines[i].split("\t")
    if (f.length < 5 || !out.hasOwnProperty(f[0])) continue
    var list = out[f[0]]
    if (list.length >= MAX_PER_KIND) continue
    list.push({
      kind: f[0],
      name: String(f[1]).slice(0, 120),
      version: String(f[2]).slice(0, 80),
      time: parseInt(f[3], 10) || 0,
      source: String(f[4]).slice(0, 240),
      extra: String(f[5] || "").slice(0, 240)
    })
  }
  // Newest first everywhere; the pacman log arrives oldest first.
  for (var j = 0; j < PKG_KINDS.length; j++) out[PKG_KINDS[j]].sort(function(a, b) { return b.time - a.time })
  // Snap and Flatpak share one view.
  out.sandboxed = out.snap.concat(out.flatpak)
  return out
}

function pkgCaption(p, now) {
  var when = p.time > 0 ? ago(p.time, now) : ""
  switch (p.kind) {
  case "log":
    return p.version + " · " + p.extra + (when ? " · " + when : "")
  case "repo":
  case "aur":
    return p.version + " · " + p.source + (p.extra === "1" ? "" : " · dependency") + (when ? " · installed " + when : "")
  case "appimage":
  case "binary":
    return p.version + " · " + p.source + (p.extra ? " → " + p.extra : "") + (when ? " · " + when : "")
  default:
    return p.version + " · " + p.source
  }
}

// ------------------------------------------------- uncommitted changes, diffs
// `git -c core.quotePath=false status --porcelain -uall`: "XY path", or "XY old -> new".
var MAX_CHANGED = 50
function parseStatus(text) {
  var out = []
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var l = lines[i]
    if (l.length < 4) continue
    var xy = l.slice(0, 2)
    var path = l.slice(3)
    var arrow = path.indexOf(" -> ")
    if (arrow >= 0) path = path.slice(arrow + 4)
    if (path.length > 1 && path[0] === '"' && path[path.length - 1] === '"') path = path.slice(1, -1)
    var code = xy.trim()
    var label = code === "??" ? "new" : code.indexOf("D") >= 0 ? "deleted"
      : code.indexOf("R") >= 0 ? "renamed" : code.indexOf("A") >= 0 ? "added" : "changed"
    out.push({ code: xy, label: label, path: path.slice(0, 400), untracked: code === "??" })
  }
  return out
}

// The diff text, as lines tagged for colour. Capped: the terminal shows the rest.
var MAX_DIFF_LINES = 400
function parseDiff(text) {
  var all = String(text || "").replace(/\n$/, "").split("\n")
  var out = []
  for (var i = 0; i < all.length && out.length < MAX_DIFF_LINES; i++) {
    var l = all[i]
    var kind = /^(diff |index |--- |\+\+\+ |new file|deleted file|similarity|rename |old mode|new mode)/.test(l) ? "meta"
      : l[0] === "@" ? "hunk" : l[0] === "+" ? "add" : l[0] === "-" ? "del" : "ctx"
    out.push({ text: l.slice(0, 300).replace(/\t/g, "    "), kind: kind })
  }
  return { lines: out, total: all.length }
}

// ---------------------------------------------------------------- Tasks tab
// 2026-12-10: A Claude Code session added this part. kingof9x asked for it.
// Why: the Tasks tab shows one record per Claude task (from `tasks list --json`,
// ~/.agents/bin/tasks), its parts, and the log of every undo and redo.
var TAG_RE = /^\d{4}-\d{2}-\d{2}-[a-z0-9][a-z0-9-]{1,60}$/
function isTag(t) { return TAG_RE.test(String(t || "")) }

function s(v, n) { return String(v === undefined || v === null ? "" : v).slice(0, n || 300) }

// The JSON is our own, but it is read as untrusted: sizes are capped and every
// field is turned into a short plain string.
function parseTasks(text) {
  var d
  try { d = JSON.parse(String(text || "{}")) } catch (e) { return { tasks: [], snapshots: [] } }
  var tasks = (d.tasks || []).slice(0, 200).filter(function(t) { return isTag(t.tag) }).map(function(t) {
    return {
      tag: t.tag, title: s(t.title, 200), why: s(t.why, 400), status: s(t.status, 20),
      created: s(t.created, 40), askedBy: s(t.asked_by, 60),
      snapshot: t.snapshot ? { number: Number(t.snapshot.number) || 0, note: s(t.snapshot.note, 80) } : null,
      items: (t.items || []).slice(0, 100).map(function(i) { return { id: s(i.id, 40), state: s(i.state, 20), label: itemLabel(i) } }),
      log: (t.log || []).slice(-30).reverse().map(function(e) {
        return {
          time: s(e.time, 40), action: s(e.action, 20), route: s(e.route, 60), note: s(e.note, 300),
          items: (e.items || []).slice(0, 100).map(function(r) {
            return { id: s(r.id, 40), status: s(r.status, 20), reason: s(r.reason, 300), redo: s(r.redo, 300) }
          })
        }
      })
    }
  })
  var snaps = (d.snapshots || []).slice(-10).reverse().map(function(x) {
    return { number: Number(x.number) || 0, note: s(x.note, 80), time: s(x.time, 40), task: s(x.task, 80) }
  })
  return { tasks: tasks, snapshots: snaps }
}

function itemLabel(i) {
  switch (i.kind) {
  case "commit": return "git " + s(i.repo, 80).replace(/^\/home\/[^/]+/, "~") + " " + s(i.sha, 7) + "  " + s(i.subject, 160)
  case "package": return "package " + s(i.name, 80)
  case "service": return "service " + s(i.unit, 80) + " (" + s(i.scope, 10) + ")"
  case "file": return "file " + s(i.path, 200)
  case "custom": return s(i.desc, 200)
  default: return "note: " + s(i.desc, 200)
  }
}

function shortTime(iso) { return s(iso, 16).replace("T", " ") }

// 2026-12-10, Claude Code session, asked by kingof9x: the GitHub tab. It reads the output of
// publish-repo.py (one record per line, fields split by TAB). The text comes from a script that
// reads files on disk, so every field is cut to size and shown as plain text only.
var PR_RE = /^https:\/\/github\.com\/kingof9x\/[A-Za-z0-9._-]+\/pull\/\d+$/
function isPrUrl(u) { return PR_RE.test(String(u || "")) }
var MAX_PUBLISH_ITEMS = 200
function parsePublish(text) {
  var r = { base: "", branch: "", last: 0, items: [], blocks: [], warns: [], error: "", pr: "", nothing: "",
            itemCount: 0, fileCount: 0, newCount: 0 }
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length && i < 5000; i++) {
    var f = lines[i].split("\t")
    switch (f[0]) {
    case "BASE": r.base = isPrUrl(f[1]) ? f[1] : "main"; r.branch = s(f[2], 80); break
    case "LAST": r.last = parseInt(f[1], 10) || 0; break
    case "ITEM":
      if (r.items.length < MAX_PUBLISH_ITEMS)
        r.items.push({ status: f[1] === "new" ? "new" : "changed", dest: s(f[2], 200), count: parseInt(f[3], 10) || 0, files: [] })
      break
    case "FILE":
      if (r.items.length && r.items[r.items.length - 1].files.length < 40)
        r.items[r.items.length - 1].files.push({ status: s(f[1], 2), path: s(f[2], 300) })
      break
    case "BLOCK": if (r.blocks.length < 100) r.blocks.push({ where: s(f[1], 300), why: s(f[2], 120) }); break
    case "WARN": if (r.warns.length < 50) r.warns.push(s(f[1], 300)); break
    case "ERR": r.error = s(f[1], 300); break
    case "PR": if (isPrUrl(f[1])) r.pr = f[1]; break
    case "NOTHING": r.nothing = s(f[1], 200); break
    case "SUMMARY":
      r.itemCount = parseInt(f[1], 10) || 0; r.fileCount = parseInt(f[2], 10) || 0; r.newCount = parseInt(f[3], 10) || 0
      break
    }
  }
  return r
}
function fileStatusWord(st) { return st === "A" ? "new" : st === "D" ? "removed" : "changed" }

// 2026-12-10, Claude Code session, asked by kingof9x: the output of `change-ledger.py status`.
// Sorts each repo's uncommitted files into claude / system / left / mine. Paths are shown as
// plain text and passed to git as arguments only, never through a shell.
// "dismissed" added 2026-12-19 (asked by kingof9x): files hidden from the notice until they change.
var LEDGER_GROUPS = ["claude", "system", "left", "mine", "dismissed"]
function parseLedger(text) {
  var r = { busy: [], repos: {}, unseen: 0, ok: false }
  var d
  try { d = JSON.parse(String(text || "")) } catch (e) { return r }
  if (!d || typeof d !== "object") return r
  r.ok = true
  r.unseen = Math.max(0, Math.min(999, parseInt(d.unseen, 10) || 0))
  var b = Array.isArray(d.busy) ? d.busy : []
  for (var i = 0; i < b.length && i < 20; i++) r.busy.push({ session: s(b[i].session, 8), since: parseInt(b[i].since, 10) || 0 })
  var repos = d.repos && typeof d.repos === "object" ? d.repos : {}
  for (var key in repos) {
    if (!/^[a-z]{1,20}$/.test(key)) continue
    var g = {}
    for (var j = 0; j < LEDGER_GROUPS.length; j++) {
      var name = LEDGER_GROUPS[j]
      var list = Array.isArray(repos[key][name]) ? repos[key][name] : []
      g[name] = list.slice(0, 500).map(function(p) { return s(p, 400) })
    }
    r.repos[key] = g
  }
  return r
}
