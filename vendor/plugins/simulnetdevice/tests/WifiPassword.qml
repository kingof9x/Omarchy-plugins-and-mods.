import QtQuick
import QtTest
import Quickshell.Networking
import qs.Ui
import ".." as Plugin

TestCase {
  id: tests
  name: "WifiPassword"
  when: true
  visible: true
  implicitWidth: 500
  implicitHeight: 500

  QtObject { id: bar; property color foreground: "white"; property color urgent: "red"; property string fontFamily: "monospace" }
  QtObject {
    id: net
    property string name: "Password network"
    property int security: WifiSecurityType.Wpa2Psk
    property bool connected: false
    property bool known: false
    property real signalStrength: 0.8
    property string submitted: ""
    property bool failStart: false
    function connectWithPsk(value) {
      if (failStart) throw new Error("Fixture start failure")
      submitted = value
    }
  }
  QtObject {
    id: other
    property string name: "Other network"
    property int security: WifiSecurityType.Wpa2Psk
    property bool connected: false
    property bool known: false
    property real signalStrength: 0.6
  }
  Component {
    id: extraNetwork
    QtObject {
      property string name: "Extra network"
      property int security: WifiSecurityType.Wpa2Psk
      property bool connected: false
      property bool known: false
      property real signalStrength: 1
    }
  }
  QtObject { id: device; property var networks: ({ values: [net, other] }); property bool scannerEnabled: false }
  PanelKeyCatcher {
    id: keyCatcher
    anchors.fill: parent
    blocked: list.anyFieldFocused
    onBlockedChanged: if (!blocked) Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    Plugin.WifiScanList { id: list; width: 450; bar: bar; device: device; active: true }
  }

  function findField(item) {
    if (item.placeholderText === "Password" && item.visible) return item
    var children = item.children || []
    for (var i = 0; i < children.length; i++) {
      var found = findField(children[i])
      if (found) return found
    }
    return null
  }
  function check(actual, expected) { if (actual !== expected) console.error("MISMATCH", actual, "EXPECTED", expected); compare(actual, expected) }
  function typeText(text) { for (var i = 0; i < text.length; i++) keyClick(text[i]) }
  function init() {
    list.active = false
    list.device = device
    net.connected = false
    net.submitted = ""
    net.failStart = false
    list.blocked = false
    net.signalStrength = 0.8
    other.signalStrength = 0.6
    device.networks = { values: [net, other] }
    list.active = true
    list.syncWifiNetworks()
    wait(50)
  }
  function openDraft() {
    list.openPasswordPrompt(list.wifiNetworks[0].key)
    wait(150)
    var field = findField(list)
    verify(field !== null, "Password field is visible")
    tryCompare(field, "activeFocus", true)
    typeText("draftsecret")
    check(list.passwordText, "draftsecret")
    check(field.text, "draftsecret")
    return field
  }
  function test_periodic_refresh_preserves_editor() {
    var field = openDraft()
    field.select(2, 5)
    wait(3200)
    check(findField(list), field)
    check(field.text, "draftsecret")
    check(field.activeFocus, true)
    check(field.selectedText, "aft")
    check(list.anyFieldFocused, true)
    keyClick("x")
    check(list.passwordText, "drxsecret")
  }
  function test_reorder_preserves_editor() {
    var field = openDraft()
    field.cursorPosition = 3
    other.signalStrength = 0.99
    list.syncWifiNetworks()
    wait(50)
    check(list.wifiNetworks[1].network, net)
    check(findField(list), field)
    check(field.text, "draftsecret")
    check(field.activeFocus, true)
    check(field.cursorPosition, 3)
    keyClick("x")
    check(list.passwordText, "draxftsecret")
  }
  function test_editor_survives_rows_entering_and_leaving() {
    var field = openDraft()
    var extra = createTemporaryObject(extraNetwork, tests)
    device.networks = { values: [other, extra, net] }
    wait(50)
    check(findField(list), field)
    check(field.text, "draftsecret")
    check(field.activeFocus, true)
    device.networks = { values: [net] }
    wait(50)
    check(findField(list), field)
    check(field.text, "draftsecret")
    check(field.activeFocus, true)
  }
  function test_editor_survives_move_beyond_viewport() {
    var field = openDraft()
    var networks = [net, other]
    for (var i = 0; i < 10; i++) networks.push(createTemporaryObject(extraNetwork, tests, { name: "Extra " + i }))
    device.networks = { values: networks }
    wait(200)
    check(findField(list), field)
    check(field.text, "draftsecret")
    check(field.activeFocus, true)
    keyClick("x")
    check(list.passwordText, "draftsecretx")
  }
  function test_crowded_scan_reorders_keep_editor_selection_and_focus() {
    var field = openDraft()
    field.select(2, 5)
    var networks = [net, other]
    for (var i = 0; i < 1000; i++) networks.push(createTemporaryObject(extraNetwork, tests, { name: "Nearby " + i, signalStrength: i / 1000 }))
    device.networks = { values: networks }
    wait(100)
    check(findField(list), field)
    check(field.selectedText, "aft")
    for (var i = 2; i < networks.length; i++) networks[i].signalStrength = 1 - networks[i].signalStrength
    list.syncWifiNetworks()
    wait(100)
    check(list.wifiNetworks.length, 1002)
    check(findField(list), field)
    check(field.selectedText, "aft")
    check(field.activeFocus, true)
    keyClick("x")
    check(list.passwordText, "drxsecret")
  }
  function test_replaced_network_object_keeps_the_keyed_editor() {
    var field = openDraft()
    var replacement = createTemporaryObject(extraNetwork, tests, { name: net.name, signalStrength: net.signalStrength })
    device.networks = { values: [replacement, other] }
    wait(50)
    check(findField(list), field)
    check(field.text, "draftsecret")
    check(field.activeFocus, true)
  }
  function test_cancel_clears_draft() {
    var field = openDraft()
    keyClick(Qt.Key_Escape)
    check(list.passwordKey, "")
    check(list.passwordText, "")
    check(list.anyFieldFocused, false)
    check(field.text, "")
    list.openPasswordPrompt(list.wifiNetworks[0].key)
    wait(150)
    check(findField(list).text, "")
    check(findField(list).activeFocus, true)
  }
  function test_network_disappearance_clears_draft() {
    openDraft()
    device.networks = { values: [other] }
    wait(50)
    check(list.passwordKey, "")
    check(list.passwordText, "")
    check(list.anyFieldFocused, false)
  }
  function test_submit_clears_draft_and_targets_network() {
    var field = openDraft()
    other.signalStrength = 0.99
    list.syncWifiNetworks()
    wait(50)
    keyClick(Qt.Key_Return)
    check(net.submitted, "draftsecret")
    check(list.passwordText, "")
    check(field.text, "")
    check(list.busy, true)
    net.connected = true
    check(list.passwordKey, "")
    check(list.busy, false)
  }
  function test_blocked_submit_preserves_the_password_draft() {
    var field = openDraft()
    list.blocked = true
    keyClick(Qt.Key_Return)
    check(list.passwordText, "draftsecret")
    check(field.text, "draftsecret")
    check(list.busy, false)
  }
  function test_failed_action_start_releases_busy_and_preserves_draft() {
    var field = openDraft()
    net.failStart = true
    keyClick(Qt.Key_Return)
    check(list.busy, false)
    check(list.passwordText, "draftsecret")
    check(field.text, "draftsecret")
    check(list.failureReason, "Couldn't start the network action.")
  }
  function test_inactive_scan_defers_rows_until_reopening() {
    list.active = false
    var rows = list.wifiNetworks
    device.networks = { values: [other] }
    check(list.wifiNetworks, rows)
    list.active = true
    wait(50)
    check(list.wifiNetworks.length, 1)
    check(list.wifiNetworks[0].network, other)
  }
  function cleanup() {
    console.log("TEST", qtest_results.functionName, "failed:", qtest_results.failed)
    list.clearNetworkAction()
    list.active = false
  }
  function cleanupTestCase() { console.log("WIFI_PASSWORD_RESULT", qtest_results.passCount, qtest_results.failCount) }
}
