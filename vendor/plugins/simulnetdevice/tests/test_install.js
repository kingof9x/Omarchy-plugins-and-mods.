// Runs installed Omarchy plugin commands in temporary homes with local Git origins.
var assert = require("assert")
var fs = require("fs")
var os = require("os")
var path = require("path")
var cp = require("child_process")

var repo = path.resolve(__dirname, "..")
var previousRef = process.argv[2] || "46c765fe0ee43563ed06032af2e9af5efbe715c7"
var work = fs.mkdtempSync(path.join(os.tmpdir(), "simulnetdevice-install-"))
var log = []
function run(argv, options) {
  var result = cp.spawnSync(argv[0], argv.slice(1), Object.assign({ cwd: repo, encoding: "utf8", timeout: 90000, maxBuffer: 4 * 1024 * 1024 }, options || {}))
  log.push((result.stdout || "") + (result.stderr || ""))
  if (result.error || result.status !== 0) throw new Error(result.error ? result.error.message : argv[0] + " exited " + result.status)
  return result.stdout.trim()
}
function readState(model, home, name, env) { return run(model.stateIoCommand("read", home, name), { env: env }) }
function writeState(model, home, name, value, env) {
  run(model.stateIoCommand("write", home, name), { env: Object.assign({}, env, { SIMULNETDEVICE_STATE: value }) })
}
function environment(home) {
  fs.mkdirSync(home, { mode: 0o700 })
  fs.mkdirSync(path.join(home, "run"), { mode: 0o700 })
  return Object.assign({}, process.env, {
    HOME: home, XDG_CONFIG_HOME: path.join(home, ".config"),
    XDG_CACHE_HOME: path.join(home, ".cache"), XDG_DATA_HOME: path.join(home, ".local", "share"),
    XDG_STATE_HOME: path.join(home, ".local", "state"), XDG_RUNTIME_DIR: path.join(home, "run"),
    PATH: path.join(work, "bin") + path.delimiter + process.env.PATH
  })
}
try {
  var head = run(["git", "rev-parse", "HEAD"])
  var previous = run(["git", "rev-parse", previousRef + "^{commit}"])
  fs.mkdirSync(path.join(work, "bin"))
  var ipc = [
    "#!/usr/bin/env node",
    "const fs=require('fs'),path=require('path'),cp=require('child_process')",
    "const args=process.argv.slice(2),stateFile=path.join(process.env.HOME,'.test-shell.json')",
    "let state=fs.existsSync(stateFile)?JSON.parse(fs.readFileSync(stateFile,'utf8')):{}",
    "if(args[0]!=='shell')process.exit(1)",
    "if(args[1]==='listPlugins'){",
    " const r=cp.spawnSync('omarchy-plugin-catalog',[],{encoding:'utf8'});if(r.status!==0)process.exit(1)",
    " console.log(JSON.stringify(JSON.parse(r.stdout).map(p=>Object.assign(p,{enabled:!!state[p.id],canDisable:true}))))",
    "}else if(args[1]==='enablePlugin'||args[1]==='setPluginEnabled'){",
    " state[args[2]]=args[1]==='enablePlugin'||args[3]==='true';fs.writeFileSync(stateFile,JSON.stringify(state));console.log('ok')",
    "}else if(args[1]==='rescanPlugins')console.log('ok');else process.exit(1)"
  ].join("\n") + "\n"
  fs.writeFileSync(path.join(work, "bin", "omarchy-shell"), ipc, { mode: 0o755 })
  var origin = path.join(work, "origin.git")
  run(["git", "clone", "--bare", "--no-hardlinks", repo, origin])
  run(["git", "--git-dir", origin, "symbolic-ref", "HEAD", "refs/heads/install-check"])
  run(["git", "--git-dir", origin, "update-ref", "refs/heads/install-check", head])

  var fresh = path.join(work, "fresh"), freshEnv = environment(fresh)
  run(["omarchy", "plugin", "add", origin, "--enable", "--yes"], { env: freshEnv })
  var freshClone = path.join(fresh, ".config", "omarchy", "plugins", "simulnetdevice")
  assert.strictEqual(run(["git", "-C", freshClone, "rev-parse", "HEAD"]), head)
  assert.ok(fs.existsSync(path.join(freshClone, "CommandProcess.qml")))
  assert.ok(!fs.existsSync(path.join(fresh, ".config", "simulnetdevice")))
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(fresh, ".test-shell.json"))).simulnetdevice, true)
  run(["make", "validate"], { cwd: freshClone, env: freshEnv })

  run(["git", "--git-dir", origin, "update-ref", "refs/heads/install-check", previous])
  var upgraded = path.join(work, "upgraded"), upgradeEnv = environment(upgraded)
  run(["omarchy", "plugin", "add", origin, "--enable", "--yes"], { env: upgradeEnv })
  var clone = path.join(upgraded, ".config", "omarchy", "plugins", "simulnetdevice")
  assert.strictEqual(run(["git", "-C", clone, "rev-parse", "HEAD"]), previous)
  var stateDir = path.join(upgraded, ".config", "simulnetdevice")
  fs.mkdirSync(stateDir, { mode: 0o700 })
  var profiles = [{ name: "Office", address: "192.0.2.10/24", gateway: "192.0.2.1", dns: "1.1.1.1" }]
  var settings = { linkPingTargets: false, wifiPingTarget: "1.1.1.1", ethernetPingTarget: "8.8.8.8" }
  var files = { "profiles.json": JSON.stringify(profiles), "settings.json": JSON.stringify(settings), "hide-network-conflict-notice": "1" }
  Object.keys(files).forEach(function(name) { fs.writeFileSync(path.join(stateDir, name), files[name], { mode: 0o600 }) })
  run(["git", "--git-dir", origin, "update-ref", "refs/heads/install-check", head])
  run(["omarchy", "plugin", "update", "simulnetdevice", "--yes"], { env: upgradeEnv })
  assert.strictEqual(run(["git", "-C", clone, "rev-parse", "HEAD"]), head)
  Object.keys(files).forEach(function(name) { assert.strictEqual(fs.readFileSync(path.join(stateDir, name), "utf8"), files[name]) })
  var model = require(path.join(clone, "Model.js"))
  assert.deepStrictEqual(model.decodeProfiles(readState(model, upgraded, "profiles.json", upgradeEnv)).profiles, profiles)
  assert.deepStrictEqual(model.decodeSettings(readState(model, upgraded, "settings.json", upgradeEnv)).settings, settings)
  assert.strictEqual(readState(model, upgraded, "hide-network-conflict-notice", upgradeEnv), "1")
  profiles.push({ name: "Lab", address: "198.51.100.10/24", gateway: "", dns: "" })
  writeState(model, upgraded, "profiles.json", model.serializeProfiles(profiles), upgradeEnv)
  writeState(model, upgraded, "settings.json", model.serializeSettings(settings), upgradeEnv)
  assert.deepStrictEqual(model.decodeProfiles(readState(model, upgraded, "profiles.json", upgradeEnv)).profiles, profiles)
  assert.deepStrictEqual(model.decodeSettings(readState(model, upgraded, "settings.json", upgradeEnv)).settings, settings)
  var saved = Object.keys(files).map(function(name) { return fs.readFileSync(path.join(stateDir, name), "utf8") })
  run(["omarchy", "plugin", "remove", "simulnetdevice", "--yes"], { env: upgradeEnv })
  assert.ok(!fs.existsSync(clone))
  Object.keys(files).forEach(function(name, i) { assert.strictEqual(fs.readFileSync(path.join(stateDir, name), "utf8"), saved[i]) })
  console.log("Fresh install, update, state persistence, and removal checks passed")
} catch (error) {
  process.stderr.write(log.join("\n") + "\n" + error.stack + "\n")
  process.exitCode = 1
} finally {
  fs.rmSync(work, { recursive: true, force: true })
}
