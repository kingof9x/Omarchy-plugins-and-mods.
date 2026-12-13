// Antigravity Pulse: colours and formatting.
// 2026-12-11, Claude Code session, asked by kingof9x: made after Claude Pulse
// (io.github.iammhador.claude-pulse), with its "theme" mode built the same way
// from the theme's accent.

// Antigravity's own look: Google's four colours on the gauge, blue as the accent.
var ANTIGRAVITY = { green: "#34a853", yellow: "#fbbc04", orange: "#fa7b17", red: "#ea4335", accent: "#4285f4" }

function rgb(h) {
  var s = String(h || "#000000").replace("#", "")
  if (s.length === 3) s = s[0] + s[0] + s[1] + s[1] + s[2] + s[2]
  return [parseInt(s.substr(0, 2), 16), parseInt(s.substr(2, 2), 16), parseInt(s.substr(4, 2), 16)]
}

function hex(c) {
  function h(v) { var n = Math.max(0, Math.min(255, Math.round(v))); return (n < 16 ? "0" : "") + n.toString(16) }
  return "#" + h(c[0]) + h(c[1]) + h(c[2])
}

function mix(a, b, t) {
  var x = rgb(a), y = rgb(b)
  return hex([x[0] + (y[0] - x[0]) * t, x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t])
}

// Theme mode, as in Claude Pulse: "good" is the accent, warnings warm toward red.
function themePalette(accent, red) {
  return { green: accent, yellow: mix(accent, red, 0.15), orange: mix(accent, red, 0.5), red: red, accent: accent }
}

function palette(scheme, accent, red) {
  return scheme === "theme" ? themePalette(accent, red || ANTIGRAVITY.red) : ANTIGRAVITY
}

// A thermometer: green at 0, yellow at 50, orange at 75, red from 90.
function gaugeColor(pct, pal) {
  var p = Math.max(0, Math.min(100, Number(pct) || 0))
  var stops = [[0, pal.green], [50, pal.yellow], [75, pal.orange], [90, pal.red], [100, pal.red]]
  for (var i = 1; i < stops.length; i++) {
    if (p <= stops[i][0]) {
      var a = stops[i - 1], b = stops[i]
      return mix(a[1], b[1], (p - a[0]) / Math.max(1, b[0] - a[0]))
    }
  }
  return pal.red
}

// The model family closest to its limit.
function busiest(groups) {
  var best = null
  for (var i = 0; i < (groups || []).length; i++)
    if (!best || groups[i].usedPct > best.usedPct) best = groups[i]
  return best
}

function untilText(iso, nowSec) {
  var t = Date.parse(iso || "") / 1000
  if (!isFinite(t)) return ""
  var s = Math.max(0, Math.round(t - nowSec))
  if (s < 60) return "resets now"
  var d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
  return "resets in " + (d > 0 ? d + "d " + h + "h" : h > 0 ? h + "h " + m + "m" : m + "m")
}

function agoText(sec, nowSec) {
  if (!sec) return ""
  var s = Math.max(0, Math.round(nowSec - sec))
  if (s < 60) return "just now"
  if (s < 3600) return Math.floor(s / 60) + "m ago"
  if (s < 86400) return Math.floor(s / 3600) + "h ago"
  return Math.floor(s / 86400) + "d ago"
}

function agoIso(iso, nowSec) {
  var t = Date.parse(String(iso || "").replace(" ", "T"))
  return isFinite(t) ? agoText(t / 1000, nowSec) : ""
}

function credits(n, monthly) {
  if (n === undefined || n === null) return ""
  return monthly ? n + " of " + monthly : String(n)
}
