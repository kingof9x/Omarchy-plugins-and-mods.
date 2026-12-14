// Parsing, formatting, validation, and command-building helpers shared by
// the Wi-Fi and Ethernet sections, route-metric control, and static-IP
// profiles. Has no QML/Quickshell imports and runs under plain Node.

// Captures at most 64 KB while retaining empty trailing fields.
var CAPTURE_HELPER = [
  "capture() {",
  "  local capture_target=$1 capture_value; shift",
  "  capture_value=$(\"$@\" | head -c 65537 && printf '.') || return $?",
  "  capture_value=${capture_value%.}",
  "  (( ${#capture_value} <= 65536 )) || return 125",
  "  printf -v \"$capture_target\" '%s' \"$capture_value\"",
  "}"
].join("\n") + "\n"

function parseKeyValue(raw) {
  var next = {}
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i]
    if (!line) continue
    var idx = line.indexOf("\t")
    if (idx === -1) continue
    next[line.substring(0, idx)] = line.substring(idx + 1).trim()
  }
  return next
}

// carrier comes from /sys, nmstate from `nmcli dev show`.
function linkState(info) {
  var value = info || {}
  if (value.state === "no-device") return "no-device"
  if (value.carrier !== "1") return "no-cable"
  if (nmStateCode(value.nmstate) === 100) return "connected"
  return "connecting"
}

// NetworkManager device state (the leading number of GENERAL.STATE, e.g.
// "70 (connecting (getting IP configuration))") as a short label, or ""
// for a missing or unknown state.
var NM_STATE_LABELS = {
  10: "Not managed by NetworkManager",
  20: "Unavailable",
  30: "Disconnected",
  40: "Preparing to connect…",
  50: "Configuring…",
  60: "Waiting for credentials…",
  70: "Getting an IP address…",
  80: "Checking the connection…",
  90: "Connecting…",
  100: "Connected",
  110: "Disconnecting…",
  120: "Connection failed"
}

function nmStateCode(nmstate) {
  var match = /^\s*(\d+)/.exec(String(nmstate || ""))
  return match ? parseInt(match[1], 10) : -1
}

function nmStateLabel(nmstate) {
  return NM_STATE_LABELS[nmStateCode(nmstate)] || ""
}

function statusText(state, nmstate) {
  if (state === "no-device") return "No Ethernet adapter"
  if (state === "no-cable") return "No cable connected"
  if (state === "connecting") return "Cable connected" + (nmStateLabel(nmstate) ? " · " + nmStateLabel(nmstate) : "")
  return "Connected"
}

function formatSpeed(mbps) {
  var v = parseInt(mbps, 10)
  if (!v || v < 0) return ""
  if (v >= 1000) return (v / 1000).toFixed(v % 1000 === 0 ? 0 : 1) + " Gbit/s"
  return v + " Mbit/s"
}

// Takes the first entry of a comma-joined nmcli -g multi-value field.
function firstValue(csv) {
  var raw = String(csv || "").trim()
  if (raw === "") return ""
  return raw.split(",")[0].trim()
}

function isManualMethod(method) {
  return String(method || "").trim() === "manual"
}

// Seeds the static-IP form: configured values for a manual profile, else
// the live DHCP lease.
function staticFormDefaults(info) {
  var value = info || {}
  if (isManualMethod(value.method)) {
    return {
      address: splitList(value.cfg_address).filter(isValidCidr).join(","),
      gateway: parseIpv4(value.cfg_gateway),
      dns: normalizeDns(value.cfg_dns)
    }
  }
  var address = value.ip && value.prefix ? value.ip + "/" + value.prefix : ""
  return {
    address: address,
    gateway: value.gateway || "",
    dns: ""
  }
}

// Dotted-quad IPv4 -> canonical string, or "" when invalid. Four decimal
// octets 0-255, no leading zeros ("010.1.1.1" is rejected). Surrounding
// whitespace is ignored.
function parseIpv4(value) {
  var raw = String(value === undefined || value === null ? "" : value).trim()
  var parts = raw.split(".")
  if (parts.length !== 4) return ""
  for (var i = 0; i < 4; i++) {
    var part = parts[i]
    if (!/^\d{1,3}$/.test(part)) return ""
    if (part.length > 1 && part.charAt(0) === "0") return ""
    if (parseInt(part, 10) > 255) return ""
  }
  return raw
}

function isValidIpv4(value) {
  return parseIpv4(value) !== ""
}

function ipv4ToInt(address) {
  var parts = address.split(".")
  return (((parseInt(parts[0], 10) * 256 + parseInt(parts[1], 10)) * 256 + parseInt(parts[2], 10)) * 256) + parseInt(parts[3], 10)
}

// "a.b.c.d/p" -> { address, prefix }, or null when invalid. Prefix 0-32
// without leading zeros.
function parseCidr(value) {
  var raw = String(value === undefined || value === null ? "" : value).trim()
  var slash = raw.indexOf("/")
  if (slash === -1) return null
  var address = parseIpv4(raw.substring(0, slash))
  var prefixText = raw.substring(slash + 1)
  if (address === "" || !/^\d{1,2}$/.test(prefixText)) return null
  if (prefixText.length > 1 && prefixText.charAt(0) === "0") return null
  var prefix = parseInt(prefixText, 10)
  if (prefix > 32) return null
  return { address: address, prefix: prefix }
}

function isValidCidr(value) {
  return parseCidr(value) !== null
}

// Why an address can't be used as a unicast host/gateway/DNS/ping target,
// or "" when it can.
function unusableAddressReason(address) {
  var first = parseInt(address.split(".")[0], 10)
  if (first === 0) return "can't start with 0"
  if (first === 127) return "can't be a loopback address"
  if (first >= 224 && first <= 239) return "can't be a multicast address"
  if (first >= 240) return "is a reserved or broadcast address"
  return ""
}

var ADDRESS_EXAMPLE = "e.g. 192.168.1.50/24"
var OCTET_HINT = "four numbers 0-255 separated by dots"

// Validates one host address in CIDR form; returns "" or a message.
function hostCidrError(text) {
  var cidr = parseCidr(text)
  if (!cidr) {
    if (String(text).indexOf("/") === -1) return "Address needs a prefix length, " + ADDRESS_EXAMPLE
    return "Address must be " + OCTET_HINT + ", then /1-32, " + ADDRESS_EXAMPLE
  }
  if (cidr.prefix === 0) return "Prefix length must be 1-32"
  var reason = unusableAddressReason(cidr.address)
  if (reason !== "") return "Address " + cidr.address + " " + reason
  if (cidr.prefix <= 30) {
    var size = Math.pow(2, 32 - cidr.prefix)
    var offset = ipv4ToInt(cidr.address) % size
    if (offset === 0) return cidr.address + " is the network address of /" + cidr.prefix
    if (offset === size - 1) return cidr.address + " is the broadcast address of /" + cidr.prefix
  }
  return ""
}

function splitList(text) {
  var raw = String(text === undefined || text === null ? "" : text).trim()
  if (raw === "") return []
  return raw.split(/[\s,]+/).filter(function(p) { return p !== "" })
}

function sameSubnet(cidr, address) {
  var size = Math.pow(2, 32 - cidr.prefix)
  return Math.floor(ipv4ToInt(cidr.address) / size) === Math.floor(ipv4ToInt(address) / size)
}

