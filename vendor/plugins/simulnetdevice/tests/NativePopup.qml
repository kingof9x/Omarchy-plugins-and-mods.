import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Networking
import qs.Commons as Commons
import ".." as Plugin

ShellRoot {
  id: root
  property var popup: null

  QtObject {
    id: bar
    property color foreground: Commons.Color.foreground
    property color urgent: "red"
    property color barForeground: foreground
    property string fontFamily: "monospace"
    property string position: "top"
    property int barSize: 30
    property bool vertical: false
    property bool foregroundAnimationEnabled: false
    property var activePopout: null
    function showTooltip(item, text) {}
    function hideTooltip(item) {}
    function requestPopout(owner) { activePopout = owner }
    function releasePopout(owner) { if (activePopout === owner) activePopout = null }
  }
  QtObject {
    id: network
    property string name: "Password network"
    property int security: WifiSecurityType.Wpa2Psk
    property bool connected: false
    property bool known: false
    property real signalStrength: 0.8
  }
  QtObject { id: device; property bool scannerEnabled: false; property var networks: ({ values: [network] }) }
  Component {
    id: nearbyNetwork
    QtObject {
      property string name: "Nearby"
      property int security: WifiSecurityType.Wpa2Psk
      property bool connected: false
      property bool known: false
      property real signalStrength: 0.5
    }
  }
  PanelWindow {
    id: anchor
    anchors { top: true; left: true; right: true }
    implicitHeight: bar.barSize
    exclusiveZone: 0
    color: "transparent"
    Plugin.Panel { id: panel; bar: bar }
  }

  function findObject(object, predicate, seen) {
    if (!object || (typeof object !== "object") || seen.indexOf(object) >= 0) return null
    seen.push(object)
    if (predicate(object)) return object
    var lists = [object.children || [], object.resources || [], object.data || []]
    var content = object.contentItem
    if (content) lists.push(content.length !== undefined ? content : [content])
    for (var at = 0; at < lists.length; at++) {
      for (var i = 0; i < lists[at].length; i++) {
        var found = findObject(lists[at][i], predicate, seen)
        if (found) return found
      }
    }
    return null
  }
  function find(object, predicate) { return findObject(object, predicate, []) }

  Component.onCompleted: Qt.callLater(function() {
    root.popup = root.find(panel, function(object) { return typeof object.fittedContentHeight === "function" && object.availableCardHeight !== undefined })
    if (!root.popup) { console.error("Native popup was not created"); Qt.quit(); return }
    panel.open()
  })

  TestCase {
    id: tests
    name: "NativePopup"
    parent: root.popup && root.popup.contentItem.length ? root.popup.contentItem[0] : null
    when: root.popup !== null && root.popup.backingWindowVisible && parent !== null
    property var wifi: null
    property var ethernet: null
    property var scan: null
    property var profiles: null
    property var viewport: null
    property bool captureComplete: false

    function check(actual, expected) {
      if (actual !== expected) console.error("MISMATCH", actual, "EXPECTED", expected)
      compare(actual, expected)
    }

    function initTestCase() {
      wifi = panel.sectionFor("wifi")
      ethernet = panel.sectionFor("ethernet")
      wait(800)
      ;[wifi, ethernet].forEach(function(section) {
        var timer = root.find(section, function(object) { return object.interval === 3000 && object.repeat === true })
        if (timer) timer.running = false
      })
      scan = root.find(wifi, function(object) { return typeof object.runNetworkAction === "function" })
      profiles = root.find(ethernet, function(object) { return typeof object.startAdding === "function" })
      viewport = root.find(root.popup, function(object) { return typeof object.revealItem === "function" })
      verify(scan !== null && profiles !== null && viewport !== null)
      scan.device = device
      wifi.radioEnabled = true
      wifi.info = { uuid: "W-1", nmstate: "100 (connected)", method: "auto" }
      wifi.statusFresh = true
      ethernet.info = { uuid: "E-1", active: "1", carrier: "1", nmstate: "100 (connected)", method: "manual", cfg_address: "10.0.0.2/24" }
      ethernet.statusFresh = true
      profiles.stateLoaded = true
      wait(200)
    }
    function test_native_surface_fits_the_screen() {
      verify(root.popup.anchorWindow !== null)
      verify(root.popup.screenH > 0)
      verify(root.popup.contentHeight <= root.popup.availableCardHeight)
      verify(root.popup.contentWidth <= root.popup.availableCardWidth)
      verify(viewport.height > 0)
      tryCompare(tests.Window.window, "active", true, 2000)
    }
    function test_close_and_reopen_restores_native_keyboard_focus() {
      panel.close()
      tryCompare(root.popup, "backingWindowVisible", false, 2000)
      panel.open()
      tryCompare(root.popup, "backingWindowVisible", true, 2000)
      tryCompare(tests.Window.window, "active", true, 2000)
    }
    function test_password_focus_survives_native_refresh() {
      scan.openPasswordPrompt(scan.wifiNetworks[0].key)
      wait(180)
      var field = root.find(scan, function(object) { return object.placeholderText === "Password" && object.visible })
      if (!field) console.error("Missing password field", scan.passwordKey, scan.active, scan.wifiNetworks.length)
      verify(field !== null)
      tryCompare(field, "activeFocus", true, 2000)
      keyClick("a"); keyClick("b"); keyClick("c"); keyClick("d")
      check(scan.passwordText, "abcd")
      field.select(1, 3)
      var networks = [network]
      for (var i = 0; i < 1000; i++) networks.push(createTemporaryObject(nearbyNetwork, tests, { name: "Nearby " + i, signalStrength: i / 1000 }))
      device.networks = { values: networks }
      wait(100)
      scan.syncWifiNetworks()
      wait(3200)
      check(root.find(scan, function(object) { return object.placeholderText === "Password" && object.visible }), field)
      check(field.selectedText, "bc")
      check(field.activeFocus, true)
      keyClick("x")
      check(scan.passwordText, "axd")
      keyClick(Qt.Key_Escape)
      check(scan.passwordKey, "")
      check(wifi.anyFieldFocused, false)
      device.networks = { values: [network] }
    }
    function test_saved_profiles_scroll_and_reveal_keyboard_targets() {
      var rows = []
      for (var i = 0; i < 50; i++) rows.push({ name: "Profile " + i, address: "10.0.0.2/24", gateway: "", dns: "" })
      profiles.profiles = rows
      ethernet.selectMode("manual")
      wait(200)
      verify(viewport.contentHeight > viewport.height)
      panel.cursorActive = true
      panel.jumpCursor("ethernet", ethernet.navGroupIds.indexOf("profile:Profile 49"))
      wait(100)
      var last = root.find(profiles, function(object) { return object.text === "Profile 49" })
      verify(last !== null)
      var top = last.mapToItem(viewport, 0, 0).y
      verify(top >= 0 && top + last.height <= viewport.height + 1)
      panel.jumpCursor("ethernet", ethernet.navGroupIds.indexOf("manual-toggle"))
      keyClick(Qt.Key_Return)
      tryCompare(ethernet, "manualEntryOpen", true, 1000)
      var address = root.find(ethernet, function(object) { return object.placeholderText === "IP address/prefix (e.g. 192.168.1.50/24)" })
      verify(address !== null)
      tryCompare(address, "activeFocus", true, 1000)
      wait(200)
      top = address.mapToItem(viewport, 0, 0).y
      if (!(top >= 0 && top + address.height <= viewport.height + 1)) console.error("ADDRESS POSITION", top, address.height, viewport.height)
      verify(top >= 0 && top + address.height <= viewport.height + 1)
      verify(root.popup.contentHeight <= root.popup.availableCardHeight)
      var artifactDir = Quickshell.env("SIMULNETDEVICE_TEST_ARTIFACTS")
      if (artifactDir) {
        verify(tests.parent.grabToImage(function(result) {
          tests.captureComplete = result.saveToFile(artifactDir + "/native-popup.png")
        }))
        tryCompare(tests, "captureComplete", true, 2000)
      }
    }
    function cleanup() {
      console.log("TEST", qtest_results.functionName, "failed:", qtest_results.failed)
      scan.cancelPasswordPrompt()
    }
    function cleanupTestCase() {
      panel.close()
      console.log("NATIVE_POPUP_RESULT", qtest_results.passCount, qtest_results.failCount)
    }
  }
}
