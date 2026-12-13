.pragma library

// The closed grammar every value crossing into a command line must pass.
//
// Everything in a row — IP, MAC, name — arrived from the network. A hostname
// is whatever the host's owner chose to answer with, and bar.run() hands its
// string to a shell (omarchy-launch-floating-terminal-with-presentation does
// cmd="$*"). So nothing from a row is interpolated anywhere unless it matches
// one of these, and the helper script checks the same shapes again on its
// side. Names never reach a command line at all: they are only ever copied.

var IP = /^(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)$/
var MAC = /^[0-9a-f]{2}(?::[0-9a-f]{2}){5}$/
var PORT = /^[1-9]\d{0,4}$/

function isIp(s) { return IP.test(String(s || "")) }
function isMac(s) { return MAC.test(String(s || "").toLowerCase()) }
function isPort(p) { return PORT.test(String(p)) && Number(p) <= 65535 }

// Sort key: an IPv4 as one integer.
function ipKey(ip) {
  if (!isIp(ip)) return 0
  var p = ip.split(".")
  return ((+p[0]) * 16777216) + ((+p[1]) * 65536) + ((+p[2]) * 256) + (+p[3])
}

// Which web UI a port is. Only these become "Open …" actions; anything else
// open on a box is listed, not linked.
var WEB = {
  80: { scheme: "http", label: "HTTP" },
  443: { scheme: "https", label: "HTTPS" },
  8080: { scheme: "http", label: ":8080" },
  8443: { scheme: "https", label: ":8443" },
  5000: { scheme: "http", label: "Synology" },
  5001: { scheme: "https", label: "Synology SSL" },
  8006: { scheme: "https", label: "Proxmox" },
  8123: { scheme: "http", label: "Home Assistant" },
  9000: { scheme: "http", label: "Portainer" },
  9443: { scheme: "https", label: "Portainer SSL" },
  11443: { scheme: "https", label: "UniFi" },
  32400: { scheme: "http", label: "Plex" },
  631: { scheme: "http", label: "CUPS" },
  7443: { scheme: "https", label: "SimpleHelp" }
}

function webUrl(ip, port) {
  if (!isIp(ip) || !isPort(port) || !WEB[port]) return ""
  var w = WEB[port]
  var dflt = (w.scheme === "http" && port === 80) || (w.scheme === "https" && port === 443)
  return w.scheme + "://" + ip + (dflt ? "" : ":" + port) + "/"
}

function webLabel(port) { return WEB[port] ? WEB[port].label : "" }

var ICONS = {
  self: "", gateway: "", proxmox: "", unifi: "", nas: "",
  camera: "", apple: "", windows: "", printer: "", vm: "",
  linux: "", web: "", iot: "", mobile: "", unknown: ""
}

function icon(kind) { return ICONS[kind] || ICONS.unknown }

var KIND_LABEL = {
  self: "This machine", gateway: "Gateway", proxmox: "Proxmox host", unifi: "UniFi",
  nas: "NAS", camera: "Camera", apple: "Apple", windows: "Windows", printer: "Printer",
  vm: "Virtual machine", linux: "Linux / SSH", web: "Web device", iot: "IoT",
  mobile: "Phone / tablet", unknown: "Unknown"
}

function kindLabel(kind) { return KIND_LABEL[kind] || KIND_LABEL.unknown }

function csvField(s) {
  s = String(s === undefined || s === null ? "" : s)
  return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s
}