// Full check of the static-IPv4 form. Address takes one or more CIDRs
// (space/comma separated); gateway and DNS are optional. Returns
// { valid, errors: { address, gateway, dns }, canonical: { address,
// gateway, dns } } with comma-joined canonical lists.
function validateStaticFields(fields) {
  var value = fields || {}
  var errors = { address: "", gateway: "", dns: "" }
  var canonical = { address: "", gateway: "", dns: "" }

  var addresses = splitList(value.address)
  var cidrs = []
  if (addresses.length === 0) {
    errors.address = "Address is required, " + ADDRESS_EXAMPLE
  } else {
    for (var i = 0; i < addresses.length && errors.address === ""; i++) {
      errors.address = hostCidrError(addresses[i])
      if (errors.address === "") {
        var cidr = parseCidr(addresses[i])
        cidrs.push(cidr)
      }
    }
    if (errors.address === "") canonical.address = cidrs.map(function(c) { return c.address + "/" + c.prefix }).join(",")
  }

  var gatewayText = String(value.gateway === undefined || value.gateway === null ? "" : value.gateway).trim()
  if (gatewayText !== "") {
    var gateway = parseIpv4(gatewayText)
    var reason = gateway === "" ? "" : unusableAddressReason(gateway)
    if (gateway === "") errors.gateway = "Gateway must be " + OCTET_HINT
    else if (reason !== "") errors.gateway = "Gateway " + reason
    else if (cidrs.length > 0) {
      var matching = cidrs.filter(function(c) { return sameSubnet(c, gateway) })
      var isOwn = cidrs.some(function(c) { return c.address === gateway })
      if (isOwn) errors.gateway = "Gateway can't be this machine's own address"
      else if (matching.length === 0) errors.gateway = "Gateway " + gateway + " isn't inside " + canonical.address.split(",")[0]
      else if (!matching.some(function(c) { return hostCidrError(gateway + "/" + c.prefix) === "" }))
        errors.gateway = "Gateway " + gateway + " is a network or broadcast address"
    }
    if (errors.gateway === "") canonical.gateway = gateway
  }

  var dnsList = splitList(value.dns)
  var dnsOut = []
  for (var j = 0; j < dnsList.length && errors.dns === ""; j++) {
    var server = parseIpv4(dnsList[j])
    if (server === "") errors.dns = "DNS server \"" + dnsList[j] + "\" must be " + OCTET_HINT
    else if (unusableAddressReason(server) !== "" && server.split(".")[0] !== "127") errors.dns = "DNS server " + server + " " + unusableAddressReason(server)
    else dnsOut.push(server)
  }
  if (errors.dns === "") canonical.dns = dnsOut.join(",")

  return {
    valid: errors.address === "" && errors.gateway === "" && errors.dns === "",
    errors: errors,
    canonical: canonical
  }
}

// Only the address is mandatory; gateway/DNS may be empty.
function canApplyStatic(fields) {
  return validateStaticFields(fields).valid
}

function normalizeDns(text) {
  return splitList(text).join(",")
}

// "" when the ping target is usable, else a message.
function pingTargetError(value) {
  var raw = String(value === undefined || value === null ? "" : value).trim()
  if (raw === "") return "Enter an IPv4 address, e.g. " + DEFAULT_PING_TARGET
  var address = parseIpv4(raw)
  if (address === "") return "Ping target must be " + OCTET_HINT
  var reason = unusableAddressReason(address)
  if (reason !== "") return "Ping target " + reason
  return ""
}

function isValidPingTarget(value) {
  return pingTargetError(value) === ""
}

// Canonical (trimmed) ping target, or "" when invalid.
function canonicalPingTarget(value) {
  return isValidPingTarget(value) ? parseIpv4(value) : ""
}

function wifiLinkState(info, wifiEnabled) {
  var value = info || {}
  if (value.state === "no-device") return "no-device"
  if (wifiEnabled === false) return "disabled"
  if (nmStateCode(value.nmstate) === 100) return "connected"
  return "disconnected"
}

function wifiStatusText(state, nmstate) {
  if (state === "no-device") return "No Wi-Fi adapter"
  if (state === "disabled") return "Wi-Fi is off"
  if (state === "connected") return "Connected"
  var code = nmStateCode(nmstate)
  if (code === 30 || code === -1) return "Not connected"
  return nmStateLabel(nmstate) || "Not connected"
}

function wifiIconFor(strength) {
  var icons = ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"]
  var index = Math.max(0, Math.min(4, Math.ceil(strength / 20) - 1))
  return icons[index]
}

// Selectable Wi-Fi frequency bands.
var WIFI_BANDS = ["auto", "2.4", "5", "6"]

function isKnownBand(band) {
  return WIFI_BANDS.indexOf(band) !== -1
}

// The space-separated "available" field, keeping only known non-auto bands.
function knownBands(text) {
  return String(text || "").split(" ").filter(function(b) { return b !== "auto" && isKnownBand(b) })
}

// Checks a band change against a fresh interface-scoped read.
// text is "" when the profile's setting is `target` and, for a pinned
// band, the connection is on it; otherwise it says what doesn't match.
// mismatch is true only when the read shows the change didn't take (not
// when the read itself failed).
function bandCheck(target, info) {
  var value = info || {}
  if (!isKnownBand(value.selected)) return { text: "Couldn't read the band setting back to confirm the change.", mismatch: false }
  if (value.selected !== target) return { text: "The band setting still reads " + bandLabel(value.selected) + ".", mismatch: true }
  if (target === "auto") return { text: "", mismatch: false }
  if (!isKnownBand(value.band)) return { text: "Pinned to " + bandLabel(target) + ", but the connection's band couldn't be read.", mismatch: false }
  if (value.band !== target) return { text: "Couldn't stay on " + bandLabel(target) + "; the connection is on " + bandLabel(value.band) + ".", mismatch: true }
  return { text: "", mismatch: false }
}

function bandCommand(band, iface, uuid) {
  return mutationCommand(BAND_CHANGE_SCRIPT, "wifi-band", [band, iface || "", uuid || ""])
}

var ACTIVE_PROFILE_HELPER = [
  "current_is() {",
  "  local current_uuid=",
  "  capture current_uuid nmcli -g GENERAL.CON-UUID device show \"$2\" || return 1",
  "  [[ ${current_uuid%$'\\n'} == \"$1\" ]]",
  "}"
].join("\n") + "\n"

var BAND_CHANGE_SCRIPT = "set -o pipefail\nexport LC_ALL=C\n" + CAPTURE_HELPER + ACTIVE_PROFILE_HELPER + [
  "{",
  "target=$1; iface=$2; uuid=$3",
  "[[ -n $iface && -n $uuid ]] || { echo 'No Wi-Fi profile'; exit 10; }",
  "current_is \"$uuid\" \"$iface\" || { echo 'The active Wi-Fi connection changed'; exit 12; }",
  "case $target in auto) desired=;; 2.4) desired='bg';; 5) desired='a';; 6) desired='6GHz';; *) echo 'Unsupported Wi-Fi band'; exit 10;; esac",
  "previous=; capture previous nmcli -g 802-11-wireless.band connection show uuid \"$uuid\" || exit 10",
  "previous=${previous%$'\\n'}",
  "[[ $previous != \"$desired\" ]] || exit 0",
  "nmcli connection modify uuid \"$uuid\" 802-11-wireless.band \"$desired\" || exit 10",
  "current_is \"$uuid\" \"$iface\" || { echo 'Band saved; the active connection changed before activation'; exit 12; }",
  "if ! nmcli -w 12 connection up uuid \"$uuid\" ifname \"$iface\"; then",
  "  if nmcli connection modify uuid \"$uuid\" 802-11-wireless.band \"$previous\"; then",
  "    echo 'Band activation failed; the previous band setting was restored.'",
  "  else echo 'Band activation failed; restoring the previous setting also failed.'; fi",
  "  exit 1",
  "fi",
  "} 2>&1 | head -c 65536"
].join("\n") + "\n"

// Reads bands from the selected interface's cached NetworkManager scan.
var BAND_STATUS_SCRIPT = "set -o pipefail\nexec 2>/dev/null\nexport LC_ALL=C\n" + CAPTURE_HELPER + ACTIVE_PROFILE_HELPER + [
  "{",
  "iface=$1; uuid=; cfg_raw=; aps=",
  "capture uuid nmcli -g GENERAL.CON-UUID device show \"$iface\" || exit 1",
  "uuid=${uuid%$'\\n'}; [[ -n $uuid ]] || exit 1",
  "capture cfg_raw nmcli -g 802-11-wireless.band,802-11-wireless.ssid connection show uuid \"$uuid\" || exit 1",
  "mapfile -t cfg <<< \"${cfg_raw%$'\\n'}\"; (( ${#cfg[@]} == 2 )) || exit 1",
  "case ${cfg[0]} in '') selected=auto;; bg) selected=2.4;; a) selected=5;; 6GHz) selected=6;; *) exit 1;; esac",
  "capture aps nmcli -t -f IN-USE,FREQ,SSID device wifi list ifname \"$iface\" --rescan no || exit 1",
  "band=; b24=; b5=; b6=",
  "while IFS=: read -r used freq ssid; do",
  "  [[ $ssid == \"${cfg[1]}\" ]] || continue",
  "  mhz=${freq%%[!0-9]*}; [[ -n $mhz ]] || continue",
  "  if (( 10#$mhz >= 2400 && 10#$mhz < 2500 )); then found=2.4; b24=1",
  "  elif (( 10#$mhz >= 4900 && 10#$mhz < 5925 )); then found=5; b5=1",
  "  elif (( 10#$mhz >= 5925 && 10#$mhz < 7125 )); then found=6; b6=1",
  "  else continue; fi",
  "  [[ $used != '*' ]] || band=$found",
  "done <<< \"$aps\"",
  "available=; [[ -z $b24 ]] || available=2.4; [[ -z $b5 ]] || available=\"${available:+$available }5\"; [[ -z $b6 ]] || available=\"${available:+$available }6\"",
  "current_is \"$uuid\" \"$iface\" || exit 1",
  "printf 'band\\t%s\\navailable\\t%s\\nselected\\t%s\\nuuid\\t%s\\n' \"$band\" \"$available\" \"$selected\" \"$uuid\"",
  "} | head -c 65536"
].join("\n") + "\n"

