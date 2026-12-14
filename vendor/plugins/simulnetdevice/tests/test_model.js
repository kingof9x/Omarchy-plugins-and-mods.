// Plain-node tests for Model.js's pure functions. No framework, no deps --
// run with `node tests/test_model.js` or `make test`.

var assert = require("assert")
var M = require("../Model.js")

var passed = 0
var failed = 0

function test(name, fn) {
  try {
    fn()
    passed++
  } catch (e) {
    failed++
    console.error("FAIL: " + name)
    console.error("  " + (e && e.message ? e.message : e))
  }
}

// ---- parseKeyValue ----

test("parseKeyValue splits tab-separated lines", function() {
  var out = M.parseKeyValue("state\t100 (connected)\niface\teth0\n")
  assert.strictEqual(out.state, "100 (connected)")
  assert.strictEqual(out.iface, "eth0")
})

test("parseKeyValue ignores lines with no tab and blank lines", function() {
  var out = M.parseKeyValue("no-tab-here\n\nkey\tvalue")
  assert.deepStrictEqual(out, { key: "value" })
})

// ---- linkState / statusText ----

test("linkState: no adapter", function() {
  assert.strictEqual(M.linkState({ state: "no-device" }), "no-device")
})

test("linkState: cable unplugged", function() {
  assert.strictEqual(M.linkState({ carrier: "0" }), "no-cable")
})

test("linkState: cable in but not yet connected", function() {
  assert.strictEqual(M.linkState({ carrier: "1", nmstate: "40 (ip-config)" }), "connecting")
})

test("linkState: connected", function() {
  assert.strictEqual(M.linkState({ carrier: "1", nmstate: "100 (connected)" }), "connected")
})

test("statusText maps every linkState value", function() {
  assert.strictEqual(M.statusText("no-device"), "No Ethernet adapter")
  assert.strictEqual(M.statusText("no-cable"), "No cable connected")
  assert.strictEqual(M.statusText("connecting"), "Cable connected")
  assert.strictEqual(M.statusText("connected"), "Connected")
})

test("nmStateLabel: maps NetworkManager device states, unknown is empty", function() {
  assert.strictEqual(M.nmStateLabel("70 (connecting (getting IP configuration))"), "Getting an IP address…")
  assert.strictEqual(M.nmStateLabel("120 (failed)"), "Connection failed")
  assert.strictEqual(M.nmStateLabel("10 (unmanaged)"), "Not managed by NetworkManager")
  assert.strictEqual(M.nmStateLabel("55 (something)"), "")
  assert.strictEqual(M.nmStateLabel(""), "")
  assert.strictEqual(M.nmStateCode("100 (connected)"), 100)
  assert.strictEqual(M.nmStateCode("10 (unmanaged)"), 10)
})

test("linkState: 10 (unmanaged) is not mistaken for connected", function() {
  assert.strictEqual(M.linkState({ carrier: "1", nmstate: "10 (unmanaged)" }), "connecting")
  assert.strictEqual(M.wifiLinkState({ nmstate: "1000" }, true), "disconnected")
})

test("statusText / wifiStatusText: add the NetworkManager state while not connected", function() {
  assert.strictEqual(M.statusText("connecting", "70 (connecting (getting IP configuration))"), "Cable connected · Getting an IP address…")
  assert.strictEqual(M.statusText("connecting", "30 (disconnected)"), "Cable connected · Disconnected")
  assert.strictEqual(M.wifiStatusText("disconnected", "60 (connecting (need authentication))"), "Waiting for credentials…")
  assert.strictEqual(M.wifiStatusText("disconnected", "30 (disconnected)"), "Not connected")
  assert.strictEqual(M.wifiStatusText("disconnected", ""), "Not connected")
  assert.strictEqual(M.wifiStatusText("connected", "100 (connected)"), "Connected")
})

// ---- formatSpeed ----

test("formatSpeed: Mbit/s under 1000", function() {
  assert.strictEqual(M.formatSpeed("100"), "100 Mbit/s")
})

test("formatSpeed: whole Gbit/s", function() {
  assert.strictEqual(M.formatSpeed("1000"), "1 Gbit/s")
})

test("formatSpeed: fractional Gbit/s", function() {
  assert.strictEqual(M.formatSpeed("2500"), "2.5 Gbit/s")
})

test("formatSpeed: invalid/negative yields empty string", function() {
  assert.strictEqual(M.formatSpeed("-1"), "")
  assert.strictEqual(M.formatSpeed("not-a-number"), "")
})

// ---- static IPv4 form ----

test("isManualMethod", function() {
  assert.strictEqual(M.isManualMethod("manual"), true)
  assert.strictEqual(M.isManualMethod("auto"), false)
  assert.strictEqual(M.isManualMethod(undefined), false)
})

test("staticFormDefaults: manual profile keeps every IPv4 address", function() {
  var out = M.staticFormDefaults({
    method: "manual",
    cfg_address: "10.0.0.5/24, 10.0.0.6/24",
    cfg_gateway: "10.0.0.1",
    cfg_dns: "1.1.1.1,8.8.8.8"
  })
  assert.deepStrictEqual(out, { address: "10.0.0.5/24,10.0.0.6/24", gateway: "10.0.0.1", dns: "1.1.1.1,8.8.8.8" })
})

test("staticFormDefaults: auto profile seeds from the live DHCP lease", function() {
  var out = M.staticFormDefaults({ method: "auto", ip: "192.168.1.20", prefix: "24", gateway: "192.168.1.1" })
  assert.deepStrictEqual(out, { address: "192.168.1.20/24", gateway: "192.168.1.1", dns: "" })
})

test("isValidCidr / isValidIpv4", function() {
  assert.strictEqual(M.isValidCidr("192.168.1.1/24"), true)
  assert.strictEqual(M.isValidCidr("192.168.1.1"), false)
  assert.strictEqual(M.isValidIpv4("192.168.1.1"), true)
  assert.strictEqual(M.isValidIpv4("192.168.1.1/24"), false)
})

test("canApplyStatic: address required, gateway optional but validated", function() {
  assert.strictEqual(M.canApplyStatic({ address: "10.0.0.5/24" }), true)
  assert.strictEqual(M.canApplyStatic({ address: "10.0.0.5/24", gateway: "10.0.0.1" }), true)
  assert.strictEqual(M.canApplyStatic({ address: "10.0.0.5/24", gateway: "not-an-ip" }), false)
  assert.strictEqual(M.canApplyStatic({ address: "" }), false)
})

test("parseIpv4: rejects out-of-range octets, leading zeros, and wrong shapes", function() {
  assert.strictEqual(M.parseIpv4(" 10.0.0.1 "), "10.0.0.1")
  assert.strictEqual(M.parseIpv4("0.0.0.0"), "0.0.0.0")
  assert.strictEqual(M.parseIpv4("255.255.255.255"), "255.255.255.255")
  ;["300.1.1.1", "256.0.0.1", "010.001.001.001", "1.1.1", "1.1.1.1.1", "1..1.1", "a.b.c.d", "1.1.1.1/24", "", undefined, null, "+1.1.1.1", "1.1.1.-1"].forEach(function(v) {
    assert.strictEqual(M.parseIpv4(v), "", String(v))
  })
})

test("parseCidr: prefix 0-32 without leading zeros", function() {
  assert.deepStrictEqual(M.parseCidr("192.168.1.5/24"), { address: "192.168.1.5", prefix: 24 })
  assert.strictEqual(M.parseCidr("999.999.999.999/99"), null)
  assert.strictEqual(M.parseCidr("10.0.0.1/33"), null)
  assert.strictEqual(M.parseCidr("10.0.0.1/024"), null)
  assert.strictEqual(M.parseCidr("10.0.0.1/"), null)
  assert.strictEqual(M.parseCidr("10.0.0.1"), null)
})

test("validateStaticFields: accepts a normal static config and canonicalizes it", function() {
  var r = M.validateStaticFields({ address: " 192.168.1.50/24 ", gateway: "192.168.1.1 ", dns: "1.1.1.1  8.8.8.8" })
  assert.strictEqual(r.valid, true)
  assert.deepStrictEqual(r.canonical, { address: "192.168.1.50/24", gateway: "192.168.1.1", dns: "1.1.1.1,8.8.8.8" })
})

test("validateStaticFields: several addresses round-trip, gateway may sit in any of them", function() {
  var r = M.validateStaticFields({ address: "10.0.0.5/24, 172.16.0.5/16", gateway: "172.16.0.1" })
  assert.strictEqual(r.valid, true)
  assert.strictEqual(r.canonical.address, "10.0.0.5/24,172.16.0.5/16")
})

test("validateStaticFields: each field reports its own message", function() {
  var r = M.validateStaticFields({ address: "256.0.0.1/33", gateway: "x", dns: "1.1.1.1 nope" })
  assert.strictEqual(r.valid, false)
  assert.notStrictEqual(r.errors.address, "")
  assert.notStrictEqual(r.errors.gateway, "")
  assert.notStrictEqual(r.errors.dns, "")
})

test("validateStaticFields: rejects unusable host addresses", function() {
  ;["0.1.2.3/8", "127.0.0.2/8", "224.0.0.5/24", "255.255.255.255/32", "192.168.1.0/24", "192.168.1.255/24", "10.0.0.1/0", "10.0.0.1"].forEach(function(a) {
    assert.strictEqual(M.validateStaticFields({ address: a }).valid, false, a)
  })
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.0/31" }).valid, true)
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.7/32" }).valid, true)
})

test("validateStaticFields: gateway must be inside the subnet and not the host itself", function() {
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.5/24", gateway: "10.0.1.1" }).valid, false)
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.5/24", gateway: "10.0.0.5" }).valid, false)
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.5/24", gateway: "10.0.0.1" }).valid, true)
})

test("validateStaticFields: gateways must be usable hosts in a matching subnet", function() {
  ;["192.168.1.0", "192.168.1.255"].forEach(function(gateway) {
    var check = M.validateStaticFields({ address: "192.168.1.50/24", gateway: gateway })
    assert.strictEqual(check.valid, false)
    assert.match(check.errors.gateway, /network or broadcast/)
  })
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.0/31", gateway: "10.0.0.1" }).valid, true)
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.1/31", gateway: "10.0.0.0" }).valid, true)
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.7/32", gateway: "10.0.0.7" }).valid, false)
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.7/32", gateway: "10.0.0.8" }).valid, false)
})

test("validateStaticFields: gateways may use any compatible prefix", function() {
  assert.strictEqual(M.validateStaticFields({ address: "192.168.1.50/24,192.168.2.50/16", gateway: "192.168.1.255" }).valid, true)
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.5/24,192.168.1.50/24", gateway: "192.168.1.255" }).valid, false)
})

