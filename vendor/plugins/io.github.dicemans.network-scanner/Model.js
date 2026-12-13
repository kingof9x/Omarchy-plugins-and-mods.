// Pure helpers for the network scanner panel: parsing the helper's TSV,
// ordering and wording the device list, and turning tool vocabulary into
// words. Kept free of QML types so the panel stays a thin renderer.

var SCAN_FIELDS = 8
var NETWORK_FIELDS = 4
var DEPS_FIELDS = 2

var MAX_INPUT = 262144   // characters accepted from one helper run
var MAX_ROWS = 256       // devices kept
var MAX_FIELD = 256      // characters kept per field
var MAX_DIAG = 400       // characters of diagnostic text kept

// Neutralize markup as well as bound length: network-supplied strings (mDNS
// names above all) flow to Qt Text items and the bar tooltip and must never
// be interpreted as rich text or a resource reference.
function stripMarkup(value) {
  return String(value === undefined || value === null ? "" : value).replace(/[<>&]/g, "")
}

function clip(value) {
  return stripMarkup(value).slice(0, MAX_FIELD)
}

function clipDiag(value) {
  return stripMarkup(value).trim().slice(0, MAX_DIAG)
}

var GLYPH = {
  network: "󰛳",
  scan: "󰍉",
  refresh: "󰑓",
  copy: "󰆏",
  expand: "󰅀",
  collapse: "󰅃",
  router: "󰑩",
  self: "󰇅",
  alert: "󰀦",
  fix: "󰐊"
}

function ipKey(ip) {
  var parts = String(ip || "").split(".")
  if (parts.length !== 4) return 0xFFFFFFFF
  var n = 0
  for (var i = 0; i < 4; i++) {
    var octet = parseInt(parts[i], 10)
    n = n * 256 + (isNaN(octet) ? 0 : octet)
  }
  return n
}

// One line per device:
//   ip \t latency-ms \t mac \t mdns \t rdns \t vendor \t self \t gateway
// Latency empty means "answered ARP but not ping". Anything shorter than the
// full field count is a truncated read and is dropped rather than guessed at.
function parseScan(raw) {
  var rows = []
  var lines = String(raw || "").slice(0, MAX_INPUT).split("\n")
  for (var i = 0; i < lines.length && rows.length < MAX_ROWS; i++) {
    if (!lines[i]) continue
    var f = lines[i].split("\t")
    if (f.length < SCAN_FIELDS) continue
    var ip = clip(f[0])
    if (!/^\d{1,3}(\.\d{1,3}){3}$/.test(ip)) continue
    var lat = parseFloat(f[1])
    rows.push({
      ip: ip,
      latency: isNaN(lat) ? -1 : Math.max(0, lat),
      mac: clip(f[2]),
      mdns: clip(f[3]),
      rdns: clip(f[4]),
      vendor: clip(f[5]),
      self: f[6] === "1",
      gateway: f[7] === "1"
    })
  }
  rows.sort(function (a, b) { return ipKey(a.ip) - ipKey(b.ip) })
  return rows
}

// "cidr \t iface \t own-ip \t full|partial" from `network`.
function parseNetwork(raw) {
  var f = String(raw || "").slice(0, MAX_INPUT).trim().split("\t")
  if (f.length < NETWORK_FIELDS) return null
  return { cidr: clip(f[0]), iface: clip(f[1]), ownIp: clip(f[2]), partial: f[3] === "partial" }
}

// Milliseconds as a person would read them at a glance. -1 (no ICMP answer)
// paints a dash, not a number that never existed.
function latencyText(row) {
  if (!row || row.latency < 0) return "–"
  if (row.latency < 1) return "<1 ms"
  if (row.latency < 10) return (Math.round(row.latency * 10) / 10) + " ms"
  return Math.round(row.latency) + " ms"
}

// A second locally-administered bit means the phone made the address up five
// minutes ago; naming a vendor for it would be fiction.
function randomizedMac(mac) {
  if (!/^[0-9a-f]{2}:/.test(String(mac || ""))) return false
  var first = parseInt(String(mac).slice(0, 2), 16)
  return !isNaN(first) && (first & 0x02) !== 0
}

// Names starting with "_" are resolver synthetics ("_gateway"), not what
// the device calls itself; they are noise, not a name.
function shortName(name) {
  var n = String(name || "").replace(/\.local\.?$/i, "")
  return n.charAt(0) === "_" ? "" : n
}

// The one name a row leads with: mDNS first (it is what the device calls
// itself), then reverse DNS, then nothing — the IP already labels the row.
function displayName(row) {
  if (!row) return ""
  if (row.self) return shortName(row.mdns) || "This computer"
  var name = shortName(row.mdns) || shortName(row.rdns)
  if (name === "") return row.gateway ? "Gateway" : ""
  return name
}

function vendorText(row) {
  if (!row || row.mac === "") return ""
  if (row.vendor !== "") return row.vendor
  if (randomizedMac(row.mac)) return "private address"
  return ""
}

