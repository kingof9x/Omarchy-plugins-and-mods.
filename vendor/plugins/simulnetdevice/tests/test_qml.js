// Runs QML checks with Quickshell and the installed Omarchy controls.
var fs = require("fs")
var os = require("os")
var path = require("path")
var url = require("url")
var childProcess = require("child_process")

var suite = process.argv[2] || "WifiPassword"
var nativePopup = suite === "NativePopup"
var marker = nativePopup ? "NATIVE_POPUP_RESULT" : suite === "WifiPassword" ? "WIFI_PASSWORD_RESULT" : "NETWORK_STATE_RESULT"
if (nativePopup && !process.env.WAYLAND_DISPLAY) throw new Error("Native popup checks need an active Wayland session.")
if (nativePopup && process.env.SIMULNETDEVICE_TEST_ARTIFACTS) fs.mkdirSync(process.env.SIMULNETDEVICE_TEST_ARTIFACTS, { recursive: true, mode: 0o700 })
var shellDir = path.resolve(process.env.OMARCHY_SHELL_DIR || path.join(process.env.OMARCHY_PATH || "/usr/share/omarchy", "shell"))
;["Commons", "Ui"].forEach(function(name) {
  if (!fs.existsSync(path.join(shellDir, name, "qmldir"))) {
    throw new Error("Missing Omarchy " + name + " module in " + shellDir + "; set OMARCHY_SHELL_DIR to the shell directory.")
  }
})
var imports = fs.mkdtempSync(path.join(os.tmpdir(), "simulnetdevice-qml-"))
try {
  fs.mkdirSync(path.join(imports, "qs"))
  fs.symlinkSync(path.join(shellDir, "Commons"), path.join(imports, "qs", "Commons"))
  var ui = path.join(imports, "qs", "Ui")
  fs.mkdirSync(ui)
  fs.readdirSync(path.join(shellDir, "Ui")).forEach(function(name) {
    if (nativePopup || name !== "KeyboardPanel.qml") fs.symlinkSync(path.join(shellDir, "Ui", name), path.join(ui, name))
  })
  if (!nativePopup) fs.copyFileSync(path.join(__dirname, "fixtures", "KeyboardPanel.qml"), path.join(ui, "KeyboardPanel.qml"))
  fs.mkdirSync(path.join(imports, "home"))
  fs.mkdirSync(path.join(imports, "bin"))
  var stub = "#!/usr/bin/env node\n" + fs.readFileSync(path.join(__dirname, "qml_stub.js"), "utf8")
  ;["nmcli", "ip", "ping", "omarchy-network-band", "omarchy"].forEach(function(name) {
    fs.writeFileSync(path.join(imports, "bin", name), stub, { mode: 0o755 })
  })
  var config = path.join(imports, "shell.qml")
  fs.writeFileSync(config, "import " + JSON.stringify(url.pathToFileURL(__dirname).href) + " as Tests\nTests." + suite + " {}\n")
  var result = childProcess.spawnSync("quickshell", ["--no-color", "--path", config], {
    env: Object.assign({}, process.env, {
      QT_QPA_PLATFORM: nativePopup ? "wayland" : "offscreen",
      HOME: path.join(imports, "home"),
      PATH: path.join(imports, "bin") + path.delimiter + process.env.PATH,
      QML_IMPORT_PATH: imports + (process.env.QML_IMPORT_PATH ? path.delimiter + process.env.QML_IMPORT_PATH : "")
    }),
    encoding: "utf8",
    timeout: 20000
  })
  var output = (result.stdout || "") + (result.stderr || "")
  var summary = output.match(new RegExp(marker + " (\\d+) (\\d+)"))
  if (result.error || result.status !== 0 || !summary || Number(summary[1]) < 2 || Number(summary[2]) !== 0) {
    process.stderr.write(output)
    if (result.error) console.error(result.error.message)
    process.exitCode = 1
  } else {
    console.log(suite + " runtime checks passed")
  }
} finally {
  fs.rmSync(imports, { recursive: true, force: true })
}