function bandStatusCommand(iface) {
  return ["timeout", "-k", "2", "5", "bash", "-c", BAND_STATUS_SCRIPT, "wifi-band-status", iface || ""]
}

// Display text for a band value ("auto", "2.4", "5", "6").
function bandLabel(band) {
  if (band === "auto" || !band) return "Auto"
  return band + " GHz"
}

// ---- Throughput + ping stats (per interface) ----

// A sample missing either byte counter is ignored (previous state kept).
// The sample's own sample_time (seconds since boot, read next to the
// counters) is the clock; `now` is used only when it's missing. A gap that
// isn't positive or is over an hour restarts the baseline instead of
// producing a rate.
function throughputState(previous, next, now) {
  var prev = previous || {}
  var sample = next || {}
  var kept = {
    prevIface: prev.prevIface || "", prevRxBytes: Number(prev.prevRxBytes || 0), prevTxBytes: Number(prev.prevTxBytes || 0),
    prevSampleTime: Number(prev.prevSampleTime || 0), downloadRate: Number(prev.downloadRate || 0), uploadRate: Number(prev.uploadRate || 0)
  }
  if (sample.rx_bytes === undefined || sample.tx_bytes === undefined) return kept
  var iface = sample.iface || ""
  var rx = parseFloat(sample.rx_bytes || "0")
  var tx = parseFloat(sample.tx_bytes || "0")
  var previousTime = kept.prevSampleTime
  var sampleTime = parseFloat(sample.sample_time)
  if (isFinite(sampleTime) && sampleTime > 0) now = sampleTime
  var elapsed = now - previousTime

  if (iface !== kept.prevIface || previousTime === 0 || elapsed < 0 || elapsed > 3600) {
    return { prevIface: iface, prevRxBytes: rx, prevTxBytes: tx, prevSampleTime: now, downloadRate: 0, uploadRate: 0 }
  }
  if (elapsed === 0) return kept

  var downloadRate = Math.max(0, (rx - kept.prevRxBytes) / elapsed)
  var uploadRate = Math.max(0, (tx - kept.prevTxBytes) / elapsed)

  return { prevIface: iface, prevRxBytes: rx, prevTxBytes: tx, prevSampleTime: now, downloadRate: downloadRate, uploadRate: uploadRate }
}

function pingSampleValue(raw) {
  var value = parseFloat(raw)
  if (!isFinite(value) || value < 0) return null
  return value
}

function appendPingSample(samples, raw, limit) {
  var values = Array.isArray(samples) ? samples.slice() : []
  values.push(pingSampleValue(raw))
  while (values.length > limit) values.shift()
  return values
}

function averagePingLatency(samples, limit) {
  var values = Array.isArray(samples) ? samples : []
  var sampleLimit = Math.max(1, parseInt(limit, 10) || values.length || 1)
  var total = 0
  var count = 0
  for (var i = Math.max(0, values.length - sampleLimit); i < values.length; i++) {
    var value = values[i]
    if (typeof value !== "number" || !isFinite(value) || value < 0) continue
    total += value
    count++
  }
  return count > 0 ? total / count : -1
}

function pingPacketLossPercent(samples) {
  var values = Array.isArray(samples) ? samples : []
  if (values.length === 0) return 0
  var lost = 0
  for (var i = 0; i < values.length; i++) if (values[i] === null) lost++
  return Math.round((lost / values.length) * 100)
}

// True only when the most recent `threshold` samples are all lost.
function isSustainedPingLoss(samples, threshold) {
  var values = Array.isArray(samples) ? samples : []
  var need = Math.max(1, parseInt(threshold, 10) || 1)
  if (values.length < need) return false
  for (var i = values.length - need; i < values.length; i++) {
    if (values[i] !== null) return false
  }
  return true
}

function pingLatencyState(previous, next, limit, averageLimit) {
  var prev = previous || {}
  var sample = next || {}
  var window = Math.max(1, parseInt(limit, 10) || 5)
  var averageWindow = Math.max(1, parseInt(averageLimit, 10) || window)
  var internetSamples = prev.internetPingSamples

  internetSamples = sample.ping_error === "1" || sample.internet_ping_ms === undefined ? [] : appendPingSample(internetSamples, sample.internet_ping_ms, window)

  return {
    internetPingSamples: internetSamples,
    internetPingLatency: averagePingLatency(internetSamples, averageWindow),
    internetPingPacketLoss: pingPacketLossPercent(internetSamples)
  }
}

function formatBytes(bytes) {
  var n = Number(bytes)
  if (!isFinite(n) || n < 0) n = 0
  if (n < 1024) return Math.round(n) + " B"
  if (n < 1024 * 1024) return (n / 1024).toFixed(1) + " KB"
  if (n < 1024 * 1024 * 1024) return (n / (1024 * 1024)).toFixed(1) + " MB"
  return (n / (1024 * 1024 * 1024)).toFixed(2) + " GB"
}

function formatRate(bytesPerSec) {
  return formatBytes(bytesPerSec) + "/s"
}

function formatPingLatency(ms, hasSamples) {
  if (hasSamples === false) return "--"
  var value = parseFloat(ms)
  if (!isFinite(value) || value < 0) return "Timeout"
  return value.toFixed(value > 0 && value < 10 ? 1 : 0) + " ms"
}

function formatPacketLoss(percent, hasSamples) {
  if (hasSamples === false) return "--"
  var value = parseInt(percent, 10)
  if (!value || value < 0) return "0%"
  return value + "%"
}

// ---- Default routes and "primary" ----

// Route metrics written by "Set primary": the preferred interface gets the
// low value, the other the high one. AUTO_METRIC (-1) hands the choice back
// to NetworkManager's defaults.
var PRIMARY_METRIC = 100
var SECONDARY_METRIC = 600
var AUTO_METRIC = -1

// `ip -j route show default` output -> [{ dev, metric, gateway }]. `ip`
// omits "metric" when it's 0, and "dev" when the query filtered by device
// (fallbackDev fills it in).
function parseDefaultRoutes(json, fallbackDev) {
  var parsed
  try {
    parsed = JSON.parse(String(json || "").trim() || "[]")
  } catch (e) {
    return []
  }
  if (!Array.isArray(parsed)) return []
  var routes = []
  for (var i = 0; i < parsed.length; i++) {
    var r = parsed[i]
    if (!r) continue
    var dev = typeof r.dev === "string" ? r.dev : (fallbackDev || "")
    var metric = r.metric === undefined ? 0 : parseInt(r.metric, 10)
    if (!isFinite(metric)) continue
    routes.push({ dev: dev, metric: metric, gateway: typeof r.gateway === "string" ? r.gateway : "" })
  }
  return routes
}

function lowestMetricFor(routes, dev) {
  var best = null
  for (var i = 0; i < routes.length; i++) {
    if (routes[i].dev === dev && (best === null || routes[i].metric < best)) best = routes[i].metric
  }
  return best
}

// Which of two interfaces carries default-route traffic: the one whose
// default route has the lower metric, judged on IPv4 and falling back to
// IPv6 when neither has an IPv4 default route. Returns { iface, family,
// tie }; iface is "" when neither has a default route or they tie.
function primaryInterface(routes4, routes6, ifaceA, ifaceB) {
  var families = [["ipv4", routes4 || []], ["ipv6", routes6 || []]]
  for (var f = 0; f < families.length; f++) {
    var routes = families[f][1]
    var a = ifaceA ? lowestMetricFor(routes, ifaceA) : null
    var b = ifaceB ? lowestMetricFor(routes, ifaceB) : null
    if (a === null && b === null) continue
    if (b === null) return { iface: ifaceA, family: families[f][0], tie: false }
    if (a === null) return { iface: ifaceB, family: families[f][0], tie: false }
    if (a === b) return { iface: "", family: families[f][0], tie: true }
    return { iface: a < b ? ifaceA : ifaceB, family: families[f][0], tie: false }
  }
  return { iface: "", family: "", tie: false }
}

// True for a route metric a profile pins (0 or more); -1/empty is automatic.
function isCustomMetric(value) {
  var n = parseInt(value, 10)
  return isFinite(n) && n >= 0
}

