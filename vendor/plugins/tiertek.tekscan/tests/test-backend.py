#!/usr/bin/env python3
"""Offline tests for bin/tekscan: range grammar, OUI lookup, NetBIOS parsing,
and the closed grammars that keep hostile input out of command lines."""
import importlib.util
import json
import os
import struct
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BIN = HERE.parent / "bin" / "tekscan"
TERM = HERE.parent / "bin" / "tekscan-term"

spec = importlib.util.spec_from_loader("tekscan", loader=None)
mod = importlib.util.module_from_spec(spec)
mod.__file__ = str(BIN)
exec(compile(BIN.read_text(), str(BIN), "exec"), mod.__dict__)

failures = 0


def check(name, cond):
    global failures
    print(("ok   " if cond else "FAIL ") + name)
    if not cond:
        failures += 1


# ---- range grammar
check("cidr /24 → 254", len(mod.parse_range("192.168.1.0/24")) == 254)
check("cidr /30 → 2", mod.parse_range("10.0.0.0/30") == ["10.0.0.1", "10.0.0.2"])
check("short dash range", mod.parse_range("10.1.1.5-7") == ["10.1.1.5", "10.1.1.6", "10.1.1.7"])
check("full dash range", mod.parse_range("10.1.1.254-10.1.2.1") == ["10.1.1.254", "10.1.1.255", "10.1.2.0", "10.1.2.1"])
check("mixed list de-dups", mod.parse_range("10.0.0.1, 10.0.0.1 10.0.0.2") == ["10.0.0.1", "10.0.0.2"])
for bad in ["", "hello", "10.0.0.1-", "10.0.0.9-2", "10.0.0.0/8", "::1/128", "10.0.0.1; rm -rf /", "10.0.0.1-999"]:
    try:
        mod.parse_range(bad)
        check(f"rejects {bad!r}", False)
    except ValueError:
        check(f"rejects {bad!r}", True)

import time as _t
_t0 = _t.time()
try:
    mod.parse_range("10.0.0.0/8")
except ValueError:
    pass
check("/8 is refused before 16M addresses are built", _t.time() - _t0 < 0.5)
check("csv cell guards formulas", [mod.cell(v) for v in ["=HYPERLINK(1)", "+1", "-x", "@SUM", "nas.lan", "", None]]
      == ["'=HYPERLINK(1)", "'+1", "'-x", "'@SUM", "nas.lan", "", ""])

# ---- grammars
check("is_ip", mod.is_ip("192.168.0.1") and not mod.is_ip("192.168.0.256") and not mod.is_ip("1.2.3.4 x") and not mod.is_ip("1.2.3"))
check("is_mac", mod.is_mac("aa:bb:cc:dd:ee:ff") and mod.is_mac("AA:BB:CC:DD:EE:FF") and not mod.is_mac("aa-bb-cc-dd-ee-ff") and not mod.is_mac("aa:bb:cc:dd:ee"))

# ---- vendor
check("locally administered → Private", mod.vendor_for("02:11:22:33:44:55") == "Private (randomized)")
check("bad mac → empty", mod.vendor_for("nope") == "")
if any(os.path.exists(p) for p in mod.OUI_FILES):
    check("OUI lookup (Ubiquiti)", "ubiquiti" in mod.vendor_for("d0:21:f9:00:00:00").lower())
else:
    print("skip OUI lookup (no OUI file on this machine)")

# ---- NetBIOS node-status parsing on a synthetic reply
def nb_reply(names, mac, qdcount=0):
    hdr = struct.pack(">HHHHHH", 0x1EEE, 0x8400, qdcount, 1, 0, 0)
    q = b""
    if qdcount:
        q = b"\x20" + b"A" * 32 + b"\x00" + struct.pack(">HH", 0x21, 1)
    ans_name = b"\x20" + b"A" * 32 + b"\x00"
    body = bytes([len(names)])
    for label, suffix, flags in names:
        body += label.encode("latin-1").ljust(15, b" ") + bytes([suffix]) + struct.pack(">H", flags)
    body += bytes(int(x, 16) for x in mac.split(":"))
    body += b"\x00" * 40  # statistics
    return hdr + q + ans_name + struct.pack(">HHIH", 0x21, 1, 0, len(body)) + body