test("validateStaticFields: DNS allows a local resolver but not multicast", function() {
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.5/24", dns: "127.0.0.53" }).valid, true)
  assert.strictEqual(M.validateStaticFields({ address: "10.0.0.5/24", dns: "224.0.0.251" }).valid, false)
})

test("pingTargetError / canonicalPingTarget", function() {
  assert.strictEqual(M.pingTargetError("1.1.1.1"), "")
  assert.strictEqual(M.canonicalPingTarget(" 9.9.9.9 "), "9.9.9.9")
  ;["", "300.1.1.1", "0.0.0.0", "127.0.0.1", "224.0.0.1", "255.255.255.255", "010.1.1.1"].forEach(function(v) {
    assert.notStrictEqual(M.pingTargetError(v), "", v)
    assert.strictEqual(M.canonicalPingTarget(v), "", v)
  })
})

test("normalizeDns: collapses whitespace/comma separators", function() {
  assert.strictEqual(M.normalizeDns("1.1.1.1, 8.8.8.8   9.9.9.9"), "1.1.1.1,8.8.8.8,9.9.9.9")
  assert.strictEqual(M.normalizeDns("  "), "")
})

// ---- Wi-Fi state ----

test("wifiLinkState", function() {
  assert.strictEqual(M.wifiLinkState({ state: "no-device" }, true), "no-device")
  assert.strictEqual(M.wifiLinkState({}, false), "disabled")
  assert.strictEqual(M.wifiLinkState({ nmstate: "100 (connected)" }, true), "connected")
  assert.strictEqual(M.wifiLinkState({ nmstate: "30 (disconnected)" }, true), "disconnected")
})

test("bandLabel", function() {
  assert.strictEqual(M.bandLabel("auto"), "Auto")
  assert.strictEqual(M.bandLabel(""), "Auto")
  assert.strictEqual(M.bandLabel("5"), "5 GHz")
})

test("knownBands / isKnownBand: only auto, 2.4, 5, 6", function() {
  assert.deepStrictEqual(M.knownBands("2.4 5 6 7 ;rm auto"), ["2.4", "5", "6"])
  assert.strictEqual(M.isKnownBand("5"), true)
  assert.strictEqual(M.isKnownBand("--help"), false)
  assert.deepStrictEqual(M.bandCommand("5", "wlan0", "W-1").slice(-3), ["5", "wlan0", "W-1"])
})

// ---- throughputState ----

test("throughputState: first sample for an interface resets rather than spiking", function() {
  var out = M.throughputState(null, { iface: "eth0", rx_bytes: "1000", tx_bytes: "500" }, 1000)
  assert.strictEqual(out.downloadRate, 0)
  assert.strictEqual(out.uploadRate, 0)
  assert.strictEqual(out.prevRxBytes, 1000)
})

test("throughputState: computes rate as bytes over elapsed seconds", function() {
  var first = M.throughputState(null, { iface: "eth0", rx_bytes: "1000", tx_bytes: "500" }, 1000)
  var second = M.throughputState(first, { iface: "eth0", rx_bytes: "3000", tx_bytes: "1500" }, 1002)
  assert.strictEqual(second.downloadRate, 1000) // (3000-1000)/2s
  assert.strictEqual(second.uploadRate, 500)
})

test("throughputState: switching interfaces resets instead of computing a bogus delta", function() {
  var first = M.throughputState(null, { iface: "eth0", rx_bytes: "1000", tx_bytes: "500" }, 1000)
  var switched = M.throughputState(first, { iface: "wlan0", rx_bytes: "50", tx_bytes: "10" }, 1002)
  assert.strictEqual(switched.downloadRate, 0)
  assert.strictEqual(switched.prevIface, "wlan0")
})

test("throughputState: never reports a negative rate on counter reset", function() {
  var first = M.throughputState(null, { iface: "eth0", rx_bytes: "5000", tx_bytes: "5000" }, 1000)
  var dropped = M.throughputState(first, { iface: "eth0", rx_bytes: "10", tx_bytes: "10" }, 1001)
  assert.strictEqual(dropped.downloadRate, 0)
  assert.strictEqual(dropped.uploadRate, 0)
})

// ---- ping / sustained loss ----

test("pingLatencyState: appends samples and caps the window, dropping the oldest", function() {
  var state = null
  state = M.pingLatencyState(state, { internet_ping_ms: "10" }, 3, 3)
  state = M.pingLatencyState(state, { internet_ping_ms: "20" }, 3, 3)
  state = M.pingLatencyState(state, { internet_ping_ms: "bad" }, 3, 3) // a failed ping records null
  assert.deepStrictEqual(state.internetPingSamples, [10, 20, null])
  state = M.pingLatencyState(state, { internet_ping_ms: "30" }, 3, 3) // window is full; oldest (10) drops
  assert.deepStrictEqual(state.internetPingSamples, [20, null, 30])
})

test("pingLatencyState: averages ignore lost samples; loss% counts them", function() {
  var state = null
  state = M.pingLatencyState(state, { internet_ping_ms: "20" }, 3, 3)
  state = M.pingLatencyState(state, { internet_ping_ms: "bad" }, 3, 3)
  state = M.pingLatencyState(state, { internet_ping_ms: "30" }, 3, 3)
  assert.strictEqual(state.internetPingLatency, 25) // (20+30)/2, null excluded
  assert.strictEqual(state.internetPingPacketLoss, 33) // 1 of 3 lost
})

test("pingPacketLossPercent", function() {
  assert.strictEqual(M.pingPacketLossPercent([]), 0)
  assert.strictEqual(M.pingPacketLossPercent([1, null, null, null]), 75)
})

test("isSustainedPingLoss: only the most recent `threshold` samples matter", function() {
  // Lost 3 in a row, then one success -- not sustained anymore.
  assert.strictEqual(M.isSustainedPingLoss([null, null, null, 12], 3), false)
  // Most recent 3 are all lost, regardless of older history.
  assert.strictEqual(M.isSustainedPingLoss([12, null, null, null], 3), true)
})

test("isSustainedPingLoss: fewer samples than the threshold is never sustained", function() {
  assert.strictEqual(M.isSustainedPingLoss([null, null], 5), false)
})

// ---- formatting ----

test("formatBytes: unit boundaries", function() {
  assert.strictEqual(M.formatBytes(500), "500 B")
  assert.strictEqual(M.formatBytes(2048), "2.0 KB")
  assert.strictEqual(M.formatBytes(5 * 1024 * 1024), "5.0 MB")
  assert.strictEqual(M.formatBytes(2 * 1024 * 1024 * 1024), "2.00 GB")
})

test("formatPingLatency", function() {
  assert.strictEqual(M.formatPingLatency(5, false), "--")
  assert.strictEqual(M.formatPingLatency(-1, true), "Timeout")
  assert.strictEqual(M.formatPingLatency(5.4, true), "5.4 ms")
  assert.strictEqual(M.formatPingLatency(42.6, true), "43 ms")
})

test("formatPacketLoss", function() {
  assert.strictEqual(M.formatPacketLoss(0, false), "--")
  assert.strictEqual(M.formatPacketLoss(0, true), "0%")
  assert.strictEqual(M.formatPacketLoss(37, true), "37%")
})

// ---- default routes / primary ----

test("parseDefaultRoutes: reads dev/metric/gateway, treats a missing metric as 0", function() {
  var routes = M.parseDefaultRoutes('[{"dst":"default","gateway":"10.0.0.1","dev":"eth0","metric":100},{"dst":"default","dev":"wlan0"}]')
  assert.deepStrictEqual(routes, [{ dev: "eth0", metric: 100, gateway: "10.0.0.1" }, { dev: "wlan0", metric: 0, gateway: "" }])
  assert.deepStrictEqual(M.parseDefaultRoutes("not json"), [])
  assert.deepStrictEqual(M.parseDefaultRoutes(""), [])
})

test("primaryInterface: lower IPv4 default-route metric wins", function() {
  var v4 = [{ dev: "eth0", metric: 100 }, { dev: "wlan0", metric: 600 }]
  assert.deepStrictEqual(M.primaryInterface(v4, [], "wlan0", "eth0"), { iface: "eth0", family: "ipv4", tie: false })
})

test("primaryInterface: only one interface with a default route is primary", function() {
  assert.strictEqual(M.primaryInterface([{ dev: "wlan0", metric: 600 }], [], "wlan0", "eth0").iface, "wlan0")
})

test("primaryInterface: equal metrics are a tie, not a winner", function() {
  var r = M.primaryInterface([{ dev: "eth0", metric: 100 }, { dev: "wlan0", metric: 100 }], [], "wlan0", "eth0")
  assert.deepStrictEqual(r, { iface: "", family: "ipv4", tie: true })
})

test("primaryInterface: falls back to IPv6 when neither has an IPv4 default route", function() {
  var r = M.primaryInterface([], [{ dev: "wlan0", metric: 600 }, { dev: "eth0", metric: 100 }], "wlan0", "eth0")
  assert.deepStrictEqual(r, { iface: "eth0", family: "ipv6", tie: false })
})

test("primaryInterface: no default routes means no primary", function() {
  assert.deepStrictEqual(M.primaryInterface([{ dev: "tun0", metric: 50 }], [], "wlan0", "eth0"), { iface: "", family: "", tie: false })
})

test("isCustomMetric: 0 and up are pinned, -1/empty are automatic", function() {
  assert.strictEqual(M.isCustomMetric("0"), true)
  assert.strictEqual(M.isCustomMetric("600"), true)
  assert.strictEqual(M.isCustomMetric("-1"), false)
  assert.strictEqual(M.isCustomMetric(""), false)
  assert.strictEqual(M.isCustomMetric(undefined), false)
})

// ---- status snapshots ----

test("acceptStatus: requires exit 0 and the end sentinel", function() {
  assert.deepStrictEqual(M.acceptStatus("iface\teth0\nend\t1\n", 0), { iface: "eth0" })
  assert.strictEqual(M.acceptStatus("iface\teth0\n", 0), null)
  assert.strictEqual(M.acceptStatus("iface\teth0\nend\t1\n", 124), null)
  assert.strictEqual(M.acceptStatus("", 0), null)
})