// "ipv4 metric / ipv6 metric" as configured on a profile, for display.
function configuredMetricText(metric4, metric6) {
  function one(v) {
    var n = parseInt(v, 10)
    return !isFinite(n) || n < 0 ? "auto" : String(n)
  }
  return "IPv4 " + one(metric4) + ", IPv6 " + one(metric6)
}

// ---- Status snapshots ----

// Every status script ends with an "end" line; a snapshot without it, or
// from a script that didn't exit 0, is incomplete. Returns the parsed
// object, or null for an incomplete snapshot.
function acceptStatus(text, exitCode) {
  if (exitCode !== 0) return null
  var parsed = parseKeyValue(text)
  if (parsed.end !== "1") return null
  delete parsed.end
  return parsed
}

// `ip -4 -j addr show dev X` -> { ip, prefix }, preferring an address the
// kernel flags as dynamic (a DHCP lease) over the first-listed one.
function primaryIpv4(json) {
  var parsed
  try {
    parsed = JSON.parse(String(json || "").trim() || "[]")
  } catch (e) {
    return { ip: "", prefix: "" }
  }
  var entries = Array.isArray(parsed) && parsed[0] && Array.isArray(parsed[0].addr_info) ? parsed[0].addr_info : []
  var inet = entries.filter(function(a) { return a && a.family === "inet" && typeof a.local === "string" })
  var dynamic = inet.filter(function(a) { return a.dynamic })
  var pick = dynamic.length > 0 ? dynamic[0] : inet[0]
  if (!pick) return { ip: "", prefix: "" }
  return { ip: pick.local, prefix: pick.prefixlen === undefined ? "" : String(pick.prefixlen) }
}

// Gateway of the lowest-metric default route in `ip -j route show default
// dev X` output, or "".
function defaultGateway(json) {
  var routes = parseDefaultRoutes(json, "")
  var best = null
  for (var i = 0; i < routes.length; i++) if (best === null || routes[i].metric < best.metric) best = routes[i]
  return best ? best.gateway : ""
}

// Status scripts print tab-separated key/value lines through emit(), which
// replaces tabs and newlines inside values with spaces. Every run ends with
// "end\t1" (see acceptStatus).
var STATUS_PRELUDE = [
  "set -o pipefail",
  "exec 2>/dev/null",
  "export LC_ALL=C",
  "emit() { local v=$2; v=${v//[$'\\t\\r\\n']/ }; printf '%s\\t%s\\n' \"$1\" \"$v\"; }"
].join("\n") + "\n" + CAPTURE_HELPER

// Arguments and helpers for the per-device status scripts.
var DEVICE_PRELUDE = [
  "iface=$1; do_ping=$2; ping_target=$3",
  "readsys() { local v=; read -r v < \"/sys/class/net/$iface/$1\" && printf '%s' \"$v\"; }"
].join("\n") + "\n"

// Emits carrier-independent per-device fields shared by both sections.
var STATUS_DEVICE_FIELDS = [
  "emit iface \"$iface\"",
  "addr_json=; route_json=",
  "capture addr_json ip -4 -j addr show dev \"$iface\" || exit 1",
  "emit addr_json \"$addr_json\"",
  "capture route_json ip -4 -j route show default dev \"$iface\" || exit 1",
  "emit route_json \"$route_json\"",
  "read -r up _ < /proc/uptime && emit sample_time \"$up\"",
  "rx=$(readsys statistics/rx_bytes) && emit rx_bytes \"$rx\"",
  "tx=$(readsys statistics/tx_bytes) && emit tx_bytes \"$tx\"",
  "if [[ $do_ping == 1 && $ping_target =~ ^[0-9]{1,3}(\\.[0-9]{1,3}){3}$ ]]; then",
  "  out=; ping_code=0; ms=",
  "  capture out ping -n -c1 -W1 -I \"$iface\" \"$ping_target\" || ping_code=$?",
  "  if (( ping_code == 1 )); then emit internet_ping_ms '';",
  "  elif (( ping_code == 0 )) && [[ $out =~ time[=\\<]([0-9.]+) ]]; then",
  "    ms=${BASH_REMATCH[1]}; emit internet_ping_ms \"$ms\"",
  "  else emit ping_error 1; fi",
  "fi"
].join("\n") + "\n"

var PROFILE_CONTROLLER_FIELDS = [
  "controller_raw=",
  "capture controller_raw nmcli -g connection.master connection show uuid \"$uuid\" || exit 1",
  "controller=${controller_raw%$'\\n'}",
  "if [[ -n $controller ]]; then",
  "  emit uuid \"$uuid\"; emit controller \"$controller\"; emit ipv4_supported 0; emit end 1; exit 0",
  "fi",
  "emit ipv4_supported 1"
].join("\n") + "\n"

var IFACE_CHECK = "[[ $iface =~ ^[A-Za-z0-9_.@:-]{1,15}$ && -e /sys/class/net/$iface ]] || { emit state no-device; emit end 1; exit 0; }\n"

// Ethernet status for one device. The profile is the device's active
// connection; with none active, it's the one saved wired profile whose
// interface-name and MAC restrictions fit this device ("candidates" counts
// them; with more than one, no profile is chosen).
var ETHERNET_STATUS_SCRIPT = STATUS_PRELUDE + DEVICE_PRELUDE + "{\n" + IFACE_CHECK + [
  "carrier=$(readsys carrier); emit carrier \"${carrier:-0}\"",
  "emit speed \"$(readsys speed)\"",
  STATUS_DEVICE_FIELDS,
  "dev_raw=",
  "capture dev_raw nmcli -g GENERAL.STATE,GENERAL.CON-UUID device show \"$iface\" || exit 1",
  "mapfile -t dev <<< \"${dev_raw%$'\\n'}\"",
  "(( ${#dev[@]} == 2 )) || exit 1",
  "emit nmstate \"${dev[0]}\"",
  "uuid=${dev[1]}; active=1",
  "if [[ -z $uuid ]]; then",
  "  active=0; count=0; match=; checked=0; complete=1",
  "  hw=; hw_checked=0",
  "  profiles=",
  "  capture profiles nmcli -t -f UUID,TYPE connection show || complete=0",
  "  while IFS=: read -r u t; do",
  "    (( complete )) || break",
  "    [[ $t == 802-3-ethernet ]] || continue",
  "    (( checked++ < 64 )) || { complete=0; break; }",
  "    restrictions=",
  "    capture restrictions nmcli -g connection.interface-name,802-3-ethernet.mac-address connection show uuid \"$u\" || { complete=0; break; }",
  "    mapfile -t p <<< \"${restrictions%$'\\n'}\"",
  "    (( ${#p[@]} == 2 )) || { complete=0; break; }",
  "    mac=${p[1]//\\\\/}; mac=${mac^^}",
  "    [[ -z ${p[0]} || ${p[0]} == \"$iface\" ]] || continue",
  "    extra=",
  "    capture extra nmcli -g connection.master,match.interface-name,match.driver,match.path,match.kernel-command-line,802-3-ethernet.mac-address-denylist connection show uuid \"$u\" || { complete=0; break; }",
  "    mapfile -t e <<< \"${extra%$'\\n'}\"",
  "    if (( ${#e[@]} == 2 )); then e=(\"${e[0]}\" '' '' '' '' \"${e[1]}\"); fi",
  "    (( ${#e[@]} == 6 )) || { complete=0; break; }",
  "    [[ -z ${e[0]} ]] || continue",
  "    [[ -z ${e[1]}${e[2]}${e[3]}${e[4]}${e[5]} ]] || { complete=0; break; }",
  "    if [[ -n $mac ]]; then",
  "      if (( ! hw_checked )); then",
  "        hw_checked=1; link_json=; permanent=",
  "        capture link_json ip -j link show dev \"$iface\" || { complete=0; break; }",
  "        capture permanent jq -r 'if type == \"array\" and length == 1 then .[0].permaddr // \"\" else error(\"invalid link\") end' <<< \"$link_json\" || { complete=0; break; }",
  "        hw=${permanent%$'\\n'}",
  "        if [[ -z $hw && $(readsys addr_assign_type) == 0 ]]; then hw=$(readsys address); fi",
  "        hw=${hw^^}",
  "        [[ $hw =~ ^([0-9A-F]{2}:){5}[0-9A-F]{2}$ ]] || { complete=0; break; }",
  "      fi",
  "      [[ $mac == \"$hw\" ]] || continue",
  "    fi",
  "    count=$((count + 1)); match=$u",
  "    (( count < 2 )) || break",
  "  done <<< \"$profiles\"",
  "  if (( complete )); then",
  "    emit candidates \"$count\"",
  "    (( count == 1 )) && uuid=$match",
  "  else emit candidates -1; fi",
  "fi",
  "emit active \"$active\"",
  "if [[ -n $uuid ]]; then",
  PROFILE_CONTROLLER_FIELDS,
  "  cfg_raw=",
  "  capture cfg_raw nmcli -g ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns,ipv4.route-metric,ipv6.route-metric,connection.id connection show uuid \"$uuid\" || exit 1",
  "  mapfile -t c <<< \"${cfg_raw%$'\\n'}\"",
  "  if (( ${#c[@]} >= 7 )); then",
  "    emit uuid \"$uuid\"",
  "    emit method \"${c[0]}\"",
  "    emit cfg_address \"${c[1]}\"",
  "    emit cfg_gateway \"${c[2]}\"",
  "    emit cfg_dns \"${c[3]}\"",
  "    emit route_metric4 \"${c[4]}\"",
  "    emit route_metric6 \"${c[5]}\"",
  "    name=\"${c[*]:6}\"; name=${name//\\\\:/:}",
  "    emit connection \"$name\"",
  "  else exit 1; fi",
  "fi",
  "emit end 1"
].join("\n") + "\n} | head -c 65536\n"

