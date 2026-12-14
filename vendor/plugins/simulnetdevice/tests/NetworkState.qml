import QtQuick
import QtTest
import Quickshell.Networking
import qs.Ui
import qs.Commons as Commons
import ".." as Plugin

TestCase {
  id: tests
  name: "NetworkState"
  when: true
  visible: true
  implicitWidth: 500
  implicitHeight: 500

  QtObject {
    id: bar
    property color foreground: "white"
    property color urgent: "red"
    property color barForeground: foreground
    property string fontFamily: "monospace"
    property string position: "top"
    property int barSize: 30
    property bool vertical: false
    property bool foregroundAnimationEnabled: false
    function showTooltip(item, text) {}
    function hideTooltip(item) {}
  }
  QtObject { id: network; property string name: "Home"; property int security: WifiSecurityType.Wpa2Psk; property bool connected: true; property bool known: true; property real signalStrength: 0.8 }
  QtObject { id: wifiMock; property int type: DeviceType.Wifi; property string name: "lo"; property string address: "wifi"; property bool connected: true; property bool scannerEnabled: false; property var networks: ({ values: [network] }) }
  QtObject { id: wiredMock; property int type: DeviceType.Wired; property string name: "lo"; property string address: "wired"; property bool connected: true; property bool hasLink: true }
  QtObject {
    id: queue
    property var calls: []
    function isBusy(target) { return false }
    function enqueue(targets, kind, label, command, callback) {
      calls = calls.concat([{ targets: targets, kind: kind, command: command, callback: callback }])
      return calls.length
    }
  }
  Component { id: ethernetComponent; Plugin.EthernetSection { width: 450; function findDevice(type) { return wiredMock } } }
  Component { id: wifiComponent; Plugin.WifiSection { width: 450; radioEnabled: true; function findDevice(type) { return wifiMock } } }
  Component { id: bandComponent; Plugin.WifiSection { width: 450; radioEnabled: true; function findDevice(type) { return wifiMock } } }
  Component { id: panelComponent; Plugin.Panel {} }
  Component { id: statsComponent; Plugin.StatsGrid { width: 450 } }
  Component { id: mutationComponent; Plugin.MutationQueue {} }
  property var section: null

  function check(actual, expected) {
    if (actual !== expected) console.error("MISMATCH", actual, "EXPECTED", expected)
    compare(actual, expected)
  }
  function findItem(item, predicate) {
    if (predicate(item)) return item
    var children = item.children || []
    for (var i = 0; i < children.length; i++) {
      var found = findItem(children[i], predicate)
      if (found) return found
    }
    return null
  }
  function createSection(component) {
    section = createTemporaryObject(component, tests, { bar: bar, mutations: queue })
    verify(section !== null)
    return section
  }
  function init() {
    queue.calls = []
    wifiMock.name = "lo"
    wiredMock.connected = true
    wiredMock.hasLink = true
  }
  function createBandSection() {
    createSection(bandComponent)
    section.info = { uuid: "W-1" }
    section.bandInfo = { selected: "auto", band: "2.4", available: "2.4 5" }
    section.setBand("5")
    check(queue.calls.length, 1)
    return queue.calls[0].callback
  }
  function test_band_completion_belongs_to_its_profile() {
    var complete = createBandSection()
    section.info = { uuid: "W-2" }
    complete(0, "")
    check(section.pendingBand, "")
    check(section.bandCheckTarget, "")
    check(queue.calls.length, 1)
  }
  function test_band_completion_belongs_to_its_adapter() {
    var complete = createBandSection()
    wifiMock.name = "other"
    complete(0, "")
    check(section.pendingBand, "")
    check(section.bandCheckTarget, "")
    check(queue.calls.length, 1)
  }
  function test_band_readback_belongs_to_its_profile() {
    var complete = createBandSection()
    complete(0, "")
    check(section.bandCheckTarget, "5")
    section.info = { uuid: "W-2" }
    wait(700)
    check(section.bandCheckTarget, "")
    check(section.pendingBand, "")
    check(queue.calls.length, 1)
  }
  function test_band_mismatch_rolls_back_once() {
    var complete = createBandSection()
    complete(0, "")
    tryVerify(function() { return queue.calls.length === 2 }, 2500)
    check(section.pendingBand, "auto")
    queue.calls[1].callback(0, "")
    tryCompare(section, "bandCheckTarget", "", 2500)
    check(queue.calls.length, 2)
  }
  function test_mac_changes_keep_the_same_adapter_state() {
    createSection(wifiComponent)
    section.info = { uuid: "W-1" }
    var key = section.deviceKey
    wifiMock.address = "cloned"
    check(section.deviceKey, key)
    check(section.uuid, "W-1")
  }
  function test_closed_status_reads_keep_live_fallback_state() {
    var components = [ethernetComponent, wifiComponent]
    for (var i = 0; i < components.length; i++) {
      var item = createSection(components[i])
      item.opened = true
      wait(40)
      item.opened = false
      wait(700)
      check(item.statusFresh, false)
      check(item.uuid, "")
      item.destroy()
      section = null
    }
  }
  function test_reopened_status_waits_for_a_current_read() {
    createSection(ethernetComponent)
    section.opened = true
    wait(40)
    section.opened = false
    section.opened = true
    tryCompare(section, "statusFresh", true, 3000)
    verify(section.statusGeneration >= 3)
    section.opened = false
    wiredMock.connected = false
    check(section.isConnected, false)
    wiredMock.connected = true
    check(section.isConnected, true)
  }
  function test_dhcp_pending_covers_every_non_auto_method() {
    createSection(ethernetComponent)
    var methods = ["manual", "link-local", "shared", "disabled", "auto"]
    for (var i = 0; i < methods.length; i++) {
      section.info = { uuid: "E-1", method: methods[i] }
      section.selectMode("auto")
      check(section.dhcpPending, methods[i] !== "auto")
    }
  }
  function test_controller_ports_hide_profile_mutations() {
    var components = [ethernetComponent, wifiComponent]
    for (var i = 0; i < components.length; i++) {
      var item = createSection(components[i])
      item.info = { uuid: "PORT-1", active: "1", ipv4_supported: "0", controller: "br0" }
      check(item.hasProfile, false)
      check(item.showAutoRoute, false)
      if (i === 1) {
        item.bandInfo = { selected: "5", band: "5", available: "2.4 5" }
        check(item.canSelectBand, false)
      }
      item.destroy()
      section = null
    }
    check(queue.calls.length, 0)
  }
  function test_shared_target_label_uses_the_theme_accent() {
    var stats = createTemporaryObject(statsComponent, tests, { bar: bar, linkPingTargets: true })
    verify(stats !== null)
    stats.openPingTargetEditor()
    wait(180)
    var label = findItem(stats, function(item) { return item.text === "On" })
    verify(label !== null)
    check(label.color.toString(), Commons.Color.accent.toString())
  }
  function test_ping_tool_errors_clear_loss_and_reconnect() {
    var stats = createTemporaryObject(statsComponent, tests, { bar: bar, canReconnect: true })
    for (var i = 0; i < 5; i++) stats.info = { internet_ping_ms: "", sample_time: i }
    check(stats.showReconnect, true)
    stats.info = { ping_error: "1" }
    check(stats.internetPingSamples.length, 0)
    check(stats.showReconnect, false)
    check(stats.pingUnavailable, true)
    verify(findItem(stats, function(item) { return item.text === "Unavailable" }) !== null)
  }
  function test_collapsed_profile_editor_releases_navigation() {
    createSection(ethernetComponent)
    wait(100)
    section.info = { uuid: "E-1", method: "manual", cfg_address: "10.0.0.2/24" }
    section.setFields("10.0.0.2/24", "", "")
    var profiles = findItem(section, function(item) { return typeof item.startAdding === "function" })
    verify(profiles !== null)
    profiles.stateLoaded = true
    for (var i = 0; i < 2; i++) {
      section.selectMode("manual")
      profiles.startAdding()
      wait(180)
      check(section.anyFieldFocused, true)
      section.selectMode(i === 0 ? "manual" : "auto")
      check(profiles.addingProfile, false)
      check(section.anyFieldFocused, false)
    }
  }
  function test_profile_save_rejects_an_oversize_process_payload() {
    createSection(ethernetComponent)
    wait(100)
    var profiles = findItem(section, function(item) { return typeof item.startAdding === "function" })
    verify(profiles !== null)
    profiles.stateLoaded = true
    profiles.profiles = [{ name: "Large", address: "x".repeat(150000), gateway: "", dns: "" }]
    profiles.dirty = true
    profiles.persist()
    verify(profiles.stateError.indexOf("64 KB") >= 0)
    check(profiles.dirty, true)
  }
  function test_apply_completion_does_not_restore_state_on_another_profile() {
    createSection(ethernetComponent)
    section.info = { uuid: "E-1", active: "1", method: "auto" }
    section.selectMode("manual")
    section.setFields("10.0.0.2/24", "", "")
    section.manualEntryOpen = true
    section.applyDraft()
    check(queue.calls.length, 1)
    section.info = { uuid: "E-2", active: "1", method: "auto" }
    queue.calls[0].callback(0, "")
    check(section.undoOffer, null)
    check(section.manualEntryOpen, true)
  }
  function test_route_change_waits_for_wifi_api_actions() {
    var panel = createTemporaryObject(panelComponent, tests, { bar: bar })
    verify(panel !== null)
    var wifi = panel.sectionFor("wifi")
    var ethernet = panel.sectionFor("ethernet")
    ethernet.info = { uuid: "E-1" }
    var scan = findItem(wifi, function(item) { return typeof item.runNetworkAction === "function" })
    verify(scan !== null)
    scan.actionKind = "connect"
    check(wifi.busy, true)
    panel.changeRouteMetrics("ethernet", false)
    var mutations = findItem(panel, function(item) { return typeof item.enqueue === "function" })
    check(mutations.queue.pending.length, 0)
    check(mutations.queue.current, null)
    scan.actionKind = ""
  }
  function test_height_capped_popup_reaches_all_profiles_and_manual_entry() {
    var panel = createTemporaryObject(panelComponent, tests, { bar: bar, visible: true })
    verify(panel !== null)
    var ethernet = panel.sectionFor("ethernet")
    ethernet.info = { uuid: "E-1", method: "manual", cfg_address: "10.0.0.2/24" }
    ethernet.selectMode("manual")
    var profiles = findItem(ethernet, function(item) { return typeof item.startAdding === "function" })
    verify(profiles !== null)
    wait(100)
    var rows = []
    for (var i = 0; i < 50; i++) rows.push({ name: "Profile " + i, address: "10.0.0.2/24", gateway: "", dns: "" })
    profiles.profiles = rows
    wait(200)
    var viewport = findItem(panel, function(item) { return typeof item.revealItem === "function" })
    verify(viewport !== null)
    verify(viewport.contentHeight > viewport.height, "Popup content exceeds the capped viewport")
    check(viewport.height, 320)
    viewport.contentY = viewport.contentHeight - viewport.height
    var manual = findItem(ethernet, function(item) { return item.text === "Enter manually…" })
    verify(manual !== null)
    var top = manual.mapToItem(viewport, 0, 0).y
    if (!(top >= 0 && top + manual.height <= viewport.height + 1)) console.error("MANUAL POSITION", top, manual.height, viewport.height)
    verify(top >= 0 && top + manual.height <= viewport.height + 1)
    panel.cursorActive = true
    panel.jumpCursor("ethernet", ethernet.navGroupIds.indexOf("profile:Profile 49"))
    wait(100)
    var lastRow = findItem(profiles, function(item) { return item.text === "Profile 49" })
    verify(lastRow !== null)
    top = lastRow.mapToItem(viewport, 0, 0).y
    if (!(top >= 0 && top + lastRow.height <= viewport.height + 1)) console.error("LAST ROW POSITION", top, lastRow.height, viewport.height)
    verify(top >= 0 && top + lastRow.height <= viewport.height + 1)
    manual.clicked()
    wait(200)
    viewport.contentY = viewport.contentHeight - viewport.height
    verify(ethernet.manualEntryOpen)
    var dns = findItem(ethernet, function(item) { return item.placeholderText === "DNS servers (optional, space or comma separated)" })
    verify(dns !== null)
    top = dns.mapToItem(viewport, 0, 0).y
    verify(top >= 0 && top + dns.height <= viewport.height + 1)
  }
  function test_missing_command_releases_queued_targets() {
    var mutations = createTemporaryObject(mutationComponent, tests)
    var codes = []
    mutations.enqueue(["wifi"], "fixture", "missing", ["simulnetdevice-missing-tool"], function(code) { codes.push(code) })
    mutations.enqueue(["ethernet"], "fixture", "next", ["true"], function(code) { codes.push(code) })
    tryVerify(function() { return codes.length === 2 }, 1000)
    check(codes[0], 127)
    check(codes[1], 0)
    check(mutations.queue.current, null)
    check(mutations.busyTargets.length, 0)
  }
  function test_callback_failure_keeps_the_queue_moving() {
    var mutations = createTemporaryObject(mutationComponent, tests)
    var finished = false
    mutations.enqueue(["wifi"], "fixture", "callback", ["true"], function(code) { throw new Error("Fixture callback failed") })
    mutations.enqueue(["ethernet"], "fixture", "next", ["true"], function(code) { finished = true })
    tryVerify(function() { return finished }, 1000)
    check(mutations.queue.current, null)
    check(mutations.busyTargets.length, 0)
  }
  function cleanup() {
    console.log("TEST", qtest_results.functionName, "failed:", qtest_results.failed)
    if (section) { section.opened = false; section = null }
  }
  function cleanupTestCase() { console.log("NETWORK_STATE_RESULT", qtest_results.passCount, qtest_results.failCount) }
}
