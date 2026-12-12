#!/usr/bin/env python3
"""Lighter Hyprland look in power-saver.

In power-saver the internal panel drops to 60 Hz (from 144 Hz on the GPD Pocket 4;
a panel that only offers 60 Hz, like the Pixelbook Go's, keeps its mode) and blur and
animations are switched off, to save battery. Leaving power-saver reloads
Hyprland's config, which restores the saved mode, blur and animations. The
changes are made at runtime with `hyprctl eval` and never saved, so the monitor
panel's settings and Omarchy's toggles are left as they are.

Started from autostart.lua. Watches power-profiles-daemon on the system bus and
Hyprland's event socket (a config reload undoes the saver look, so it is
applied again).
"""

import json
import os
import select
import socket
import subprocess
import sys

# The built-in panel. Found by name: eDP-* (most laptops), LVDS-* or DSI-* (older
# laptops and tablets). Set POWER_SAVER_PANEL to pick another output by hand.
# (Was "eDP-1", the GPD Pocket 4's panel; detected since 2026-12-12 so the same
# script works on the Pixelbook Go and other machines.)
PANEL = os.environ.get("POWER_SAVER_PANEL", "")
INTERNAL_PREFIXES = ("eDP-", "LVDS-", "DSI-")
SAVER_RATE = 60
PPD = ("org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles")


def log(msg):
    print(msg, file=sys.stderr, flush=True)


def profile():
    out = subprocess.run(
        ["busctl", "--system", "get-property", PPD[0], PPD[1], PPD[0], "ActiveProfile"],
        capture_output=True, text=True,
    ).stdout.strip()
    return out[3:-1] if out.startswith('s "') else ""


def hypr(*args):
    return subprocess.run(["hyprctl", *args], capture_output=True, text=True).stdout


def panel():
    monitors = json.loads(hypr("-j", "monitors") or "[]")
    for m in monitors:
        if PANEL and m["name"] == PANEL:
            return m
        if not PANEL and m["name"].startswith(INTERNAL_PREFIXES):
            return m
    return None


def apply_saver():
    m = panel()
    if m:
        size = f'{m["width"]}x{m["height"]}'
        mode = f"{size}@{SAVER_RATE}.00Hz"
        if mode in m.get("availableModes", []) and round(m["refreshRate"]) != SAVER_RATE:
            hypr("eval", f'hl.monitor({{ output = "{m["name"]}", mode = "{size}@{SAVER_RATE}", '
                         f'position = "auto", scale = {m["scale"]}, transform = {m["transform"]} }})')
    hypr("eval", "hl.config({ decoration = { blur = { enabled = false } }, animations = { enabled = false } })")
    log("power-saver: 60 Hz, no blur or animations")


def restore():
    hypr("reload")
    log("left power-saver: config reloaded")


def main():
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    run = os.environ.get("XDG_RUNTIME_DIR")
    if not sig or not run:
        sys.exit("not in a Hyprland session")

    events = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    events.connect(f"{run}/hypr/{sig}/.socket2.sock")
    bus = subprocess.Popen(
        ["gdbus", "monitor", "--system", "--dest", PPD[0], "--object-path", PPD[1]],
        stdout=subprocess.PIPE, text=True, bufsize=1,
    )

    saver = profile() == "power-saver"
    if saver:
        apply_saver()

    buf = b""
    while True:
        ready, _, _ = select.select([events, bus.stdout], [], [])
        if bus.stdout in ready:
            line = bus.stdout.readline()
            if not line:
                sys.exit("gdbus monitor exited")
            if "ActiveProfile" in line:
                now = profile() == "power-saver"
                if now != saver:
                    saver = now
                    apply_saver() if saver else restore()
        if events in ready:
            chunk = events.recv(4096)
            if not chunk:
                sys.exit("Hyprland event socket closed")
            buf += chunk
            *lines, buf = buf.split(b"\n")
            if saver and any(l.startswith(b"configreloaded>>") for l in lines):
                apply_saver()


if __name__ == "__main__":
    main()