// Wi-Fi status for one device. Only an active connection counts as the
// profile; SSID and signal come from Quickshell's WifiNetwork objects.
var WIFI_STATUS_SCRIPT = STATUS_PRELUDE + DEVICE_PRELUDE + "{\n" + IFACE_CHECK + [
  STATUS_DEVICE_FIELDS,
  "dev_raw=",
  "capture dev_raw nmcli -g GENERAL.STATE,GENERAL.CON-UUID device show \"$iface\" || exit 1",
  "mapfile -t dev <<< \"${dev_raw%$'\\n'}\"",
  "(( ${#dev[@]} == 2 )) || exit 1",
  "emit nmstate \"${dev[0]}\"",
  "uuid=${dev[1]}",
  "if [[ -n $uuid ]]; then",
  PROFILE_CONTROLLER_FIELDS,
  "  cfg_raw=",
  "  capture cfg_raw nmcli -g ipv4.method,ipv4.route-metric,ipv6.route-metric,connection.id connection show uuid \"$uuid\" || exit 1",
  "  mapfile -t c <<< \"${cfg_raw%$'\\n'}\"",
  "  if (( ${#c[@]} >= 4 )); then",
  "    emit uuid \"$uuid\"",
  "    emit method \"${c[0]}\"",
  "    emit route_metric4 \"${c[1]}\"",
  "    emit route_metric6 \"${c[2]}\"",
  "    name=\"${c[*]:3}\"; name=${name//\\\\:/:}",
  "    emit connection \"$name\"",
  "  else exit 1; fi",
  "fi",
  "emit end 1"
].join("\n") + "\n} | head -c 65536\n"

// Default routes for both families, host-wide.
var ROUTE_SCRIPT = STATUS_PRELUDE + "{\n" + [
  "v4=; v6=",
  "capture v4 ip -4 -j route show default || exit 1",
  "capture v6 ip -6 -j route show default || exit 1",
  "emit v4 \"$v4\"",
  "emit v6 \"$v6\"",
  "emit end 1"
].join("\n") + "\n} | head -c 65536\n"

function statusCommand(script, name, iface, doPing, pingTarget) {
  return ["timeout", "-k", "2", "5", "bash", "-c", script, name, iface || "", doPing ? "1" : "0", pingTarget || ""]
}

function ethernetStatusCommand(iface, doPing, pingTarget) {
  return statusCommand(ETHERNET_STATUS_SCRIPT, "ethernet-status", iface, doPing, pingTarget)
}

function wifiStatusCommand(iface, doPing, pingTarget) {
  return statusCommand(WIFI_STATUS_SCRIPT, "wifi-status", iface, doPing, pingTarget)
}

function routeCommand() {
  return ["timeout", "-k", "2", "5", "bash", "-c", ROUTE_SCRIPT, "default-routes"]
}

// Whether the built-in omarchy.network plugin is enabled, and whether it
// can be disabled.
var CONFLICT_CHECK_SCRIPT = [
  "exec 2>/dev/null",
  "{",
  "omarchy plugin list --json | jq -r '.[] | select(.id==\"omarchy.network\") | \"enabled\\t\\(.enabled)\\ncanDisable\\t\\(.canDisable)\"'",
  "} | head -c 65536"
].join("\n") + "\n"

function conflictCheckCommand() {
  return ["timeout", "-k", "2", "5", "bash", "-c", CONFLICT_CHECK_SCRIPT, "network-conflict-check"]
}

// ---- Network changes ----

// Single-interface changes have a 15s timeout; route transactions have
// 30s. Stderr joins stdout under a 64 KB cap; activations use nmcli -w 12.
var CAPPED_COMMAND_SCRIPT = "set -o pipefail\n\"$@\" 2>&1 | head -c 65536\n"

function mutationCommand(script, name, args, seconds) {
  return ["timeout", "-k", "2", String(seconds || 15), "bash", "-c", script, name].concat(args)
}

function connectDeviceCommand(iface) {
  return mutationCommand(CAPPED_COMMAND_SCRIPT, "device-connect", ["nmcli", "-w", "12", "device", "connect", iface])
}

function disconnectDeviceCommand(iface) {
  return mutationCommand(CAPPED_COMMAND_SCRIPT, "device-disconnect", ["nmcli", "-w", "12", "device", "disconnect", iface])
}

var RECONNECT_SCRIPT = "set -o pipefail\nexport LC_ALL=C\n" + CAPTURE_HELPER + ACTIVE_PROFILE_HELPER + [
  "{",
  "uuid=$1; iface=$2",
  "if [[ -z $uuid || -z $iface ]] || ! current_is \"$uuid\" \"$iface\"; then echo 'The active connection changed'; exit 12; fi",
  "nmcli -w 12 connection up uuid \"$uuid\" ifname \"$iface\"",
  "} 2>&1 | head -c 65536"
].join("\n") + "\n"

function reconnectCommand(uuid, iface) {
  return mutationCommand(RECONNECT_SCRIPT, "reconnect", [uuid || "", iface || ""])
}

// Args: UUID, interface, activation flag, expected active UUID, IPv4 pairs.
var APPLY_PROFILE_SCRIPT = "set -o pipefail\nexport LC_ALL=C\n" + CAPTURE_HELPER + ACTIVE_PROFILE_HELPER + [
  "{",
  "uuid=$1; iface=$2; activate=$3; expected=$4; shift 4",
  "if [[ -z $uuid || -z $iface ]]; then echo 'No connection profile'; exit 10; fi",
  "current_is \"$expected\" \"$iface\" || { echo 'The active connection changed'; exit 12; }",
  "if (( $# > 0 )); then nmcli connection modify uuid \"$uuid\" \"$@\" || exit 10; fi",
  "[[ $activate == 1 ]] || exit 0",
  "current_is \"$expected\" \"$iface\" || { echo 'Profile saved; the active connection changed'; exit 12; }",
  "if [[ $expected == \"$uuid\" ]]; then",
  "  nmcli device reapply \"$iface\" && exit 0",
  "  current_is \"$expected\" \"$iface\" || { echo 'The active connection changed before reactivation'; exit 12; }",
  "fi",
  "nmcli -w 12 connection up uuid \"$uuid\" ifname \"$iface\" || exit 11",
  "} 2>&1 | head -c 65536"
].join("\n") + "\n"

function applyProfileCommand(uuid, iface, activate, props, expectedUuid) {
  var expected = expectedUuid === undefined ? (activate ? uuid : "") : expectedUuid
  return mutationCommand(APPLY_PROFILE_SCRIPT, "apply-profile", [uuid || "", iface || "", activate ? "1" : "0", expected || ""].concat(props || []))
}

function liveIpv4(info) {
  var value = info || {}
  return {
    method: String(value.method || "").trim() || "auto",
    address: splitList(value.cfg_address).join(","),
    gateway: String(value.cfg_gateway || "").trim(),
    dns: normalizeDns(value.cfg_dns)
  }
}

// nmcli property/value pairs that move the live profile to the draft, or
// [] when nothing would change. "auto" clears static addresses and the
// gateway; "manual" writes only the fields that differ. "auto" does not
// write DNS or ignore-auto-dns.
function ipv4ChangeSet(info, mode, fields) {
  var live = liveIpv4(info)
  if (mode === "auto") {
    if (live.method === "auto") return []
    return ["ipv4.method", "auto", "ipv4.addresses", "", "ipv4.gateway", ""]
  }
  var check = validateStaticFields(fields)
  if (!check.valid) return []
  var want = check.canonical
  var props = []
  var switching = live.method !== "manual"
  if (switching) props.push("ipv4.method", "manual")
  if (switching || want.address !== live.address) props.push("ipv4.addresses", want.address)
  if (switching || want.gateway !== live.gateway) props.push("ipv4.gateway", want.gateway)
  if (want.dns !== live.dns) props.push("ipv4.dns", want.dns)
  return props
}