test("primaryIpv4: prefers a dynamic address, else the first", function() {
  var json = JSON.stringify([{ addr_info: [
    { family: "inet", local: "10.0.0.9", prefixlen: 24 },
    { family: "inet", local: "10.0.0.20", prefixlen: 24, dynamic: true }
  ] }])
  assert.deepStrictEqual(M.primaryIpv4(json), { ip: "10.0.0.20", prefix: "24" })
  assert.deepStrictEqual(M.primaryIpv4('[{"addr_info":[{"family":"inet","local":"10.0.0.9","prefixlen":16}]}]'), { ip: "10.0.0.9", prefix: "16" })
  assert.deepStrictEqual(M.primaryIpv4("[]"), { ip: "", prefix: "" })
  assert.deepStrictEqual(M.primaryIpv4("garbage"), { ip: "", prefix: "" })
})

test("defaultGateway: lowest-metric default route's gateway", function() {
  assert.strictEqual(M.defaultGateway('[{"dst":"default","gateway":"10.0.0.2","metric":200},{"dst":"default","gateway":"10.0.0.1","protocol":"dhcp","metric":100}]'), "10.0.0.1")
  assert.strictEqual(M.defaultGateway("[]"), "")
})

test("throughputState: uses the sample's own sample_time over the passed clock", function() {
  var first = M.throughputState(null, { iface: "eth0", rx_bytes: "1000", tx_bytes: "0", sample_time: "500.00" }, 99999)
  var second = M.throughputState(first, { iface: "eth0", rx_bytes: "5000", tx_bytes: "0", sample_time: "504.00" }, 1)
  assert.strictEqual(second.downloadRate, 1000)
})

test("throughputState: a backwards or over-an-hour gap restarts the baseline", function() {
  var first = M.throughputState(null, { iface: "eth0", rx_bytes: "1000", tx_bytes: "0", sample_time: "500" }, 0)
  var back = M.throughputState(first, { iface: "eth0", rx_bytes: "9000", tx_bytes: "0", sample_time: "400" }, 0)
  assert.strictEqual(back.downloadRate, 0)
  assert.strictEqual(back.prevSampleTime, 400)
  var gap = M.throughputState(first, { iface: "eth0", rx_bytes: "9000", tx_bytes: "0", sample_time: "5000" }, 0)
  assert.strictEqual(gap.downloadRate, 0)
})

test("throughputState: a repeated sample time keeps the previous rate", function() {
  var a = M.throughputState(null, { iface: "eth0", rx_bytes: "0", tx_bytes: "0", sample_time: "10" }, 0)
  var b = M.throughputState(a, { iface: "eth0", rx_bytes: "2000", tx_bytes: "0", sample_time: "12" }, 0)
  var c = M.throughputState(b, { iface: "eth0", rx_bytes: "2000", tx_bytes: "0", sample_time: "12" }, 0)
  assert.strictEqual(c.downloadRate, 1000)
})

test("throughputState: a sample missing a byte counter is ignored, not a spike", function() {
  var prev = { prevIface: "eth0", prevRxBytes: 1000, prevTxBytes: 500, prevSampleTime: 10, downloadRate: 5, uploadRate: 2 }
  var skipped = M.throughputState(prev, { iface: "eth0", tx_bytes: "600" }, 13)
  assert.deepStrictEqual(skipped, prev)
  var next = M.throughputState(skipped, { iface: "eth0", rx_bytes: "4000", tx_bytes: "800" }, 13)
  assert.strictEqual(next.downloadRate, 1000)
})

// ---- IPv4 change sets ----

var manualInfo = { method: "manual", cfg_address: "10.0.0.5/24", cfg_gateway: "10.0.0.1", cfg_dns: "1.1.1.1" }

test("ipv4ChangeSet: DHCP on a DHCP profile changes nothing", function() {
  assert.deepStrictEqual(M.ipv4ChangeSet({ method: "auto" }, "auto", {}), [])
})

test("ipv4ChangeSet: DHCP clears addresses and gateway but leaves DNS alone", function() {
  assert.deepStrictEqual(M.ipv4ChangeSet(manualInfo, "auto", {}), ["ipv4.method", "auto", "ipv4.addresses", "", "ipv4.gateway", ""])
})

test("ipv4ChangeSet: static identical to the live profile changes nothing", function() {
  assert.deepStrictEqual(M.ipv4ChangeSet(manualInfo, "manual", { address: "10.0.0.5/24", gateway: "10.0.0.1", dns: "1.1.1.1" }), [])
})

test("ipv4ChangeSet: static writes only the fields that differ", function() {
  assert.deepStrictEqual(M.ipv4ChangeSet(manualInfo, "manual", { address: "10.0.0.5/24", gateway: "10.0.0.254", dns: "1.1.1.1" }),
    ["ipv4.gateway", "10.0.0.254"])
})

test("ipv4ChangeSet: switching DHCP -> static writes method, addresses, gateway", function() {
  assert.deepStrictEqual(M.ipv4ChangeSet({ method: "auto" }, "manual", { address: "10.0.0.5/24" }),
    ["ipv4.method", "manual", "ipv4.addresses", "10.0.0.5/24", "ipv4.gateway", ""])
})

test("ipv4ChangeSet: an invalid draft yields nothing to apply", function() {
  assert.deepStrictEqual(M.ipv4ChangeSet({ method: "auto" }, "manual", { address: "300.0.0.1/24" }), [])
})

test("ipv4Snapshot: restores every field ipv4ChangeSet can touch, all addresses included", function() {
  var snap = M.ipv4Snapshot({ method: "manual", cfg_address: "10.0.0.5/24, 10.0.0.6/24", cfg_gateway: "10.0.0.1", cfg_dns: "1.1.1.1, 9.9.9.9" })
  assert.deepStrictEqual(snap, ["ipv4.method", "manual", "ipv4.addresses", "10.0.0.5/24,10.0.0.6/24", "ipv4.gateway", "10.0.0.1", "ipv4.dns", "1.1.1.1,9.9.9.9"])
})

test("mutationErrorText: names the stage that failed", function() {
  assert.ok(M.mutationErrorText(124, "").indexOf("Timed out") === 0)
  assert.ok(M.mutationErrorText(11, "Error: Connection activation failed: x\n").indexOf("Settings saved, but activating") === 0)
  assert.ok(M.mutationErrorText(11, "Error: Connection activation failed: x\n").indexOf("Error: Connection activation failed: x") !== -1)
  assert.strictEqual(M.mutationErrorText(1, ""), "Failed (exit 1)")
})

test("summarizeOutput: picks the Error: line and caps length", function() {
  assert.strictEqual(M.summarizeOutput("noise\nError: bad thing\nmore\n"), "Error: bad thing")
  assert.strictEqual(M.summarizeOutput(new Array(400).join("x")).length, 200)
})

// ---- mutation queue ----

test("queue: one target can't be queued twice; other targets can", function() {
  var r1 = M.queueEnqueue(M.queueEmpty(), { targets: ["ethernet"], kind: "apply", command: ["x"] })
  assert.strictEqual(r1.id, 1)
  assert.strictEqual(M.queueEnqueue(r1.state, { targets: ["ethernet"], command: ["y"] }).id, 0)
  var r2 = M.queueEnqueue(r1.state, { targets: ["wifi"], command: ["y"] })
  assert.strictEqual(r2.id, 2)
  assert.deepStrictEqual(M.queueBusyTargets(r2.state), ["ethernet", "wifi"])
})

test("queue: a two-target item is refused while either target is busy", function() {
  var r1 = M.queueEnqueue(M.queueEmpty(), { targets: ["wifi"], command: ["x"] })
  assert.strictEqual(M.queueEnqueue(r1.state, { targets: ["wifi", "ethernet"], command: ["y"] }).id, 0)
})

test("queue: runs in order, one at a time", function() {
  var s = M.queueEnqueue(M.queueEmpty(), { targets: ["a"], command: ["1"] }).state
  s = M.queueEnqueue(s, { targets: ["b"], command: ["2"] }).state
  s = M.queueNext(s)
  assert.strictEqual(s.current.id, 1)
  assert.strictEqual(M.queueNext(s), s)
  s = M.queueNext(M.queueFinish(s, 1))
  assert.strictEqual(s.current.id, 2)
})

test("queue: a finish for any id but the running one is ignored", function() {
  var s = M.queueNext(M.queueEnqueue(M.queueEmpty(), { targets: ["a"], command: ["1"] }).state)
  assert.strictEqual(M.queueFinish(s, 7), s)
  assert.strictEqual(M.queueFinish(s, 1).current, null)
})

test("queue: refuses an item with no targets or command", function() {
  assert.strictEqual(M.queueEnqueue(M.queueEmpty(), { targets: [], command: ["x"] }).id, 0)
  assert.strictEqual(M.queueEnqueue(M.queueEmpty(), { targets: ["a"] }).id, 0)
})

// ---- network scripts against stub nmcli/ip/ping ----
// Each stub logs its argv to $STUB_DIR/log and answers from
// $STUB_DIR/config.json: the first { cmd, match, code, out } whose regex
// matches the space-joined args wins; otherwise exit 0 with no output.

var nodeFs = require("fs")
var nodeOs = require("os")
var nodePath = require("path")
var nodeChild = require("child_process")

var stubDirs = []
function makeStubs(responses) {
  var dir = nodeFs.mkdtempSync(nodePath.join(nodeOs.tmpdir(), "simulnetdevice-stub-"))
  stubDirs.push(dir)
  var stub = [
    "#!/usr/bin/env node",
    "var fs = require('fs'), path = require('path')",
    "var dir = process.env.STUB_DIR, cmd = path.basename(process.argv[1]), args = process.argv.slice(2)",
    "fs.appendFileSync(path.join(dir, 'log'), JSON.stringify([cmd].concat(args)) + '\\n')",
    "var cfg = JSON.parse(fs.readFileSync(path.join(dir, 'config.json'), 'utf8'))",
    "var joined = args.join(' ')",
    "for (var i = 0; i < cfg.length; i++) {",
    "  var r = cfg[i]",
    "  if (r.cmd === cmd && new RegExp(r.match).test(joined)) {",
    "    if (r.sequence) {",
    "      var counter = path.join(dir, 'count-' + i), at = fs.existsSync(counter) ? Number(fs.readFileSync(counter, 'utf8')) : 0",
    "      fs.writeFileSync(counter, String(at + 1)); r = r.sequence[Math.min(at, r.sequence.length - 1)]",
    "    }",
    "    process.stdout.write(r.out || ''); process.exit(r.code || 0)",
    "  }",
    "}",
    "process.exit(0)"
  ].join("\n") + "\n"
  ;["nmcli", "ip", "ping", "omarchy-network-band"].forEach(function(name) {
    nodeFs.writeFileSync(nodePath.join(dir, name), stub, { mode: 0o755 })
  })
  nodeFs.writeFileSync(nodePath.join(dir, "config.json"), JSON.stringify(responses))
  return dir
}

