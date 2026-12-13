#!/usr/bin/env node
// HostGrammar.js is a QML .pragma library; strip the pragma and evaluate it.
const fs = require("fs"), path = require("path"), vm = require("vm")
const src = fs.readFileSync(path.join(__dirname, "..", "HostGrammar.js"), "utf8").replace(/^\.pragma library\s*/, "")
const G = {}
vm.runInNewContext(src + "\nthis.isIp=isIp;this.isMac=isMac;this.isPort=isPort;this.ipKey=ipKey;this.webUrl=webUrl;this.webLabel=webLabel;this.icon=icon;this.kindLabel=kindLabel;", G)

let failures = 0
function check(name, cond) { console.log((cond ? "ok   " : "FAIL ") + name); if (!cond) failures++ }

check("isIp accepts", G.isIp("10.0.0.1") && G.isIp("255.255.255.255"))
check("isIp rejects", !G.isIp("10.0.0.256") && !G.isIp("10.0.0.1 ") && !G.isIp("10.0.0.1; id") && !G.isIp("") && !G.isIp(null) && !G.isIp("1.2.3"))
check("isMac", G.isMac("aa:bb:cc:dd:ee:ff") && G.isMac("AA:BB:CC:DD:EE:FF") && !G.isMac("aabbccddeeff") && !G.isMac("aa:bb:cc:dd:ee:ff;x"))
check("isPort", G.isPort(22) && G.isPort("65535") && !G.isPort(0) && !G.isPort(65536) && !G.isPort("22 x") && !G.isPort("-1"))
check("ipKey orders", G.ipKey("192.168.0.9") < G.ipKey("192.168.0.10") && G.ipKey("10.0.0.1") < G.ipKey("192.168.0.1"))
check("webUrl http default port", G.webUrl("10.0.0.1", 80) === "http://10.0.0.1/")
check("webUrl https default port", G.webUrl("10.0.0.1", 443) === "https://10.0.0.1/")
check("webUrl proxmox", G.webUrl("10.0.0.1", 8006) === "https://10.0.0.1:8006/")
check("webUrl unknown port → empty", G.webUrl("10.0.0.1", 22) === "")
check("webUrl bad ip → empty", G.webUrl("10.0.0.1/../x", 80) === "" && G.webUrl("evil.com", 80) === "")
check("webLabel", G.webLabel(11443) === "UniFi" && G.webLabel(1) === "")
check("icon fallback", G.icon("nonsense") === G.icon("unknown") && G.icon("windows") !== G.icon("unknown"))
check("kindLabel fallback", G.kindLabel("nonsense") === "Unknown")

console.log(failures ? `\n${failures} FAILED` : "\nALL PASSED")
process.exit(failures ? 1 : 0)