// Property/value pairs that restore the profile's current IPv4 method,
// addresses, gateway, and DNS -- everything ipv4ChangeSet can touch.
function ipv4Snapshot(info) {
  var live = liveIpv4(info)
  return ["ipv4.method", live.method, "ipv4.addresses", live.address, "ipv4.gateway", live.gateway, "ipv4.dns", live.dns]
}

// Args: primary_uuid primary_iface other_uuid other_iface primary_metric
// other_metric. Sets ipv4+ipv6 route-metric on the preferred profile and
// applies it (exit 10 save / 11 activate); only then does the same for the
// other profile (exit 20 / 21). An empty iface means that profile isn't
// active, so it's saved without activating. Applying prefers `device
// reapply` and falls back to one `connection up ... ifname`.
var ROUTE_METRIC_SCRIPT = "set -o pipefail\nexport LC_ALL=C\n" + CAPTURE_HELPER + ACTIVE_PROFILE_HELPER + [
  "{",
  "pu=$1; pi=$2; ou=$3; oi=$4; pm=$5; om=$6",
  "check() { [[ -z $2 ]] || current_is \"$1\" \"$2\"; }",
  "apply() {",
  "  current_is \"$1\" \"$2\" || return 12",
  "  nmcli device reapply \"$2\" && return 0",
  "  current_is \"$1\" \"$2\" || return 12",
  "  nmcli -w 12 connection up uuid \"$1\" ifname \"$2\" || return 11",
  "}",
  "if [[ -z $pu ]]; then echo 'No connection profile'; exit 10; fi",
  "if ! check \"$pu\" \"$pi\" || ! check \"$ou\" \"$oi\"; then echo 'An active connection changed'; exit 12; fi",
  "nmcli connection modify uuid \"$pu\" ipv4.route-metric \"$pm\" ipv6.route-metric \"$pm\" || exit 10",
  "if [[ -n $pi ]]; then apply \"$pu\" \"$pi\"; result=$?; (( result == 0 )) || exit \"$result\"; fi",
  "[[ -n $ou ]] || exit 0",
  "check \"$ou\" \"$oi\" || { echo 'The other active connection changed'; exit 22; }",
  "nmcli connection modify uuid \"$ou\" ipv4.route-metric \"$om\" ipv6.route-metric \"$om\" || exit 20",
  "if [[ -n $oi ]]; then",
  "  apply \"$ou\" \"$oi\"; result=$?",
  "  if (( result == 12 )); then exit 22; elif (( result != 0 )); then exit 21; fi",
  "fi",
  "} 2>&1 | head -c 65536"
].join("\n") + "\n"

function routeMetricCommand(primary, other, primaryMetric, otherMetric) {
  var p = primary || {}
  var o = other || {}
  return mutationCommand(ROUTE_METRIC_SCRIPT, "route-metric",
    [p.uuid || "", p.iface || "", o.uuid || "", o.iface || "", String(primaryMetric), String(otherMetric)], 30)
}

// The most useful single line of nmcli output: its "Error:" line if any,
// else the last non-empty line; capped for display.
function summarizeOutput(text) {
  var lines = String(text || "").split("\n").map(function(l) { return l.trim() }).filter(function(l) { return l !== "" })
  if (lines.length === 0) return ""
  var pick = lines[lines.length - 1]
  for (var i = 0; i < lines.length; i++) if (lines[i].indexOf("Error:") === 0) { pick = lines[i]; break }
  return pick.length > 200 ? pick.substring(0, 199) + "…" : pick
}

// Message for a failed network change. exitCode 124/137 is the hard
// timeout, 3 is nmcli's own -w timeout; 10/11/20/21 are the stages of
// APPLY_PROFILE_SCRIPT and ROUTE_METRIC_SCRIPT.
function mutationErrorText(exitCode, output) {
  var detail = summarizeOutput(output)
  var suffix = detail !== "" ? ": " + detail : ""
  if (exitCode === 124 || exitCode === 137) return "Timed out. NetworkManager may still finish the change."
  if (exitCode === 3) return "NetworkManager didn't finish in time; it may still be working on it."
  if (exitCode === 12) return "The connection changed or could not be verified; stopped the change" + suffix
  if (exitCode === 22) return "Preferred this interface, but the other connection changed or could not be verified" + suffix
  if (exitCode === 10) return "Couldn't save the settings" + suffix
  if (exitCode === 11) return "Settings saved, but activating them failed" + suffix
  if (exitCode === 20) return "Preferred this interface, but couldn't save the other one's route priority" + suffix
  if (exitCode === 21) return "Preferred this interface, but re-activating the other one failed" + suffix
  return detail !== "" ? detail : "Failed (exit " + exitCode + ")"
}

// ---- Mutation queue ----
// Pure state for the one queue that runs every network change: FIFO, one
// item running at a time. Items are plain data
// ({ id, targets, kind, label, command }); a target ("wifi", "ethernet")
// that already has an item queued or running refuses another.

function queueEmpty() {
  return { nextId: 1, current: null, pending: [] }
}

function queueBusyTargets(state) {
  var targets = []
  var items = (state && state.current ? [state.current] : []).concat(state && state.pending ? state.pending : [])
  for (var i = 0; i < items.length; i++) {
    var t = items[i].targets || []
    for (var j = 0; j < t.length; j++) if (targets.indexOf(t[j]) === -1) targets.push(t[j])
  }
  return targets
}

// Returns { state, id }; id is 0 when refused (a target is busy or the
// item has no targets/command).
function queueEnqueue(state, item) {
  var base = state || queueEmpty()
  var targets = item && Array.isArray(item.targets) ? item.targets : []
  if (targets.length === 0 || !item.command) return { state: base, id: 0 }
  var busy = queueBusyTargets(base)
  for (var i = 0; i < targets.length; i++) if (busy.indexOf(targets[i]) !== -1) return { state: base, id: 0 }
  var id = base.nextId
  var queued = { id: id, targets: targets.slice(), kind: item.kind || "", label: item.label || "", command: item.command }
  return { state: { nextId: id + 1, current: base.current, pending: base.pending.concat([queued]) }, id: id }
}

// Promotes the next pending item when nothing is running.
function queueNext(state) {
  if (!state || state.current || state.pending.length === 0) return state
  return { nextId: state.nextId, current: state.pending[0], pending: state.pending.slice(1) }
}

// Clears the running item, but only if it's the one that finished.
function queueFinish(state, id) {
  if (!state || !state.current || state.current.id !== id) return state
  return { nextId: state.nextId, current: null, pending: state.pending }
}

// ---- Wi-Fi scanning (nearby networks) ----

// Converts a WifiNetwork into a row: a snapshot of the fields used for
// sorting, plus the live object itself for display and actions.
function wifiRow(network, key) {
  if (!network) return null
  return {
    key: key || "",
    network: network,
    connected: !!network.connected,
    known: !!network.known,
    ssid: network.name || "",
    signal: Math.round((network.signalStrength || 0) * 100),
    security: network.security
  }
}

// Rows for a list of WifiNetworks, each keyed by SSID + security + the
// occurrence count of that pair. Accepts any array-like list.
function wifiRows(networks) {
  var list = networks && typeof networks.length === "number" ? networks : []
  var seen = {}
  var rows = []
  for (var i = 0; i < list.length; i++) {
    var n = list[i]
    if (!n) continue
    var base = (n.name || "") + "\u0001" + String(n.security)
    seen[base] = (seen[base] || 0) + 1
    rows.push(wifiRow(n, base + "\u0001" + seen[base]))
  }
  return rows
}

function sortWifiRows(rows) {
  var nets = Array.isArray(rows) ? rows.slice() : []
  nets.sort(function(a, b) {
    if (a.connected !== b.connected) return a.connected ? -1 : 1
    if (a.known !== b.known) return a.known ? -1 : 1
    return b.signal - a.signal
  })
  return nets
}