function runStubbed(dir, argv) {
  var env = Object.assign({}, process.env, { PATH: dir + ":" + process.env.PATH, STUB_DIR: dir })
  var r = nodeChild.spawnSync(argv[0], argv.slice(1), { env: env, encoding: "utf8" })
  var logText = nodeFs.existsSync(nodePath.join(dir, "log")) ? nodeFs.readFileSync(nodePath.join(dir, "log"), "utf8") : ""
  var calls = logText.split("\n").filter(Boolean).map(function(l) { return JSON.parse(l) })
  return { code: r.status, out: r.stdout, calls: calls, nmcli: calls.filter(function(c) { return c[0] === "nmcli" }).map(function(c) { return c.slice(1).join(" ") }) }
}

var emptyWiredRestrictions = { cmd: "nmcli", match: "^-g connection.master,", out: "\n\n" }

// "lo" exists on every Linux host, so the scripts' /sys reads work.
var activeEthernet = [
  { cmd: "nmcli", match: "^-g GENERAL.STATE,GENERAL.CON-UUID device show lo$", out: "100 (connected)\nU-1\n" },
  { cmd: "nmcli", match: "^-g ipv4.method.* connection show uuid U-1$", out: "manual\n10.0.0.5/24, 10.0.0.6/24\n10.0.0.1\n1.1.1.1\n100\n-1\nOffice\\: LAN\n" },
  { cmd: "ip", match: "^-4 -j addr show dev lo$", out: '[{"addr_info":[{"family":"inet","local":"10.0.0.5","prefixlen":24}]}]\n' },
  { cmd: "ip", match: "^-4 -j route show default dev lo$", out: '[{"dst":"default","gateway":"10.0.0.1","metric":100}]\n' },
  { cmd: "ping", match: "", out: "64 bytes from 1.1.1.1: icmp_seq=1 ttl=57 time=12.3 ms\n" }
]

test("ethernet status: active profile is reported by UUID with its IPv4 config", function() {
  var r = runStubbed(makeStubs(activeEthernet), M.ethernetStatusCommand("lo", true, "1.1.1.1"))
  var info = M.acceptStatus(r.out, r.code)
  assert.ok(info, r.out)
  assert.strictEqual(info.uuid, "U-1")
  assert.strictEqual(info.active, "1")
  assert.strictEqual(info.connection, "Office: LAN")
  assert.strictEqual(info.method, "manual")
  assert.strictEqual(info.cfg_address, "10.0.0.5/24, 10.0.0.6/24")
  assert.strictEqual(info.route_metric4, "100")
  assert.strictEqual(info.internet_ping_ms, "12.3")
  assert.strictEqual(M.primaryIpv4(info.addr_json).ip, "10.0.0.5")
  assert.strictEqual(M.defaultGateway(info.route_json), "10.0.0.1")
  assert.ok(info.rx_bytes !== undefined && info.tx_bytes !== undefined)
})

test("ethernet status: skips the ping while closed", function() {
  var r = runStubbed(makeStubs(activeEthernet), M.ethernetStatusCommand("lo", false, "1.1.1.1"))
  assert.strictEqual(M.acceptStatus(r.out, r.code).internet_ping_ms, undefined)
  assert.strictEqual(r.calls.filter(function(c) { return c[0] === "ping" }).length, 0)
})

test("ping status: an unanswered echo is a lost sample", function() {
  var r = runStubbed(makeStubs([{ cmd: "ping", match: "", code: 1 }].concat(activeEthernet)), M.ethernetStatusCommand("lo", true, "1.1.1.1"))
  var info = M.acceptStatus(r.out, r.code)
  assert.strictEqual(info.internet_ping_ms, "")
  assert.strictEqual(info.ping_error, undefined)
})

test("ping status: tool failures and oversized output leave latency unavailable", function() {
  ;[{ code: 2 }, { code: 127 }, { out: "x".repeat(70000) }, { out: "unexpected output\n" }].forEach(function(reply) {
    var r = runStubbed(makeStubs([{ cmd: "ping", match: "", code: reply.code, out: reply.out }].concat(activeEthernet)), M.ethernetStatusCommand("lo", true, "1.1.1.1"))
    var info = M.acceptStatus(r.out, r.code)
    assert.strictEqual(info.internet_ping_ms, undefined)
    assert.strictEqual(info.ping_error, "1")
    assert.ok(r.out.length <= 65536)
    assert.deepStrictEqual(M.pingLatencyState({ internetPingSamples: [null, null, null, null, null] }, info, 24, 5).internetPingSamples, [])
  })
})

test("ethernet status: an unknown or odd interface name reports no device", function() {
  var dir = makeStubs([])
  assert.deepStrictEqual(M.acceptStatus(runStubbed(dir, M.ethernetStatusCommand("no-such-if0", true, "1.1.1.1")).out, 0), { state: "no-device" })
  assert.deepStrictEqual(M.acceptStatus(runStubbed(dir, M.ethernetStatusCommand("../../x", true, "1.1.1.1")).out, 0), { state: "no-device" })
})

test("ethernet status: with nothing active, picks the one profile bound to this device", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "^-g GENERAL.STATE,GENERAL.CON-UUID device show lo$", out: "30 (disconnected)\n\n" },
    { cmd: "nmcli", match: "^-t -f UUID,TYPE connection show$", out: "W-1:802-11-wireless\nE-1:802-3-ethernet\nE-2:802-3-ethernet\n" },
    { cmd: "nmcli", match: "connection.interface-name.* uuid E-1$", out: "eth9\n\n" },
    { cmd: "nmcli", match: "connection.interface-name.* uuid E-2$", out: "lo\n\n" },
    emptyWiredRestrictions,
    { cmd: "nmcli", match: "^-g ipv4.method.* uuid E-2$", out: "auto\n\n\n\n-1\n-1\nWired connection 2\n" }
  ]), M.ethernetStatusCommand("lo", false, ""))
  var info = M.acceptStatus(r.out, r.code)
  assert.strictEqual(info.candidates, "1")
  assert.strictEqual(info.uuid, "E-2")
  assert.strictEqual(info.active, "0")
})

test("ethernet status: several fitting profiles means no profile is chosen", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "^-g GENERAL.STATE,GENERAL.CON-UUID device show lo$", out: "30 (disconnected)\n\n" },
    { cmd: "nmcli", match: "^-t -f UUID,TYPE connection show$", out: "E-1:802-3-ethernet\nE-2:802-3-ethernet\n" },
    { cmd: "nmcli", match: "connection.interface-name", out: "\n\n" },
    emptyWiredRestrictions
  ]), M.ethernetStatusCommand("lo", false, ""))
  var info = M.acceptStatus(r.out, r.code)
  assert.strictEqual(info.candidates, "2")
  assert.strictEqual(info.uuid, undefined)
})

test("ethernet status: discovery beyond the lookup limit leaves selection unknown", function() {
  var profiles = []
  for (var i = 0; i < 65; i++) profiles.push("E-" + i + ":802-3-ethernet")
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.STATE", out: "30 (disconnected)\n\n" },
    { cmd: "nmcli", match: "^-t -f UUID,TYPE", out: profiles.join("\n") + "\n" },
    { cmd: "nmcli", match: "connection.interface-name.* uuid E-0$", out: "lo\n\n" },
    { cmd: "nmcli", match: "connection.interface-name", out: "eth9\n\n" },
    emptyWiredRestrictions,
    { cmd: "nmcli", match: "^-g ipv4.method", out: "auto\n\n\n\n-1\n-1\nWired\n" }
  ]), M.ethernetStatusCommand("lo", false, ""))
  var info = M.acceptStatus(r.out, r.code)
  assert.strictEqual(info.candidates, "-1")
  assert.strictEqual(info.uuid, undefined)
})

test("ethernet status: failed or malformed restriction lookups leave selection unknown", function() {
  ;[{ code: 1, out: "" }, { code: 0, out: "lo\n" }, { code: 1, out: "lo\n\n" }].forEach(function(reply) {
    var r = runStubbed(makeStubs([
      { cmd: "nmcli", match: "GENERAL.STATE", out: "30 (disconnected)\n\n" },
      { cmd: "nmcli", match: "^-t -f UUID,TYPE", out: "E-1:802-3-ethernet\n" },
      { cmd: "nmcli", match: "connection.interface-name", code: reply.code, out: reply.out },
      { cmd: "nmcli", match: "^-g ipv4.method", out: "auto\n\n\n\n-1\n-1\nWired\n" }
    ]), M.ethernetStatusCommand("lo", false, ""))
    var info = M.acceptStatus(r.out, r.code)
    assert.strictEqual(info.candidates, "-1")
    assert.strictEqual(info.uuid, undefined)
  })
})

test("ethernet discovery: bridge and bond ports are excluded from standalone IPv4 selection", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.STATE", out: "30 (disconnected)\n\n" },
    { cmd: "nmcli", match: "^-t -f UUID,TYPE", out: "E-1:802-3-ethernet\n" },
    { cmd: "nmcli", match: "connection.interface-name", out: "lo\n\n" },
    { cmd: "nmcli", match: "^-g connection.master,", out: "br0\n\n\n\n\n\n" }
  ]), M.ethernetStatusCommand("lo", false, ""))
  var info = M.acceptStatus(r.out, r.code)
  assert.strictEqual(info.candidates, "0")
  assert.strictEqual(info.uuid, undefined)
})

test("ethernet discovery: advanced restrictions and failed restriction reads leave selection unknown", function() {
  ;[
    { out: "\nlo*\n\n\n\n\n" }, { out: "\n\ne1000e\n\n\n\n" },
    { out: "\n\n\npci-*\n\n\n" }, { out: "\n\n\n\n!quiet\n\n" },
    { out: "\n\n\n\n\n00:11:22:33:44:55\n" }, { code: 1, out: "" }, { out: "\n" }
  ].forEach(function(reply) {
    var r = runStubbed(makeStubs([
      { cmd: "nmcli", match: "GENERAL.STATE", out: "30 (disconnected)\n\n" },
      { cmd: "nmcli", match: "^-t -f UUID,TYPE", out: "E-1:802-3-ethernet\n" },
      { cmd: "nmcli", match: "connection.interface-name", out: "lo\n\n" },
      { cmd: "nmcli", match: "^-g connection.master,", out: reply.out, code: reply.code }
    ]), M.ethernetStatusCommand("lo", false, ""))
    var info = M.acceptStatus(r.out, r.code)
    assert.strictEqual(info.candidates, "-1")
    assert.strictEqual(info.uuid, undefined)
  })
})

