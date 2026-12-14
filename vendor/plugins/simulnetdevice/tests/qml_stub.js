var path = require("path")
var command = path.basename(process.argv[1])
var args = process.argv.slice(2).join(" ")
var output = ""
var delay = 0
if (command === "nmcli") {
  if (args.indexOf("GENERAL.STATE,GENERAL.CON-UUID") >= 0) {
    output = "100 (connected)\nW-1\n"
    delay = 300
  } else if (args.indexOf("GENERAL.CON-UUID") >= 0) {
    output = "W-1\n"
  } else if (args.indexOf("802-11-wireless.band,802-11-wireless.ssid") >= 0) {
    output = "a\nHome\n"
  } else if (args.indexOf("wifi list ifname") >= 0) {
    output = "*:2412 MHz:Home\n:5180 MHz:Home\n"
    delay = 200
  } else if (args.indexOf("ipv4.method,ipv4.addresses") >= 0) {
    output = "auto\n\n\n\n-1\n-1\nTest wired profile\n"
  } else if (args.indexOf("ipv4.method,ipv4.route-metric") >= 0) {
    output = "auto\n-1\n-1\nTest wireless profile\n"
  }
} else if (command === "omarchy-network-band") {
  output = "selected\t5\nband\t2.4\navailable\t2.4 5\n"
  delay = 200
} else if (command === "ip") {
  output = "[]\n"
} else if (command === "omarchy") {
  output = "[]\n"
}
setTimeout(function() { process.stdout.write(output) }, delay)
