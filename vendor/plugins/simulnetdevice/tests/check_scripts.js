// Runs shellcheck on every bash script Model.js builds, taken from the
// command builders' real argv. Exits non-zero on any finding, on a missing
// shellcheck, or when an exported *Command builder isn't listed here.

var childProcess = require("child_process")
var Model = require("../Model.js")

var builders = {
  bandCommand: function() { return Model.bandCommand("5", "wlan0", "W-1") },
  bandStatusCommand: function() { return Model.bandStatusCommand("wlan0") },
  ethernetStatusCommand: function() { return Model.ethernetStatusCommand("eth0", true, "1.1.1.1") },
  wifiStatusCommand: function() { return Model.wifiStatusCommand("wlan0", true, "1.1.1.1") },
  routeCommand: function() { return Model.routeCommand() },
  conflictCheckCommand: function() { return Model.conflictCheckCommand() },
  connectDeviceCommand: function() { return Model.connectDeviceCommand("eth0") },
  disconnectDeviceCommand: function() { return Model.disconnectDeviceCommand("eth0") },
  reconnectCommand: function() { return Model.reconnectCommand("U", "eth0") },
  applyProfileCommand: function() { return Model.applyProfileCommand("U", "eth0", true, ["ipv4.method", "auto"]) },
  routeMetricCommand: function() { return Model.routeMetricCommand({ uuid: "A", iface: "eth0" }, { uuid: "B", iface: "wlan0" }, 100, 600) },
  stateIoCommand: function() { return Model.stateIoCommand("read", "/tmp/example-home", "profiles.json") }
}

var failed = false

Object.keys(Model).forEach(function(name) {
  if (/Command$/.test(name) && typeof Model[name] === "function" && !builders[name]) {
    console.error("not checked: Model." + name)
    failed = true
  }
})

var scripts = {}
Object.keys(builders).forEach(function(name) {
  var argv = builders[name]()
  var at = argv.indexOf("bash")
  if (at < 0 || argv[at + 1] !== "-c") {
    console.error("no bash -c script: Model." + name)
    failed = true
    return
  }
  var script = argv[at + 2]
  if (!scripts[script]) scripts[script] = []
  scripts[script].push(name)
})

Object.keys(scripts).forEach(function(script) {
  var names = scripts[script].join(", ")
  var result = childProcess.spawnSync("shellcheck", ["--shell=bash", "-"], { input: script, encoding: "utf8" })
  if (result.error) {
    console.error("shellcheck not found: " + result.error.message)
    process.exit(2)
  }
  if (result.status !== 0) {
    console.error("FAIL " + names + "\n" + result.stdout + result.stderr)
    failed = true
  } else {
    console.log("ok   " + names)
  }
})

process.exit(failed ? 1 : 0)