test("ethernet discovery: MAC restrictions use the permanent address from the device", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.STATE", out: "30 (disconnected)\n\n" },
    { cmd: "nmcli", match: "^-t -f UUID,TYPE", out: "E-1:802-3-ethernet\n" },
    { cmd: "nmcli", match: "connection.interface-name", out: "lo\n00\\:11\\:22\\:33\\:44\\:55\n" },
    emptyWiredRestrictions,
    { cmd: "ip", match: "^-j link show dev lo$", out: '[{"permaddr":"00:11:22:33:44:55"}]\n' },
    { cmd: "nmcli", match: "^-g ipv4.method", out: "auto\n\n\n\n-1\n-1\nWired\n" }
  ]), M.ethernetStatusCommand("lo", false, ""))
  assert.strictEqual(M.acceptStatus(r.out, r.code).uuid, "E-1")
})

test("active port profiles: report the controller without exposing IP configuration", function() {
  ;[M.ethernetStatusCommand, M.wifiStatusCommand].forEach(function(command) {
    var r = runStubbed(makeStubs([
      { cmd: "nmcli", match: "^-g connection.master ", out: "br0\n" }
    ].concat(activeEthernet)), command("lo", false, ""))
    var info = M.acceptStatus(r.out, r.code)
    assert.strictEqual(info.ipv4_supported, "0")
    assert.strictEqual(info.controller, "br0")
    assert.ok(!r.nmcli.some(function(call) { return call.indexOf("ipv4.method") >= 0 }))
  })
})

test("active profile: a failed controller lookup rejects the status snapshot", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "^-g connection.master ", code: 1 }
  ].concat(activeEthernet)), M.ethernetStatusCommand("lo", false, ""))
  assert.strictEqual(M.acceptStatus(r.out, r.code), null)
})

test("ethernet status: a failed enumeration with partial output leaves selection unknown", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.STATE", out: "30 (disconnected)\n\n" },
    { cmd: "nmcli", match: "^-t -f UUID,TYPE", code: 1, out: "E-1:802-3-ethernet\n" },
    { cmd: "nmcli", match: "connection.interface-name", out: "\n\n" },
    { cmd: "nmcli", match: "^-g ipv4.method", out: "auto\n\n\n\n-1\n-1\nWired\n" }
  ]), M.ethernetStatusCommand("lo", false, ""))
  var info = M.acceptStatus(r.out, r.code)
  assert.strictEqual(info.candidates, "-1")
  assert.strictEqual(info.uuid, undefined)
})

test("band status: reports the UUID that stayed active throughout the read", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.CON-UUID", out: "W-1\n" },
    { cmd: "nmcli", match: "802-11-wireless.band,802-11-wireless.ssid", out: "a\nHome\n" },
    { cmd: "nmcli", match: "wifi list ifname wlan0 --rescan no", out: "*:5180 MHz:Home\n:2412 MHz:Home\n" }
  ]), M.bandStatusCommand("wlan0"))
  assert.strictEqual(r.code, 0)
  assert.strictEqual(M.parseKeyValue(r.out).uuid, "W-1")
  assert.strictEqual(M.parseKeyValue(r.out).selected, "5")
})

test("band status: discards a read that crosses a connection change", function() {
  var dir = makeStubs([])
  nodeFs.writeFileSync(nodePath.join(dir, "nmcli"), [
    "#!/bin/sh",
    'case "$*" in',
    '  *"device wifi list"*) touch "$STUB_DIR/changed"; printf "*:2412 MHz:Home\\n";;',
    '  *"802-11-wireless.band,802-11-wireless.ssid"*) printf "a\\nHome\\n";;',
    '  *) if [ -f "$STUB_DIR/changed" ]; then echo W-2; else echo W-1; fi;;',
    'esac'
  ].join("\n") + "\n", { mode: 0o755 })
  var r = runStubbed(dir, M.bandStatusCommand("wlan0"))
  assert.notStrictEqual(r.code, 0)
  assert.strictEqual(r.out, "")
})

test("band status: preserves escaped SSIDs and isolates the selected adapter", function() {
  var ssid = "Cafe\\: \\\\router"
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.CON-UUID device show wlan1$", out: "W-1\n" },
    { cmd: "nmcli", match: "802-11-wireless.band,802-11-wireless.ssid.* uuid W-1$", out: "bg\n" + ssid + "\n" },
    { cmd: "nmcli", match: "wifi list ifname wlan1 --rescan no$", out: "*:2412 MHz:" + ssid + "\n:5180 MHz:" + ssid + "\n:5975 MHz:Other\n" }
  ]), M.bandStatusCommand("wlan1"))
  assert.strictEqual(r.code, 0)
  assert.deepStrictEqual(M.parseKeyValue(r.out), { band: "2.4", selected: "2.4", available: "2.4 5", uuid: "W-1" })
})

test("band changes: modify and activate only the captured UUID and adapter", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.CON-UUID", out: "W-1\n" },
    { cmd: "nmcli", match: "^-g 802-11-wireless.band", out: "bg\n" }
  ]), M.bandCommand("5", "wlan1", "W-1"))
  assert.strictEqual(r.code, 0)
  assert.ok(r.nmcli.includes("connection modify uuid W-1 802-11-wireless.band a"))
  assert.ok(r.nmcli.includes("-w 12 connection up uuid W-1 ifname wlan1"))
  assert.ok(!r.calls.some(function(call) { return call[0] === "omarchy-network-band" }))
})

test("band changes: refuse a changed active profile before modifying settings", function() {
  var r = runStubbed(makeStubs([{ cmd: "nmcli", match: "GENERAL.CON-UUID", out: "W-2\n" }]), M.bandCommand("5", "wlan1", "W-1"))
  assert.strictEqual(r.code, 12)
  assert.ok(!r.nmcli.some(function(call) { return call.indexOf("connection modify") >= 0 || call.indexOf("connection up") >= 0 }))
})

test("band changes: failed activation restores only the original profile setting", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.CON-UUID", out: "W-1\n" },
    { cmd: "nmcli", match: "^-g 802-11-wireless.band", out: "bg\n" },
    { cmd: "nmcli", match: "connection up", code: 4 }
  ]), M.bandCommand("5", "wlan1", "W-1"))
  assert.strictEqual(r.code, 1)
  assert.strictEqual(r.nmcli[r.nmcli.length - 1], "connection modify uuid W-1 802-11-wireless.band bg")
  assert.strictEqual(r.nmcli.filter(function(call) { return call.indexOf("connection up") >= 0 }).length, 1)
})

test("ethernet status: tabs and newlines in a profile name can't inject keys", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "^-g GENERAL.STATE,GENERAL.CON-UUID device show lo$", out: "100 (connected)\nU-1\n" },
    { cmd: "nmcli", match: "^-g ipv4.method", out: "auto\n\n\n\n-1\n-1\nx\tinternet_ping_ms\t999\nuuid\tEVIL\n" }
  ]), M.ethernetStatusCommand("lo", false, ""))
  var info = M.acceptStatus(r.out, r.code)
  assert.strictEqual(info.uuid, "U-1")
  assert.strictEqual(info.internet_ping_ms, undefined)
})

test("status reads: failed device or profile lookups reject partial output", function() {
  ;[M.ethernetStatusCommand, M.wifiStatusCommand].forEach(function(build) {
    var failedDevice = runStubbed(makeStubs([
      { cmd: "nmcli", match: "GENERAL.STATE", code: 1, out: "100 (connected)\nU-1\n" }
    ]), build("lo", false, ""))
    assert.strictEqual(M.acceptStatus(failedDevice.out, failedDevice.code), null)
    var failedProfile = runStubbed(makeStubs([
      { cmd: "nmcli", match: "GENERAL.STATE", out: "100 (connected)\nU-1\n" },
      { cmd: "nmcli", match: "ipv4.method", code: 1, out: "auto\n\n\n\n-1\n-1\nPartial\n" }
    ]), build("lo", false, ""))
    assert.strictEqual(M.acceptStatus(failedProfile.out, failedProfile.code), null)
  })
})

test("status reads: oversized nested output is rejected", function() {
  var r = runStubbed(makeStubs([
    { cmd: "ip", match: "addr show", out: "x".repeat(70000) }
  ]), M.wifiStatusCommand("lo", false, ""))
  assert.strictEqual(M.acceptStatus(r.out, r.code), null)
  assert.ok(r.out.length <= 65536)
})

test("route reads: command errors reject partial route data", function() {
  var r = runStubbed(makeStubs([{ cmd: "ip", match: "-j route", code: 1, out: "[]\n" }]), M.routeCommand())
  assert.strictEqual(M.acceptStatus(r.out, r.code), null)
})

test("ethernet discovery: stops restriction lookups once ambiguity is established", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.STATE", out: "30 (disconnected)\n\n" },
    { cmd: "nmcli", match: "^-t -f UUID,TYPE", out: "E-1:802-3-ethernet\nE-2:802-3-ethernet\nE-3:802-3-ethernet\n" },
    { cmd: "nmcli", match: "connection.interface-name", out: "\n\n" },
    emptyWiredRestrictions
  ]), M.ethernetStatusCommand("lo", false, ""))
  assert.strictEqual(M.acceptStatus(r.out, r.code).candidates, "2")
  assert.strictEqual(r.nmcli.filter(function(call) { return call.indexOf("connection.interface-name") >= 0 }).length, 2)
})

test("wifi status: reports the active profile by UUID", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "^-g GENERAL.STATE,GENERAL.CON-UUID device show lo$", out: "100 (connected)\nW-1\n" },
    { cmd: "nmcli", match: "^-g ipv4.method,ipv4.route-metric,ipv6.route-metric,connection.id connection show uuid W-1$", out: "auto\n600\n-1\nHome\n" }
  ]), M.wifiStatusCommand("lo", false, ""))
  var info = M.acceptStatus(r.out, r.code)
  assert.strictEqual(info.uuid, "W-1")
  assert.strictEqual(info.connection, "Home")
  assert.strictEqual(info.route_metric4, "600")
})

test("apply: active profile is updated with reapply, never down/up", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "^-g GENERAL.CON-UUID device show eth0$", out: "U-1\n" }
  ]), M.applyProfileCommand("U-1", "eth0", true, ["ipv4.gateway", "10.0.0.254"]))
  assert.strictEqual(r.code, 0)
  assert.deepStrictEqual(r.nmcli, [
    "-g GENERAL.CON-UUID device show eth0",
    "connection modify uuid U-1 ipv4.gateway 10.0.0.254",
    "-g GENERAL.CON-UUID device show eth0",
    "device reapply eth0"
  ])
})