// Keyed ListModel operations. Prefix counts track each existing row's
// position among the rows remaining behind the completed prefix.
function wifiRowChanges(previous, next) {
  var oldRows = Array.isArray(previous) ? previous : []
  var rows = Array.isArray(next) ? next : []
  var positions = Object.create(null)
  var counts = [0]
  var changes = []
  var remaining = oldRows.length
  for (var i = 0; i < oldRows.length; i++) {
    positions[oldRows[i].key] = i
    counts[i + 1] = (i + 1) & -(i + 1)
  }
  for (var i = 0; i < rows.length; i++) {
    var row = rows[i]
    var oldIndex = positions[row.key]
    if (oldIndex === undefined) {
      changes.push({ kind: "insert", index: i, row: row })
      continue
    }
    var from = i
    for (var at = oldIndex; at > 0; at -= at & -at) from += counts[at]
    if (from !== i) changes.push({ kind: "move", from: from, index: i })
    if (oldRows[oldIndex].network !== row.network) changes.push({ kind: "update", index: i, row: row })
    for (var at = oldIndex + 1; at < counts.length; at += at & -at) counts[at]--
    remaining--
  }
  if (remaining > 0) changes.push({ kind: "remove", index: rows.length, count: remaining })
  return changes
}

function wifiSectionTitle(wifiNetworks, index) {
  var networks = Array.isArray(wifiNetworks) ? wifiNetworks : []
  if (index < 0 || index >= networks.length) return ""
  var net = networks[index]
  if (!net) return ""
  if (net.known && index === 0) return "KNOWN NETWORKS"
  if (!net.known && (index === 0 || (networks[index - 1] && networks[index - 1].known))) return "OTHER NETWORKS"
  return ""
}

// Open and OWE networks require no credentials.
function requiresCredentials(security, openSecurity, oweSecurity) {
  return security !== openSecurity && security !== oweSecurity
}

function canForgetNetwork(network) {
  return !!(network && network.known && !network.connected)
}

function networkFailureReason(reason, needsCredentials, reasons) {
  var r = reasons || {}
  if (needsCredentials && reason === r.NoSecrets) return "Passphrase required"
  if (needsCredentials && reason === r.WifiAuthTimeout) return "Wrong password"
  if (reason === r.WifiNetworkLost) return "Network lost"
  if (reason === r.WifiClientDisconnected) return "Disconnected"
  if (reason === r.WifiClientFailed) return "Connection failed"
  return "Failed to connect"
}

// True when a failed connect looks like a missing/wrong saved PSK.
function shouldRepromptPassphrase(reason, needsCredentials, reasons) {
  var r = reasons || {}
  if (!needsCredentials) return false
  return reason === r.NoSecrets || reason === r.WifiAuthTimeout
}

// True for a non-empty, absolute $HOME path.
function isValidHome(home) {
  return typeof home === "string" && home.length > 0 && home.charAt(0) === "/"
}

var STATE_IO_MAX_BYTES = 65536

function statePayloadFits(text) {
  if (typeof text !== "string") return false
  var bytes = 0
  for (var i = 0; i < text.length; i++) {
    var code = text.charCodeAt(i)
    if (code < 0x80) bytes++
    else if (code < 0x800) bytes += 2
    else if (code >= 0xd800 && code <= 0xdbff && i + 1 < text.length && text.charCodeAt(i + 1) >= 0xdc00 && text.charCodeAt(i + 1) <= 0xdfff) { bytes += 4; i++ }
    else bytes += 3
    if (bytes > STATE_IO_MAX_BYTES) return false
  }
  return true
}

// Reads, writes, or checks for one file in $home/.config/simulnetdevice.
// Args: mode (read|write|exists), home, name. Write content comes from
// $SIMULNETDEVICE_STATE; exists prints "1" when the file is present.
// $HOME, .config, and simulnetdevice are each entered with `cd -P`, and
// the entered directory must be owned by the user and not writable by
// group or others; later operations are relative to it. The file itself
// must be a regular, user-owned non-symlink. Reads open with
// O_NOFOLLOW|O_NONBLOCK and are size-capped; writes go to a fresh mktemp
// file that is fsynced and renamed into place, and removed if interrupted.
// Exit codes: 2 bad args, 3 unusable home, 4 I/O failure, 5 unsafe path,
// 6 over the size cap.
var STATE_IO_SCRIPT = [
  "set -o pipefail",
  "export LC_ALL=C",
  "exec 2>/dev/null",
  "mode=$1; home=$2; name=$3; max=" + STATE_IO_MAX_BYTES,
  "[[ $mode == read || $mode == write || $mode == exists ]] || exit 2",
  "[[ $name =~ ^[a-z][a-z-]*(\\.json)?$ ]] || exit 2",
  "safe_dir() { [[ -O . ]] && perm=$(stat -c %a -- .) && (( (8#$perm & 8#022) == 0 )); }",
  "safe_file() { [[ -f $name && ! -L $name && -O $name ]] && perm=$(stat -c %a -- \"$name\") && (( (8#$perm & 8#022) == 0 )); }",
  "[[ $home == /* ]] && cd -P -- \"$home\" || exit 3",
  "safe_dir || exit 5",
  "for part in .config simulnetdevice; do",
  "  if [[ ! -e $part && ! -L $part ]]; then",
  "    [[ $mode == write ]] || exit 0",
  "    mkdir -m 700 -- \"$part\" || [[ -d $part ]] || exit 4",
  "  fi",
  "  cd -P -- \"$part\" || exit 5",
  "  safe_dir || exit 5",
  "done",
  "if [[ $mode != write ]]; then",
  "  [[ -e $name || -L $name ]] || exit 0",
  "  safe_file || exit 5",
  "  if [[ $mode == exists ]]; then printf 1; exit 0; fi",
  "  encoded=$(dd if=\"$name\" iflag=nofollow,nonblock bs=$((max + 1)) count=1 status=none | base64 -w 0) || exit 5",
  "  bytes=$(printf '%s' \"$encoded\" | base64 -d | wc -c) || exit 5",
  "  (( bytes <= max )) || exit 6",
  "  printf '%s' \"$encoded\" | base64 -d || exit 5",
  "  exit 0",
  "fi",
  "data=${SIMULNETDEVICE_STATE-}",
  "(( ${#data} <= max )) || exit 6",
  "if [[ -e $name || -L $name ]]; then safe_file || exit 5; fi",
  "tmp=",
  "trap '[[ -n $tmp ]] && rm -f -- \"$tmp\"' EXIT",
  "trap 'exit 4' TERM INT HUP",
  "tmp=$(mktemp -p . \".$name.XXXXXX\") || exit 4",
  "printf '%s' \"$data\" > \"$tmp\" && sync -- \"$tmp\" && mv -fT -- \"$tmp\" \"$name\" || exit 4",
  "tmp=",
  "sync -- . || true",
  "exit 0"
].join("\n") + "\n"

function stateIoCommand(mode, home, name) {
  return ["timeout", "-k", "2", "5", "bash", "-c", STATE_IO_SCRIPT, "simulnetdevice-state", mode, home, name]
}

// label names the data ("profiles"); fileName is its file in the state dir.
function stateErrorText(code, label, fileName) {
  if (code === 0) return ""
  var file = "~/.config/simulnetdevice/" + fileName
  if (code === 3) return "Can't save " + label + ": no usable home directory ($HOME)."
  if (code === 5) return "Can't use " + file + ": it's a symlink or not a regular file, or it, its folder, ~/.config, or your home folder isn't owned by you or is writable by others."
  if (code === 6) return "Can't use " + file + ": it's larger than " + (STATE_IO_MAX_BYTES / 1024) + " KB."
  if (code === 124 || code === 137) return "Timed out reading or writing " + file + "."
  return "Couldn't read or write " + file + "."
}

function validateProfileName(name) {
  var trimmed = String(name || "").trim()
  return trimmed.length > 0 && trimmed.length <= 40
}

// One-line summary for a saved profile row, e.g. "192.168.1.50/24 -> 192.168.1.1".
function profileSummary(profile) {
  var value = profile || {}
  var address = value.address || ""
  if (address === "") return "No address set"
  var gateway = value.gateway || ""
  return gateway === "" ? address : address + " → " + gateway
}

var PROFILES_VERSION = 1
var MAX_PROFILES = 50

function stateVersionError(version, supported) {
  if (version === undefined) return ""
  if (typeof version !== "number" || !isFinite(version) || version < 1 || Math.floor(version) !== version) return "its version field is invalid"
  return version > supported ? "it was written by a newer version" : ""
}

function profileFields(p) {
  return {
    name: String(p.name).trim(),
    address: typeof p.address === "string" ? p.address : "",
    gateway: typeof p.gateway === "string" ? p.gateway : "",
    dns: typeof p.dns === "string" ? p.dns : ""
  }
}