pkt = nb_reply([("WORKGROUP", 0x00, 0x8400), ("WIN11-DEV", 0x00, 0x0400), ("WIN11-DEV", 0x20, 0x0400)], "bc:24:11:91:36:7d")
check("nbstat computer/workgroup/mac", mod.parse_nbstat(pkt) == ("WIN11-DEV", "WORKGROUP", "bc:24:11:91:36:7d"))
pkt2 = nb_reply([("HESTIA", 0x00, 0x0400)], "48:45:e6:0e:bf:05", qdcount=1)
check("nbstat with echoed question", mod.parse_nbstat(pkt2) == ("HESTIA", "", "48:45:e6:0e:bf:05"))
check("nbstat garbage → empty", mod.parse_nbstat(b"\x00" * 20) == ("", "", ""))
check("nbstat short → empty", mod.parse_nbstat(b"") == ("", "", ""))

# ---- kind guessing
def host(**kw):
    h = {"ip": "10.0.0.9", "ports": [], "vendor": "", "netbios": ""}
    h.update(kw)
    return h
check("kind gateway", mod.guess_kind(host(ip="10.0.0.1"), "10.0.0.1", set()) == "gateway")
check("kind self", mod.guess_kind(host(ip="10.0.0.5"), "", {"10.0.0.5"}) == "self")
check("kind proxmox", mod.guess_kind(host(ports=[22, 8006]), "", set()) == "proxmox")
check("kind synology is nas not printer", mod.guess_kind(host(ports=[80, 631, 515, 5000], vendor="Synology Incorporated"), "", set()) == "nas")
check("kind mac is apple not windows", mod.guess_kind(host(ports=[22, 88, 445, 5900], vendor="Apple, Inc."), "", set()) == "apple")
check("kind windows by rdp", mod.guess_kind(host(ports=[135, 445, 3389]), "", set()) == "windows")
check("kind windows by netbios", mod.guess_kind(host(ports=[445], netbios="PC1"), "", set()) == "windows")
check("kind printer", mod.guess_kind(host(ports=[80, 9100]), "", set()) == "printer")
check("kind vm", mod.guess_kind(host(ports=[22], vendor="Proxmox Server Solutions GmbH"), "", set()) == "vm")
check("kind unknown", mod.guess_kind(host(), "", set()) == "unknown")

# ---- the CLI refuses hostile input
def cli(*args):
    p = subprocess.run([sys.executable, str(BIN), *args], capture_output=True, text=True)
    return p.returncode, p.stdout

rc, out = cli("wol", "aa:bb:cc:dd:ee:ff; touch /tmp/pwned")
check("cli wol rejects injection", rc != 0 and '"error"' in out)
rc, out = cli("netbios", "$(id)")
check("cli netbios rejects non-ip", rc != 0)
rc, out = cli("scan", "1.2.3.4 && id")
check("cli scan rejects non-range", rc != 0 and "not an address" in out)
rc, out = cli("parse-range", "192.168.0.1-254")
check("cli parse-range", rc == 0 and json.loads(out)["count"] == 254)

# ---- tekscan-term validates on its own side
for bad in ["1.2.3.4; id", "$(id)", "example.com", "1.2.3.4 5", "-oProxyCommand=id"]:
    p = subprocess.run(["bash", str(TERM), "ping", bad], capture_output=True, text=True)
    check(f"tekscan-term refuses {bad!r}", p.returncode == 2 and "refusing" in p.stderr)
p = subprocess.run(["bash", str(TERM), "ssh", "1.2.3.4", "22; id"], capture_output=True, text=True)
check("tekscan-term refuses bad port", p.returncode == 2)
p = subprocess.run(["bash", str(TERM), "bogus", "1.2.3.4"], capture_output=True, text=True)
check("tekscan-term refuses unknown action", p.returncode == 2)

print(f"\n{'ALL PASSED' if failures == 0 else str(failures) + ' FAILED'}")
sys.exit(1 if failures else 0)