test("apply: reapply failure falls back to one up on this device, no down", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "^-g GENERAL.CON-UUID device show eth0$", out: "U-1\n" },
    { cmd: "nmcli", match: "^device reapply", code: 1, out: "Error: can't reapply\n" }
  ]), M.applyProfileCommand("U-1", "eth0", true, ["ipv4.method", "auto", "ipv4.addresses", "", "ipv4.gateway", ""]))
  assert.strictEqual(r.code, 0)
  assert.strictEqual(r.nmcli[r.nmcli.length - 1], "-w 12 connection up uuid U-1 ifname eth0")
  assert.ok(!r.nmcli.some(function(c) { return /\bdown\b/.test(c) }))
})

test("apply: a failed save stops before touching the device (exit 10)", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.CON-UUID", out: "U-1\n" },
    { cmd: "nmcli", match: "^connection modify", code: 1, out: "Error: invalid property\n" }
  ]), M.applyProfileCommand("U-1", "eth0", true, ["ipv4.gateway", "x"]))
  assert.strictEqual(r.code, 10)
  assert.strictEqual(r.nmcli.length, 2)
  assert.ok(r.out.indexOf("Error: invalid property") !== -1)
})

test("apply: activation failure after saving reports exit 11", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "^-g GENERAL.CON-UUID device show eth0$", out: "\n" },
    { cmd: "nmcli", match: "connection up", code: 4, out: "Error: activation failed\n" }
  ]), M.applyProfileCommand("U-1", "eth0", true, ["ipv4.gateway", "10.0.0.254"], ""))
  assert.strictEqual(r.code, 11)
})

test("apply: without activation only the profile is saved", function() {
  var r = runStubbed(makeStubs([]), M.applyProfileCommand("U-1", "eth0", false, ["ipv4.gateway", "10.0.0.254"]))
  assert.strictEqual(r.code, 0)
  assert.deepStrictEqual(r.nmcli, ["-g GENERAL.CON-UUID device show eth0", "connection modify uuid U-1 ipv4.gateway 10.0.0.254"])
})

test("apply: a changed current profile prevents all setting changes", function() {
  var r = runStubbed(makeStubs([{ cmd: "nmcli", match: "GENERAL.CON-UUID", out: "U-2\n" }]), M.applyProfileCommand("U-1", "eth0", true, ["ipv4.method", "auto"]))
  assert.strictEqual(r.code, 12)
  assert.ok(!r.nmcli.some(function(c) { return c.indexOf("connection modify") >= 0 }))
})

test("apply: a connection change after saving prevents activation", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.CON-UUID", sequence: [{ out: "U-1\n" }, { out: "U-2\n" }] }
  ]), M.applyProfileCommand("U-1", "eth0", true, ["ipv4.method", "auto"]))
  assert.strictEqual(r.code, 12)
  assert.ok(r.nmcli.some(function(c) { return c.indexOf("connection modify uuid U-1") === 0 }))
  assert.ok(!r.nmcli.some(function(c) { return c.indexOf("reapply") >= 0 || c.indexOf("connection up") >= 0 }))
})

test("apply: reapply failure cannot reactivate an old network over a new one", function() {
  var r = runStubbed(makeStubs([
    { cmd: "nmcli", match: "GENERAL.CON-UUID", sequence: [{ out: "U-1\n" }, { out: "U-1\n" }, { out: "U-2\n" }] },
    { cmd: "nmcli", match: "^device reapply", code: 1 }
  ]), M.applyProfileCommand("U-1", "eth0", true, ["ipv4.method", "auto"]))
  assert.strictEqual(r.code, 12)
  assert.ok(!r.nmcli.some(function(c) { return c.indexOf("connection up") >= 0 }))
})

function routeStubs(replies) {
  return makeStubs(replies.concat([
    { cmd: "nmcli", match: "GENERAL.CON-UUID device show eth0$", out: "E\n" },
    { cmd: "nmcli", match: "GENERAL.CON-UUID device show wlan0$", out: "W\n" }
  ]))
}

test("route metric: promotes, then demotes the other interface", function() {
  var r = runStubbed(routeStubs([]), M.routeMetricCommand({ uuid: "E", iface: "eth0" }, { uuid: "W", iface: "wlan0" }, 100, 600))
  assert.strictEqual(r.code, 0)
  assert.deepStrictEqual(r.nmcli.filter(function(c) { return c.indexOf("-g ") !== 0 }), [
    "connection modify uuid E ipv4.route-metric 100 ipv6.route-metric 100",
    "device reapply eth0",
    "connection modify uuid W ipv4.route-metric 600 ipv6.route-metric 600",
    "device reapply wlan0"
  ])
})

test("route metric: a failed promotion never touches the other interface", function() {
  var dir = routeStubs([{ cmd: "nmcli", match: "modify uuid E", code: 1 }])
  var r = runStubbed(dir, M.routeMetricCommand({ uuid: "E", iface: "eth0" }, { uuid: "W", iface: "wlan0" }, 100, 600))
  assert.strictEqual(r.code, 10)
  assert.ok(!r.nmcli.filter(function(c) { return c.indexOf("-g ") !== 0 }).some(function(c) { return c.indexOf("W") !== -1 || c.indexOf("wlan0") !== -1 }))

  var dir2 = routeStubs([{ cmd: "nmcli", match: "reapply eth0", code: 1 }, { cmd: "nmcli", match: "up uuid E", code: 4 }])
  var r2 = runStubbed(dir2, M.routeMetricCommand({ uuid: "E", iface: "eth0" }, { uuid: "W", iface: "wlan0" }, 100, 600))
  assert.strictEqual(r2.code, 11)
  assert.ok(!r2.nmcli.some(function(c) { return c.indexOf("uuid W") !== -1 }))
})

test("route metric: an inactive other profile is saved but not activated", function() {
  var r = runStubbed(routeStubs([]), M.routeMetricCommand({ uuid: "E", iface: "eth0" }, { uuid: "W", iface: "" }, 100, 600))
  assert.strictEqual(r.code, 0)
  assert.strictEqual(r.nmcli[r.nmcli.length - 1], "connection modify uuid W ipv4.route-metric 600 ipv6.route-metric 600")
})

test("route metric: validates both active targets before modifying either", function() {
  var r = runStubbed(routeStubs([{ cmd: "nmcli", match: "GENERAL.CON-UUID device show wlan0$", out: "NEW\n" }]), M.routeMetricCommand({ uuid: "E", iface: "eth0" }, { uuid: "W", iface: "wlan0" }, 100, 600))
  assert.strictEqual(r.code, 12)
  assert.ok(!r.nmcli.some(function(c) { return c.indexOf("connection modify") >= 0 }))
})

test("route metric: a later change to the secondary target stops its update", function() {
  var r = runStubbed(routeStubs([
    { cmd: "nmcli", match: "GENERAL.CON-UUID device show wlan0$", sequence: [{ out: "W\n" }, { out: "NEW\n" }] }
  ]), M.routeMetricCommand({ uuid: "E", iface: "eth0" }, { uuid: "W", iface: "wlan0" }, 100, 600))
  assert.strictEqual(r.code, 22)
  assert.ok(r.nmcli.some(function(c) { return c.indexOf("connection modify uuid E") === 0 }))
  assert.ok(!r.nmcli.some(function(c) { return c.indexOf("connection modify uuid W") === 0 }))
  assert.deepStrictEqual(M.routeMetricCommand({}, {}, 100, 600).slice(0, 4), ["timeout", "-k", "2", "30"])
})

test("reconnect: only reactivates the profile still active on its adapter", function() {
  ;["U-1", "U-2"].forEach(function(current) {
    var r = runStubbed(makeStubs([{ cmd: "nmcli", match: "GENERAL.CON-UUID", out: current + "\n" }]), M.reconnectCommand("U-1", "eth0"))
    assert.strictEqual(r.code, current === "U-1" ? 0 : 12)
    assert.strictEqual(r.nmcli.some(function(c) { return c === "-w 12 connection up uuid U-1 ifname eth0" }), current === "U-1")
  })
})

test("connect/disconnect/reconnect are scoped to the device", function() {
  assert.deepStrictEqual(M.connectDeviceCommand("eth0").slice(-3), ["device", "connect", "eth0"])
  assert.deepStrictEqual(M.disconnectDeviceCommand("eth0").slice(-3), ["device", "disconnect", "eth0"])
  assert.deepStrictEqual(M.reconnectCommand("U-1", "eth0").slice(-2), ["U-1", "eth0"])
  assert.deepStrictEqual(M.reconnectCommand("U-1", "eth0").slice(0, 4), ["timeout", "-k", "2", "15"])
})

// ---- Band check ----

test("bandCheck: no text when the setting and the live band match", function() {
  assert.deepStrictEqual(M.bandCheck("5", { band: "5", selected: "5", available: "2.4 5" }), { text: "", mismatch: false })
  assert.deepStrictEqual(M.bandCheck("auto", { band: "2.4", selected: "auto" }), { text: "", mismatch: false })
})

test("bandCheck: a setting that didn't change or a connection on another band is a mismatch", function() {
  assert.deepStrictEqual(M.bandCheck("5", { band: "2.4", selected: "auto" }), { text: "The band setting still reads Auto.", mismatch: true })
  assert.deepStrictEqual(M.bandCheck("5", { band: "2.4", selected: "5" }), { text: "Couldn't stay on 5 GHz; the connection is on 2.4 GHz.", mismatch: true })
})

test("bandCheck: a failed read is reported but isn't a mismatch", function() {
  assert.strictEqual(M.bandCheck("5", { selected: "5" }).mismatch, false)
  assert.strictEqual(M.bandCheck("5", {}).text, "Couldn't read the band setting back to confirm the change.")
  assert.strictEqual(M.bandCheck("5", { selected: "bogus", band: "5" }).mismatch, false)
})

// ---- Wi-Fi scan list ----

test("wifiRows: keys are stable and unique for same-name networks", function() {
  var a = { name: "Cafe", security: 1, signalStrength: 0.5 }
  var b = { name: "Cafe", security: 1, signalStrength: 0.9 }
  var c = { name: "Cafe", security: 0, signalStrength: 0.2 }
  var rows = M.wifiRows([a, b, c])
  assert.strictEqual(new Set(rows.map(function(r) { return r.key })).size, 3)
  assert.strictEqual(rows[1].network, b)
  assert.deepStrictEqual(M.wifiRows([a, b, c]).map(function(r) { return r.key }), rows.map(function(r) { return r.key }))
})