// Decodes profiles.json. Returns { ok, profiles, error }: an empty file is
// ok with no profiles; malformed JSON, an unknown shape, an invalid or
// newer version, duplicate names, or more than MAX_PROFILES entries is
// not ok. Accepts the bare-array format.
// Entries without a string name are skipped.
function decodeProfiles(text) {
  var raw = String(text || "").trim()
  if (raw === "") return { ok: true, profiles: [], error: "" }
  var parsed
  try {
    parsed = JSON.parse(raw)
  } catch (e) {
    return { ok: false, profiles: [], error: "it isn't valid JSON" }
  }
  var list = null
  if (Array.isArray(parsed)) list = parsed
  else if (parsed && typeof parsed === "object" && Array.isArray(parsed.profiles)) {
    var versionError = stateVersionError(parsed.version, PROFILES_VERSION)
    if (versionError !== "") return { ok: false, profiles: [], error: versionError }
    list = parsed.profiles
  }
  if (!list) return { ok: false, profiles: [], error: "it isn't a list of profiles" }
  if (list.length > MAX_PROFILES) return { ok: false, profiles: [], error: "it has more than " + MAX_PROFILES + " profiles" }
  var profiles = []
  for (var i = 0; i < list.length; i++) {
    var p = list[i]
    if (p && typeof p.name === "string" && p.name.trim() !== "") {
      if (profileNameTaken(profiles, p.name)) return { ok: false, profiles: [], error: "it contains duplicate profile names" }
      profiles.push(profileFields(p))
    }
  }
  return { ok: true, profiles: profiles, error: "" }
}

function serializeProfiles(profiles) {
  var list = Array.isArray(profiles) ? profiles.filter(function(p) { return p && typeof p.name === "string" }).map(profileFields) : []
  return JSON.stringify({ version: PROFILES_VERSION, profiles: list }, null, 2)
}

// True when another profile (not at exceptIndex) already has this name,
// ignoring case and surrounding whitespace.
function profileNameTaken(profiles, name, exceptIndex) {
  var wanted = String(name || "").trim().toLowerCase()
  var list = Array.isArray(profiles) ? profiles : []
  for (var i = 0; i < list.length; i++) {
    if (i !== exceptIndex && list[i] && String(list[i].name || "").trim().toLowerCase() === wanted) return true
  }
  return false
}

var DEFAULT_PING_TARGET = "1.1.1.1"

var SETTINGS_VERSION = 1

// Decodes settings.json. Returns { ok, settings, error }: an empty file is
// ok with defaults, and an invalid individual field falls back to its own
// default; malformed JSON, a non-object, or an invalid or newer version is
// not ok.
function decodeSettings(text) {
  var result = { linkPingTargets: true, wifiPingTarget: DEFAULT_PING_TARGET, ethernetPingTarget: DEFAULT_PING_TARGET }
  var raw = String(text || "").trim()
  if (raw === "") return { ok: true, settings: result, error: "" }
  var parsed
  try {
    parsed = JSON.parse(raw)
  } catch (e) {
    return { ok: false, settings: result, error: "it isn't valid JSON" }
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return { ok: false, settings: result, error: "it isn't a settings object" }
  var versionError = stateVersionError(parsed.version, SETTINGS_VERSION)
  if (versionError !== "") return { ok: false, settings: result, error: versionError }
  if (typeof parsed.linkPingTargets === "boolean") result.linkPingTargets = parsed.linkPingTargets
  if (isValidPingTarget(parsed.wifiPingTarget)) result.wifiPingTarget = canonicalPingTarget(parsed.wifiPingTarget)
  if (isValidPingTarget(parsed.ethernetPingTarget)) result.ethernetPingTarget = canonicalPingTarget(parsed.ethernetPingTarget)
  return { ok: true, settings: result, error: "" }
}

// The settings from decodeSettings, or defaults when it isn't ok.
function loadSettings(text) {
  return decodeSettings(text).settings
}

function serializeSettings(settings) {
  var value = settings || {}
  return JSON.stringify({
    version: SETTINGS_VERSION,
    linkPingTargets: typeof value.linkPingTargets === "boolean" ? value.linkPingTargets : true,
    wifiPingTarget: canonicalPingTarget(value.wifiPingTarget) || DEFAULT_PING_TARGET,
    ethernetPingTarget: canonicalPingTarget(value.ethernetPingTarget) || DEFAULT_PING_TARGET
  }, null, 2)
}

// Message for a state file that read fine but couldn't be decoded.
function stateDecodeErrorText(label, fileName, reason) {
  return "Not using ~/.config/simulnetdevice/" + fileName + ": " + reason + ". Fix or remove it; " + label + " won't be saved until then."
}

if (typeof module !== "undefined") {
  module.exports = {
    parseKeyValue: parseKeyValue,
    linkState: linkState,
    statusText: statusText,
    wifiLinkState: wifiLinkState,
    wifiStatusText: wifiStatusText,
    wifiIconFor: wifiIconFor,
    bandLabel: bandLabel,
    nmStateCode: nmStateCode,
    nmStateLabel: nmStateLabel,
    isKnownBand: isKnownBand,
    knownBands: knownBands,
    bandCommand: bandCommand,
    bandStatusCommand: bandStatusCommand,
    bandCheck: bandCheck,
    formatSpeed: formatSpeed,
    firstValue: firstValue,
    isManualMethod: isManualMethod,
    staticFormDefaults: staticFormDefaults,
    parseIpv4: parseIpv4,
    parseCidr: parseCidr,
    isValidCidr: isValidCidr,
    isValidIpv4: isValidIpv4,
    validateStaticFields: validateStaticFields,
    canApplyStatic: canApplyStatic,
    pingTargetError: pingTargetError,
    isValidPingTarget: isValidPingTarget,
    canonicalPingTarget: canonicalPingTarget,
    normalizeDns: normalizeDns,
    throughputState: throughputState,
    pingLatencyState: pingLatencyState,
    pingPacketLossPercent: pingPacketLossPercent,
    isSustainedPingLoss: isSustainedPingLoss,
    formatBytes: formatBytes,
    formatRate: formatRate,
    formatPingLatency: formatPingLatency,
    formatPacketLoss: formatPacketLoss,
    PRIMARY_METRIC: PRIMARY_METRIC,
    SECONDARY_METRIC: SECONDARY_METRIC,
    AUTO_METRIC: AUTO_METRIC,
    parseDefaultRoutes: parseDefaultRoutes,
    primaryInterface: primaryInterface,
    conflictCheckCommand: conflictCheckCommand,
    isCustomMetric: isCustomMetric,
    configuredMetricText: configuredMetricText,
    acceptStatus: acceptStatus,
    primaryIpv4: primaryIpv4,
    defaultGateway: defaultGateway,
    ethernetStatusCommand: ethernetStatusCommand,
    wifiStatusCommand: wifiStatusCommand,
    routeCommand: routeCommand,
    connectDeviceCommand: connectDeviceCommand,
    disconnectDeviceCommand: disconnectDeviceCommand,
    reconnectCommand: reconnectCommand,
    applyProfileCommand: applyProfileCommand,
    ipv4ChangeSet: ipv4ChangeSet,
    ipv4Snapshot: ipv4Snapshot,
    routeMetricCommand: routeMetricCommand,
    summarizeOutput: summarizeOutput,
    mutationErrorText: mutationErrorText,
    queueEmpty: queueEmpty,
    queueBusyTargets: queueBusyTargets,
    queueEnqueue: queueEnqueue,
    queueNext: queueNext,
    queueFinish: queueFinish,
    wifiRow: wifiRow,
    wifiRows: wifiRows,
    sortWifiRows: sortWifiRows,
    wifiRowChanges: wifiRowChanges,
    wifiSectionTitle: wifiSectionTitle,
    requiresCredentials: requiresCredentials,
    canForgetNetwork: canForgetNetwork,
    networkFailureReason: networkFailureReason,
    shouldRepromptPassphrase: shouldRepromptPassphrase,
    isValidHome: isValidHome,
    STATE_IO_MAX_BYTES: STATE_IO_MAX_BYTES,
    stateIoCommand: stateIoCommand,
    statePayloadFits: statePayloadFits,
    stateErrorText: stateErrorText,
    validateProfileName: validateProfileName,
    profileSummary: profileSummary,
    MAX_PROFILES: MAX_PROFILES,
    decodeProfiles: decodeProfiles,
    serializeProfiles: serializeProfiles,
    profileNameTaken: profileNameTaken,
    DEFAULT_PING_TARGET: DEFAULT_PING_TARGET,
    decodeSettings: decodeSettings,
    loadSettings: loadSettings,
    stateDecodeErrorText: stateDecodeErrorText,
    serializeSettings: serializeSettings
  }
}