// The extended row's second line: everything known, separated by dots, and
// nothing repeated — a name already shown on the first line does not return
// as reverse DNS.
function detailText(row) {
  if (!row) return ""
  var parts = []
  if (row.mac !== "") parts.push(row.mac)
  var vendor = vendorText(row)
  if (vendor !== "") parts.push(vendor)
  var lead = displayName(row)
  var rdnsShort = shortName(row.rdns)
  if (rdnsShort !== "" && rdnsShort !== lead) parts.push(rdnsShort)
  if (row.latency < 0) parts.push("no ping reply")
  if (parts.length === 0) return "nothing more known"
  return parts.join(" · ")
}

// Rows the compact view shows in full: ip and latency only, so the badge
// glyph is the single hint of a special role.
function rowGlyph(row) {
  if (!row) return ""
  if (row.self) return GLYPH.self
  if (row.gateway) return GLYPH.router
  return ""
}

// name \t ok|missing|inactive → the pieces that are not fine.
function parseDeps(raw) {
  var broken = []
  var lines = String(raw || "").slice(0, MAX_INPUT).split("\n")
  for (var i = 0; i < lines.length && i < 16; i++) {
    if (!lines[i]) continue
    var f = lines[i].split("\t")
    if (f.length < DEPS_FIELDS) continue
    if (f[1] !== "ok") broken.push({ name: clip(f[0]), state: clip(f[1]) })
  }
  return broken
}

// What each piece buys, so the setup card sells a feature, not a package.
var DEP_PURPOSE = {
  iproute2: "network probing",
  iputils: "ping and latency",
  avahi: "device names",
  nmap: "vendor names",
  "wl-clipboard": "clipboard copy"
}

// The setup card's one sentence: what is missing and what it would unlock.
// An inactive avahi is its own promise — starting, not installing.
function depsText(broken) {
  if (!broken || broken.length === 0) return ""
  var missing = [], inactive = []
  for (var i = 0; i < broken.length; i++) {
    var label = broken[i].name + " (" + (DEP_PURPOSE[broken[i].name] || "extras") + ")"
    if (broken[i].state === "missing") missing.push(label)
    else inactive.push(broken[i].name)
  }
  var parts = []
  if (missing.length > 0) parts.push("The full scan needs " + missing.join(", "))
  if (inactive.length > 0) parts.push(inactive.join(", ") + " needs to be started")
  return parts.join("; ") + "."
}

// What a row offers to copy, in the order the menu draws — also the order
// the keyboard cursor walks. The MAC entry only exists when a MAC is known,
// so the menu never offers a blank.
function copyOptions(row) {
  if (!row) return []
  var options = [{ id: "ip", label: "Copy IP address", value: row.ip }]
  if (row.mac !== "") options.push({ id: "mac", label: "Copy MAC address", value: row.mac })
  return options
}

function countDevices(n) {
  return n + (n === 1 ? " device" : " devices")
}

// The panel's second heading line and the bar tooltip.
function summary(rows, network, scannedAt) {
  if (!rows || rows.length === 0) return "Not scanned yet"
  var text = countDevices(rows.length)
  if (network && network.cidr !== "") text += " on " + network.cidr
  if (scannedAt) text += " · " + scannedAt
  return text
}

function networkText(network) {
  if (!network) return ""
  var text = network.cidr + " via " + network.iface
  if (network.partial) text += " · wide network, scanning own /24 + known devices"
  return text
}

function clampIndex(index, length) {
  if (length <= 0) return 0
  return Math.max(0, Math.min(length - 1, index))
}

// The helper speaks in short codes so the panel owns the wording.
function errorText(code) {
  switch (String(code || "").trim()) {
    case "": return ""
    case "ip-missing": return "iproute2 is not installed"
    case "ping-missing": return "ping is not installed"
    case "no-network": return "No IPv4 network — connect first, then scan"
    case "polkit-missing": return "pkexec is not installed"
    case "pacman-missing": return "pacman is not available"
    case "fix-dismissed": return "Authorization dismissed — nothing was changed"
    case "fix-failed": return "Could not install the missing pieces"
    default: return String(code).trim()
  }
}

if (typeof module !== "undefined") {
  module.exports = {
    MAX_INPUT: MAX_INPUT,
    MAX_ROWS: MAX_ROWS,
    MAX_FIELD: MAX_FIELD,
    MAX_DIAG: MAX_DIAG,
    GLYPH: GLYPH,
    clip: clip,
    clipDiag: clipDiag,
    ipKey: ipKey,
    parseScan: parseScan,
    parseNetwork: parseNetwork,
    parseDeps: parseDeps,
    depsText: depsText,
    latencyText: latencyText,
    randomizedMac: randomizedMac,
    shortName: shortName,
    displayName: displayName,
    vendorText: vendorText,
    detailText: detailText,
    rowGlyph: rowGlyph,
    copyOptions: copyOptions,
    countDevices: countDevices,
    summary: summary,
    networkText: networkText,
    clampIndex: clampIndex,
    errorText: errorText
  }
}