test("wifiRows: accepts a non-Array list with length and indexes", function() {
  var a = { name: "Home", security: 1, signalStrength: 0.5 }
  var b = { name: "Cafe", security: 0, signalStrength: 0.9 }
  var rows = M.wifiRows({ length: 2, 0: a, 1: b })
  assert.strictEqual(rows.length, 2)
  assert.strictEqual(rows[1].network, b)
  assert.deepStrictEqual(M.wifiRows(null), [])
})

test("sortWifiRows: connected first, then known, then by signal", function() {
  var rows = [
    { connected: false, known: true, signal: 40 },
    { connected: false, known: false, signal: 90 },
    { connected: true, known: true, signal: 10 }
  ]
  var sorted = M.sortWifiRows(rows)
  assert.deepStrictEqual(sorted.map(function(r) { return r.signal }), [10, 40, 90])
})

function applyWifiRowChanges(previous, next) {
  var result = previous.slice()
  var changes = M.wifiRowChanges(previous, next)
  changes.forEach(function(change) {
    assert.ok(change.index >= 0 && change.index <= result.length)
    if (change.kind === "insert") result.splice(change.index, 0, change.row)
    else if (change.kind === "move") {
      assert.ok(change.from > change.index && change.from < result.length)
      result.splice(change.index, 0, result.splice(change.from, 1)[0])
    } else if (change.kind === "update") result[change.index] = change.row
    else if (change.kind === "remove") {
      assert.strictEqual(change.index + change.count, result.length)
      result.splice(change.index, change.count)
    } else assert.fail("Unknown row operation")
  })
  assert.deepStrictEqual(result.map(function(row) { return row.key }), next.map(function(row) { return row.key }))
  result.forEach(function(row, i) { assert.strictEqual(row.network, next[i].network) })
  return changes
}

test("wifiRowChanges: unchanged rows need no model operations", function() {
  var rows = M.wifiRows([{ name: "a", security: 1 }, { name: "b", security: 1 }])
  assert.deepStrictEqual(M.wifiRowChanges(rows, rows.slice()), [])
  assert.strictEqual(applyWifiRowChanges([], rows).length, 2)
  assert.deepStrictEqual(applyWifiRowChanges(rows, []), [{ kind: "remove", index: 0, count: 2 }])
})

test("wifiRowChanges: existing keys retain their rows across insertions, removal, and object replacement", function() {
  var a = { key: "a", network: {} }, b = { key: "b", network: {} }, c = { key: "c", network: {} }
  var replacement = { key: "a", network: {} }, added = { key: "d", network: {} }
  var changes = applyWifiRowChanges([a, b, c], [added, c, replacement])
  assert.deepStrictEqual(changes.filter(function(change) { return change.kind === "insert" }).map(function(change) { return change.row.key }), ["d"])
  assert.deepStrictEqual(changes.filter(function(change) { return change.kind === "update" }).map(function(change) { return change.row.key }), ["a"])
})

test("wifiRowChanges: large reversals move existing keys without replacing them", function() {
  var rows = []
  for (var i = 0; i < 1000; i++) rows.push({ key: "network-" + i, network: {} })
  var changes = applyWifiRowChanges(rows, rows.slice().reverse())
  assert.strictEqual(changes.length, 999)
  assert.ok(changes.every(function(change) { return change.kind === "move" }))
})

test("wifiRowChanges: mixed scan updates produce the complete requested order", function() {
  var seed = 47
  function random(limit) { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed % limit }
  var previous = []
  var networks = []
  for (var i = 0; i < 128; i++) networks.push({})
  for (var run = 0; run < 200; run++) {
    var next = []
    for (var i = 0; i < networks.length; i++) {
      if (random(3) !== 0) next.push({ key: "network-" + i, network: random(5) === 0 ? {} : networks[i] })
    }
    for (var i = next.length - 1; i > 0; i--) {
      var at = random(i + 1), row = next[i]; next[i] = next[at]; next[at] = row
    }
    applyWifiRowChanges(previous, next)
    previous = next
  }
})

test("requiresCredentials: open and OWE networks don't need one", function() {
  assert.strictEqual(M.requiresCredentials("open", "open", "owe"), false)
  assert.strictEqual(M.requiresCredentials("owe", "open", "owe"), false)
  assert.strictEqual(M.requiresCredentials("wpa2-psk", "open", "owe"), true)
})

test("canForgetNetwork: only a known, currently-disconnected network", function() {
  assert.strictEqual(M.canForgetNetwork({ known: true, connected: false }), true)
  assert.strictEqual(M.canForgetNetwork({ known: true, connected: true }), false)
  assert.strictEqual(M.canForgetNetwork({ known: false, connected: false }), false)
})

// ---- static-IP profiles ----

test("validateProfileName: non-empty, capped at 40 chars", function() {
  assert.strictEqual(M.validateProfileName("Office LAN"), true)
  assert.strictEqual(M.validateProfileName("   "), false)
  assert.strictEqual(M.validateProfileName(new Array(42).join("x")), false)
})

test("profileSummary", function() {
  assert.strictEqual(M.profileSummary({}), "No address set")
  assert.strictEqual(M.profileSummary({ address: "10.0.0.5/24" }), "10.0.0.5/24")
  assert.strictEqual(M.profileSummary({ address: "10.0.0.5/24", gateway: "10.0.0.1" }), "10.0.0.5/24 → 10.0.0.1")
})

test("decodeProfiles: empty file is ok and empty", function() {
  assert.deepStrictEqual(M.decodeProfiles(""), { ok: true, profiles: [], error: "" })
})

test("state versions: malformed version fields prevent settings and profile writes", function() {
  ;["1", "99", null, false, 0, -1, 1.5, {}, []].forEach(function(version) {
    assert.strictEqual(M.decodeProfiles(JSON.stringify({ version: version, profiles: [] })).ok, false)
    assert.strictEqual(M.decodeSettings(JSON.stringify({ version: version })).ok, false)
  })
  assert.strictEqual(M.decodeProfiles('{"profiles":[]}').ok, true)
  assert.strictEqual(M.decodeSettings('{}').ok, true)
})

test("decodeProfiles: duplicate names are rejected with case and whitespace normalization", function() {
  ;[[{ name: "Office" }, { name: " office " }], [{ name: "Office" }, { name: "Office" }]].forEach(function(profiles) {
    var result = M.decodeProfiles(JSON.stringify({ version: 1, profiles: profiles }))
    assert.strictEqual(result.ok, false)
    assert.deepStrictEqual(result.profiles, [])
  })
})

test("decodeProfiles: corrupt, wrong-shaped, newer, or oversized files are not ok", function() {
  assert.strictEqual(M.decodeProfiles("not json").ok, false)
  assert.strictEqual(M.decodeProfiles('[{"name":"a"},').ok, false)
  assert.strictEqual(M.decodeProfiles("{}").ok, false)
  assert.strictEqual(M.decodeProfiles('{"version":2,"profiles":[]}').ok, false)
  var many = []
  for (var i = 0; i <= M.MAX_PROFILES; i++) many.push({ name: "p" + i })
  assert.strictEqual(M.decodeProfiles(JSON.stringify(many)).ok, false)
})

test("decodeProfiles: reads the older bare-array format and skips nameless entries", function() {
  var out = M.decodeProfiles(JSON.stringify([{ name: "ok", address: "10.0.0.5/24" }, { address: "no name" }, { name: 5 }]))
  assert.strictEqual(out.ok, true)
  assert.deepStrictEqual(out.profiles, [{ name: "ok", address: "10.0.0.5/24", gateway: "", dns: "" }])
})

test("serializeProfiles writes a versioned envelope that round-trips", function() {
  var profiles = [{ name: "Office", address: "10.0.0.5/24", gateway: "10.0.0.1", dns: "" }]
  var text = M.serializeProfiles(profiles)
  assert.strictEqual(JSON.parse(text).version, 1)
  assert.deepStrictEqual(M.decodeProfiles(text).profiles, profiles)
})

test("profileNameTaken: case- and whitespace-insensitive, can exclude one index", function() {
  var list = [{ name: "Office" }, { name: "Home" }]
  assert.strictEqual(M.profileNameTaken(list, " office "), true)
  assert.strictEqual(M.profileNameTaken(list, "Lab"), false)
  assert.strictEqual(M.profileNameTaken(list, "Office", 0), false)
})

// ---- isValidHome ----

test("isValidHome: rejects an empty string", function() {
  assert.strictEqual(M.isValidHome(""), false)
})

test("isValidHome: rejects undefined", function() {
  assert.strictEqual(M.isValidHome(undefined), false)
})

test("isValidHome: rejects a relative path", function() {
  assert.strictEqual(M.isValidHome("home/user"), false)
})

test("isValidHome: accepts an absolute path", function() {
  assert.strictEqual(M.isValidHome("/var/lib/example"), true)
})

// ---- stateErrorText ----

test("stateErrorText: success is no error", function() {
  assert.strictEqual(M.stateErrorText(0, "profiles", "profiles.json"), "")
})

test("stateErrorText: distinguishes home, unsafe, oversize, and timeout failures", function() {
  var texts = [3, 5, 6, 124, 4].map(function(code) { return M.stateErrorText(code, "profiles", "profiles.json") })
  texts.forEach(function(t) { assert.ok(t.length > 0) })
  assert.strictEqual(new Set(texts).size, texts.length)
  assert.ok(texts[1].indexOf("profiles.json") !== -1)
})

// ---- state file I/O script ----
// Runs the real bash script (via the same argv QML uses) against a temp HOME.

var fs = require("fs")
var os = require("os")
var path = require("path")
var childProcess = require("child_process")

var tempHomes = []
function makeHome() {
  var home = fs.mkdtempSync(path.join(os.tmpdir(), "simulnetdevice-test-"))
  tempHomes.push(home)
  return home
}

function runState(mode, home, name, content) {
  var argv = M.stateIoCommand(mode, home, name)
  var env = Object.assign({}, process.env)
  if (content !== undefined) env.SIMULNETDEVICE_STATE = content
  var r = childProcess.spawnSync(argv[0], argv.slice(1), { env: env, encoding: "utf8" })
  return { code: r.status, out: r.stdout }
}

function stateDir(home) { return path.join(home, ".config", "simulnetdevice") }

test("stateIoCommand: runs under a hard timeout", function() {
  var argv = M.stateIoCommand("read", "/var/lib/example", "profiles.json")
  assert.deepStrictEqual(argv.slice(0, 4), ["timeout", "-k", "2", "5"])
})

test("statePayloadFits: measures the UTF-8 byte limit before process launch", function() {
  assert.strictEqual(M.statePayloadFits("x".repeat(65536)), true)
  assert.strictEqual(M.statePayloadFits("x".repeat(65537)), false)
  assert.strictEqual(M.statePayloadFits("é".repeat(32768)), true)
  assert.strictEqual(M.statePayloadFits("é".repeat(32769)), false)
  assert.strictEqual(M.statePayloadFits("😀".repeat(16384)), true)
  assert.strictEqual(M.statePayloadFits("😀".repeat(16385)), false)
  assert.strictEqual(M.statePayloadFits("x".repeat(200000)), false)
})

test("state read: missing directory reads as empty", function() {
  var r = runState("read", makeHome(), "profiles.json")
  assert.strictEqual(r.code, 0)
  assert.strictEqual(r.out, "")
})

test("state write then read round-trips and creates the directory", function() {
  var home = makeHome()
  assert.strictEqual(runState("write", home, "profiles.json", "[1]\n").code, 0)
  var r = runState("read", home, "profiles.json")
  assert.strictEqual(r.code, 0)
  assert.strictEqual(r.out, "[1]\n")
  assert.ok(!fs.lstatSync(stateDir(home)).isSymbolicLink())
})

test("state read: refuses a symlinked file", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  fs.writeFileSync(path.join(home, "secret"), "secret")
  fs.symlinkSync(path.join(home, "secret"), path.join(stateDir(home), "profiles.json"))
  var r = runState("read", home, "profiles.json")
  assert.strictEqual(r.code, 5)
  assert.strictEqual(r.out, "")
})

test("state read: follows a symlinked state directory whose target is private", function() {
  var home = makeHome()
  fs.mkdirSync(path.join(home, ".config"))
  fs.mkdirSync(path.join(home, "elsewhere"), { mode: 0o700 })
  fs.writeFileSync(path.join(home, "elsewhere", "profiles.json"), "[]")
  fs.symlinkSync(path.join(home, "elsewhere"), stateDir(home))
  var r = runState("read", home, "profiles.json")
  assert.strictEqual(r.code, 0)
  assert.strictEqual(r.out, "[]")
})

test("state read: refuses a symlinked state directory whose target others can write", function() {
  var home = makeHome()
  fs.mkdirSync(path.join(home, ".config"))
  fs.mkdirSync(path.join(home, "shared"))
  fs.chmodSync(path.join(home, "shared"), 0o777)
  fs.writeFileSync(path.join(home, "shared", "profiles.json"), "[]")
  fs.symlinkSync(path.join(home, "shared"), stateDir(home))
  assert.strictEqual(runState("read", home, "profiles.json").code, 5)
})

test("state I/O: refuses a ~/.config or home writable by others", function() {
  var home = makeHome()
  fs.mkdirSync(path.join(home, ".config"))
  fs.chmodSync(path.join(home, ".config"), 0o777)
  assert.strictEqual(runState("write", home, "profiles.json", "[]").code, 5)
  var home2 = makeHome()
  fs.chmodSync(home2, 0o777)
  assert.strictEqual(runState("read", home2, "profiles.json").code, 5)
})

test("state write: leaves no temp file behind", function() {
  var home = makeHome()
  assert.strictEqual(runState("write", home, "profiles.json", "[]").code, 0)
  assert.deepStrictEqual(fs.readdirSync(stateDir(home)), ["profiles.json"])
})

test("state read: refuses a FIFO instead of blocking on it", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  childProcess.execFileSync("mkfifo", [path.join(stateDir(home), "profiles.json")])
  assert.strictEqual(runState("read", home, "profiles.json").code, 5)
})

test("state read: refuses a file over the size cap", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  fs.writeFileSync(path.join(stateDir(home), "profiles.json"), "x".repeat(M.STATE_IO_MAX_BYTES + 1))
  var r = runState("read", home, "profiles.json")
  assert.strictEqual(r.code, 6)
  assert.strictEqual(r.out, "")
})

test("state read: counts NUL bytes and preserves corrupt input", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  var file = path.join(stateDir(home), "profiles.json")
  fs.writeFileSync(file, Buffer.alloc(M.STATE_IO_MAX_BYTES + 1))
  assert.strictEqual(runState("read", home, "profiles.json").code, 6)
  fs.writeFileSync(file, "[\u0000]\n")
  var r = runState("read", home, "profiles.json")
  assert.strictEqual(r.code, 0)
  assert.strictEqual(r.out, "[\u0000]\n")
  assert.strictEqual(M.decodeProfiles(r.out).ok, false)
})

test("state I/O: refuses files writable by another user", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  var file = path.join(stateDir(home), "profiles.json")
  fs.writeFileSync(file, "[]")
  ;[0o620, 0o602, 0o666].forEach(function(mode) {
    fs.chmodSync(file, mode)
    assert.strictEqual(runState("read", home, "profiles.json").code, 5)
    assert.strictEqual(runState("write", home, "profiles.json", "[1]").code, 5)
  })
  assert.strictEqual(fs.readFileSync(file, "utf8"), "[]")
})

test("state write: refuses to replace a symlink and leaves its target untouched", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  fs.writeFileSync(path.join(home, "secret"), "secret")
  fs.symlinkSync(path.join(home, "secret"), path.join(stateDir(home), "profiles.json"))
  assert.strictEqual(runState("write", home, "profiles.json", "[]").code, 5)
  assert.strictEqual(fs.readFileSync(path.join(home, "secret"), "utf8"), "secret")
  assert.ok(fs.lstatSync(path.join(stateDir(home), "profiles.json")).isSymbolicLink())
})

test("state write: refuses content over the size cap", function() {
  var home = makeHome()
  assert.strictEqual(runState("write", home, "profiles.json", "x".repeat(M.STATE_IO_MAX_BYTES + 1)).code, 6)
})

test("state I/O: refuses a state directory writable by group or others", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  fs.writeFileSync(path.join(stateDir(home), "profiles.json"), "[]")
  ;["777", "775", "757"].forEach(function(mode) {
    fs.chmodSync(stateDir(home), parseInt(mode, 8))
    assert.strictEqual(runState("read", home, "profiles.json").code, 5, "read, mode " + mode)
    assert.strictEqual(runState("write", home, "profiles.json", "[1]").code, 5, "write, mode " + mode)
  })
  assert.strictEqual(fs.readFileSync(path.join(stateDir(home), "profiles.json"), "utf8"), "[]")
})

test("state I/O: accepts a state directory writable only by its owner", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  fs.chmodSync(stateDir(home), parseInt("755", 8))
  assert.strictEqual(runState("write", home, "profiles.json", "[1]").code, 0)
  assert.strictEqual(runState("read", home, "profiles.json").out, "[1]")
})

test("state exists: reports an empty regular file as present", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  fs.writeFileSync(path.join(stateDir(home), "hide-network-conflict-notice"), "")
  var r = runState("exists", home, "hide-network-conflict-notice")
  assert.strictEqual(r.code, 0)
  assert.strictEqual(r.out, "1")
})

test("state exists: reports a missing file as absent", function() {
  var r = runState("exists", makeHome(), "hide-network-conflict-notice")
  assert.strictEqual(r.code, 0)
  assert.strictEqual(r.out, "")
})

test("state exists: refuses a symlink", function() {
  var home = makeHome()
  fs.mkdirSync(stateDir(home), { recursive: true })
  fs.symlinkSync("/etc/hostname", path.join(stateDir(home), "hide-network-conflict-notice"))
  assert.strictEqual(runState("exists", home, "hide-network-conflict-notice").code, 5)
})

test("state I/O: rejects a relative home", function() {
  assert.strictEqual(runState("read", "relative/home", "profiles.json").code, 3)
})

test("state I/O: rejects a file name that could escape the state directory", function() {
  assert.strictEqual(runState("read", makeHome(), "../secret").code, 2)
})

// ---- ping-target settings ----

test("decodeSettings: corrupt, non-object, or newer files are not ok", function() {
  assert.strictEqual(M.decodeSettings("").ok, true)
  assert.strictEqual(M.decodeSettings("not json").ok, false)
  assert.strictEqual(M.decodeSettings("[]").ok, false)
  assert.strictEqual(M.decodeSettings('{"version":9}').ok, false)
  assert.strictEqual(M.decodeSettings('{"version":1}').ok, true)
})

test("loadSettings: missing/corrupt file yields defaults, not a throw", function() {
  var defaults = { linkPingTargets: true, wifiPingTarget: "1.1.1.1", ethernetPingTarget: "1.1.1.1" }
  assert.deepStrictEqual(M.loadSettings(""), defaults)
  assert.deepStrictEqual(M.loadSettings("not json"), defaults)
  assert.deepStrictEqual(M.loadSettings("{}"), defaults)
})

test("loadSettings: returns a valid full object as-is", function() {
  var input = { linkPingTargets: false, wifiPingTarget: "192.168.1.1", ethernetPingTarget: "9.9.9.9" }
  assert.deepStrictEqual(M.loadSettings(JSON.stringify(input)), input)
})

test("loadSettings: each field falls back to its own default independently", function() {
  var input = { linkPingTargets: "not a bool", wifiPingTarget: "not an ip", ethernetPingTarget: "9.9.9.9" }
  assert.deepStrictEqual(M.loadSettings(JSON.stringify(input)), {
    linkPingTargets: true,
    wifiPingTarget: "1.1.1.1",
    ethernetPingTarget: "9.9.9.9"
  })
})

test("loadSettings: stores a padded ping target trimmed, rejects an out-of-range one", function() {
  var out = M.loadSettings(JSON.stringify({ wifiPingTarget: " 9.9.9.9 ", ethernetPingTarget: "300.1.1.1" }))
  assert.strictEqual(out.wifiPingTarget, "9.9.9.9")
  assert.strictEqual(out.ethernetPingTarget, "1.1.1.1")
})

test("serializeSettings clamps invalid input to defaults", function() {
  var out = M.loadSettings(M.serializeSettings({ linkPingTargets: "nope", wifiPingTarget: "bad", ethernetPingTarget: "9.9.9.9" }))
  assert.deepStrictEqual(out, { linkPingTargets: true, wifiPingTarget: "1.1.1.1", ethernetPingTarget: "9.9.9.9" })
})

test("serializeSettings round-trips through loadSettings", function() {
  var settings = { linkPingTargets: false, wifiPingTarget: "10.0.0.1", ethernetPingTarget: "10.0.0.2" }
  assert.deepStrictEqual(M.loadSettings(M.serializeSettings(settings)), settings)
})

tempHomes.concat(stubDirs).forEach(function(dir) { fs.rmSync(dir, { recursive: true, force: true }) })

console.log(passed + " passed, " + failed + " failed")
process.exit(failed === 0 ? 0 : 1)
