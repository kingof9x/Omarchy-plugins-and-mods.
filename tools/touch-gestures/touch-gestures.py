#!/usr/bin/python3 -I
"""Touchscreen helper (any laptop). Pinch to zoom terminals, touch in Claude Code.

Made on the GPD Pocket 4 (gpd-pinch-zoom); made hardware-neutral on 2026-12-12 for the
Pixelbook Go (Claude Code session, asked by kingof9x). It now finds by itself:
  - the touchscreen: the first input device with direct touch and multitouch slots
    (override: TOUCH_DEVICE="<evdev name>" in the service),
  - the built-in panel: the first eDP-*, LVDS-* or DSI-* output (override: TOUCH_MONITOR),
  - the touch rotation: the touch dock's file if there is one, else the panel's own
    Hyprland transform (3 on the GPD Pocket 4's portrait panel, 0 on landscape panels),
  - the desktop user's home: the owner of the Hyprland socket.

Pinch to zoom (2026-12-08): when two fingers spread apart or squeeze together,
and the focused Hyprland window is a terminal (foot, Alacritty, Ghostty, kitty),
it presses that terminal's zoom shortcut through a virtual keyboard named
"Touch Gestures Pinch Zoom". Other apps are left alone, because browsers and image
viewers handle pinch themselves.

Touch in Claude Code (2026-12-10, Claude Code sessions, requested by kingof9x):
Claude Code's full-screen view asks the terminal for mouse reports. Then Ghostty
sends a touch as a mouse press and drag. The result: a swipe did not scroll, and
touches selected and copied text. So this script now takes the touchscreen for
itself (an evdev "grab") and decides for each touch:

  - The finger comes down on a window that runs a "claude" program, and no bar or
    popup is on top: Ghostty does not get the touch. Instead:
      - a swipe up or down sends mouse-wheel steps (virtual mouse "Touch Gestures
        Scroll"),
      - a short tap sends a left click at the finger (it opens links, moves the
        cursor),
      - a pinch still zooms.
  - Any other place: the touch goes on unchanged through a copy of the touchscreen
    named "Touch Gestures Touchscreen". Apps see a normal touchscreen.

If the script stops or crashes, the kernel ends the grab, and the real touchscreen
works normally again. If the device goes away (suspend, hibernate), the script
exits and systemd restarts it, which picks the device up again.

  pinch-zoom.py           run
  pinch-zoom.py --test    check the gesture logic with made-up touches, no devices
"""
import glob
import json
import math
import os
import pwd
import socket
import sys
import time

DEVICE_NAME = os.environ.get("TOUCH_DEVICE", "")  # empty: find the touchscreen (GPD Pocket 4: "NVTK0603:00 0603:F001")
UINPUT_NAME = "Touch Gestures Pinch Zoom"
STEP = 1.25          # distance ratio between fingers for one zoom step
MIN_START = 150      # ignore pinches that start with fingers closer than this (device units)

# Touch in Claude Code settings (2026-12-10, Claude Code session, for kingof9x).
# Distances are parts of the screen height (0..1).
SCROLL_UINPUT_NAME = "Touch Gestures Scroll"        # virtual mouse: wheel and clicks
TOUCH_UINPUT_NAME = "Touch Gestures Touchscreen"     # copy of the touchscreen for all other touches
SCROLL_START = 0.03  # the finger must move this far up or down before scrolling starts
SCROLL_STEP = 0.15   # finger travel for one mouse-wheel step. Bigger = slower scrolling.
# The user can change SCROLL_STEP without root: put "step = <number>" in this file.
# The script reads it each time all fingers lift.
STEP_FILE = "~/.config/touch-scroll.conf"  # in the desktop user's home (see user_home())
TAP_MOVE = 0.02      # a tap moves less than this
TAP_TIME = 0.5       # a tap is shorter than this (seconds)
SCROLL_PROGRAM = "claude"  # handle touches only on windows that run this program
# Layers on top of windows. A touch on these goes on unchanged (as a real touch).
# Not in this list: big layers that are mostly empty (notifications, the hidden dock).
# Over a Claude window, those still get the click, because the click goes to the top surface.
PASS_LAYER_LEVELS = ("2", "3")
IGNORE_LAYERS = {"omarchy-notifications", "omarchy-dock"}
MONITOR = os.environ.get("TOUCH_MONITOR", "")  # empty: the built-in panel (eDP-*, LVDS-*, DSI-*)
INTERNAL_PREFIXES = ("eDP-", "LVDS-", "DSI-")
# Touchscreen rotation, saved by the touch dock (kingof9x.tomb-stone), in the desktop user's home.
# If not found: the panel's own Hyprland transform.
TRANSFORM_FILE = "~/.local/state/kingof9x.tomb-stone/touch-transform"

# Program behind the focused window -> (zoom in, zoom out) as lists of key names.
# Matched on the process name, not the window class: Omarchy runs foot under
# several app ids (org.omarchy.terminal, org.omarchy.agent, ...).
TERMINALS = {
    "foot": (["LEFTCTRL", "EQUAL"], ["LEFTCTRL", "MINUS"]),
    "alacritty": (["LEFTCTRL", "EQUAL"], ["LEFTCTRL", "MINUS"]),
    "ghostty": (["LEFTCTRL", "EQUAL"], ["LEFTCTRL", "MINUS"]),
    "kitty": (["LEFTCTRL", "LEFTSHIFT", "EQUAL"], ["LEFTCTRL", "LEFTSHIFT", "MINUS"]),
}


class Pinch:
    """Turns multitouch slot updates into zoom steps: +1 (in), -1 (out).

    It also keeps the position of each finger (self.touches), which the rest of
    the script uses."""

    def __init__(self):
        self.slot = 0
        self.touches = {}   # slot -> [x, y]; present while the finger is down
        self.base = None    # finger distance at the last step

    def distance(self):
        if len(self.touches) != 2:
            return None
        (x1, y1), (x2, y2) = self.touches.values()
        return math.hypot(x1 - x2, y1 - y2)

    def set_slot(self, slot):
        self.slot = slot

    def tracking(self, tid):
        if tid < 0:
            self.touches.pop(self.slot, None)
        else:
            self.touches[self.slot] = [None, None]
        self.base = None    # finger count changed: start over

    def position(self, axis, value):
        if self.slot in self.touches:
            self.touches[self.slot][axis] = value

    def frame(self):
        """Call on SYN_REPORT. Returns a list of steps to apply."""
        if any(None in p for p in self.touches.values()):
            return []
        d = self.distance()
        if d is None:
            self.base = None
            return []
        if self.base is None:
            self.base = d if d >= MIN_START else None
            return []
        steps = []
        while d >= self.base * STEP:
            steps.append(1)
            self.base *= STEP
        while d <= self.base / STEP:
            steps.append(-1)
            self.base /= STEP
        return steps


def to_screen(u, v, transform):
    """Turn a touch position (0..1 on each touchscreen axis) into a screen position (0..1).

    transform is the Hyprland touchdevice transform (0..3). On the GPD Pocket 4 the panel
    is portrait and the desktop normally uses transform 3 (landscape); landscape panels use 0.
    Measured on 2026-12-10 with transform 3: top-left of the screen is u=1, v=0;
    bottom-right is u=0, v=1. So screen x = v and screen y = 1 - u."""
    if transform == 1:
        return 1 - v, u
    if transform == 2:
        return 1 - u, 1 - v
    if transform == 3:
        return v, 1 - u
    return u, v


class Swipe:
    """Turns one-finger up/down movement into mouse-wheel steps.

    frame() returns (began, steps). began is True once, when a swipe starts.
    Each step is +1 (finger moved down: content moves down, like on a phone)
    or -1 (finger moved up)."""

    def __init__(self):
        self.reset()
        self.step = SCROLL_STEP
        self.blocked = False  # True after two fingers touched, until all fingers lift

    def reset(self):
        self.start = None     # screen position where the finger came down
        self.scrolling = False
        self.ref = 0.0        # screen y of the last step

    def frame(self, points):
        """points: list of screen positions (x, y), one per finger that is down."""
        if not points:
            self.blocked = False
            self.reset()
            return False, []
        if len(points) > 1 or self.blocked:
            self.blocked = True   # a pinch: do not scroll until all fingers lift
            self.reset()
            return False, []
        x, y = points[0]
        if self.start is None:
            self.start = (x, y)
            return False, []
        began = False
        if not self.scrolling:
            dx, dy = x - self.start[0], y - self.start[1]
            if abs(dy) < SCROLL_START or abs(dy) <= abs(dx):
                return False, []
            self.scrolling = True
            self.ref = y
            began = True
        steps = []
        while y - self.ref >= self.step:
            steps.append(1)
            self.ref += self.step
        while self.ref - y >= self.step:
            steps.append(-1)
            self.ref -= self.step
        return began, steps


class Tap:
    """Finds a short one-finger tap without movement. frame() returns the tap position once, at lift."""

    def __init__(self):
        self.start = None
        self.t0 = 0.0
        self.ok = False

    def frame(self, points, now):
        if points and self.start is None:
            self.start, self.t0, self.ok = points[0], now, len(points) == 1
            return None
        if points:
            if len(points) > 1:
                self.ok = False
            else:
                x, y = points[0]
                if math.hypot(x - self.start[0], y - self.start[1]) >= TAP_MOVE:
                    self.ok = False
            return None
        if self.start is None:
            return None
        start, ok = self.start, self.ok and now - self.t0 < TAP_TIME
        self.start = None
        return start if ok else None


def hypr(cmd):
    """Send one command to the Hyprland socket (root can reach it). Returns the reply, or b"" on error."""
    socks = glob.glob("/run/user/*/hypr/*/.socket.sock")
    socks.sort(key=lambda p: os.path.getmtime(p), reverse=True)
    for path in socks:
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.settimeout(0.5)
                s.connect(path)
                s.sendall(cmd)
                data = b""
                while chunk := s.recv(65536):
                    data += chunk
            return data
        except OSError:
            continue
    return b""


def user_home():
    """Home folder of the desktop user: the owner of the newest Hyprland socket."""
    socks = glob.glob("/run/user/*/hypr/*/.socket.sock")
    socks.sort(key=lambda p: os.path.getmtime(p), reverse=True)
    for path in socks:
        try:
            return pwd.getpwuid(os.stat(path).st_uid).pw_dir
        except (OSError, KeyError):
            continue
    return os.path.expanduser("~")


def in_home(path):
    return os.path.join(user_home(), path[2:]) if path.startswith("~/") else path


def panel(mons):
    """The built-in panel from a monitors list (or the one named in TOUCH_MONITOR)."""
    for m in mons or []:
        name = m.get("name", "")
        if (MONITOR and name == MONITOR) or (not MONITOR and name.startswith(INTERNAL_PREFIXES)):
            return m
    return None


def hypr_json(cmd):
    try:
        return json.loads(hypr(cmd) or b"null")
    except ValueError:
        return None


def focused_program():
    """Process name of the focused window."""
    try:
        pid = (hypr_json(b"j/activewindow") or {}).get("pid", 0)
        with open(f"/proc/{int(pid)}/comm") as f:
            return f.read().strip()
    except (OSError, ValueError, TypeError, AttributeError):
        return ""


_runs_cache = {}


def runs_program(pid, name):
    """True if a process called name runs below pid (child, grandchild, ...). Cached for 3 s."""
    hit = _runs_cache.get((pid, name))
    if hit and time.monotonic() - hit[0] < 3:
        return hit[1]
    children = {}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            with open(f"/proc/{d}/stat") as f:
                stat = f.read()
            comm = stat[stat.index("(") + 1:stat.rindex(")")]
            ppid = int(stat[stat.rindex(")") + 2:].split()[1])
        except (OSError, ValueError, IndexError):
            continue
        children.setdefault(ppid, []).append((int(d), comm))
    found = False
    todo = [pid]
    while todo and not found:
        for child, comm in children.get(todo.pop(), []):
            if comm == name:
                found = True
                break
            todo.append(child)
    _runs_cache[(pid, name)] = (time.monotonic(), found)
    return found


def inside(px, py, x, y, w, h):
    return x <= px < x + w and y <= py < y + h


def claude_at(sx, sy):
    """Screen position (0..1) -> (gx, gy) in Hyprland layout pixels if a Claude window is there
    with no bar or popup on top, else None."""
    mon = panel(hypr_json(b"j/monitors"))
    if not mon:
        return None
    w, h = mon["width"] / mon["scale"], mon["height"] / mon["scale"]
    if mon["transform"] % 2:
        w, h = h, w
    gx, gy = mon["x"] + sx * w, mon["y"] + sy * h

    layers = (hypr_json(b"j/layers") or {}).get(mon["name"], {}).get("levels", {})
    for level in PASS_LAYER_LEVELS:
        for layer in layers.get(level, []):
            if layer.get("namespace") in IGNORE_LAYERS:
                continue
            if inside(gx, gy, layer["x"], layer["y"], layer["w"], layer["h"]):  # layer x, y are layout pixels
                return None

    spaces = {mon["activeWorkspace"]["id"], (mon.get("specialWorkspace") or {}).get("id")}
    hits = [c for c in (hypr_json(b"j/clients") or [])
            if c.get("mapped") and not c.get("hidden") and c["workspace"]["id"] in spaces
            and inside(gx, gy, c["at"][0], c["at"][1], c["size"][0], c["size"][1])]
    if not hits:
        return None
    # Top window: fullscreen first, then floating, then the most recently focused.
    top = min(hits, key=lambda c: (not c.get("fullscreen"), not c.get("floating"), c.get("focusHistoryID", 99)))
    if not runs_program(int(top.get("pid", 0)), SCROLL_PROGRAM):
        return None
    return int(gx), int(gy)


def read_step():
    """Finger travel for one wheel step, from STEP_FILE ("step = 0.15"). SCROLL_STEP if not set."""
    try:
        with open(in_home(STEP_FILE)) as f:
            for line in f:
                key, _, value = line.partition("=")
                if key.strip() == "step":
                    step = float(value.split("#")[0])
                    if 0.005 <= step <= 1:
                        return step
    except (OSError, ValueError):
        pass
    return SCROLL_STEP


def read_transform():
    try:
        with open(in_home(TRANSFORM_FILE)) as f:
            return int(f.read().strip()) % 4
    except (OSError, ValueError):
        pass
    mon = panel(hypr_json(b"j/monitors"))
    try:
        return int(mon["transform"]) % 4 if mon else 0
    except (KeyError, TypeError, ValueError):
        return 0


def find_touchscreen(InputDevice, list_devices, e):
    """DEVICE_NAME if set, else the first direct-touch device with multitouch slots."""
    for path in list_devices():
        d = InputDevice(path)
        if DEVICE_NAME:
            if d.name == DEVICE_NAME:
                return d
            continue
        if d.name.startswith("Touch Gestures"):
            continue  # our own virtual copy
        abs_codes = {c for c, _ in d.capabilities().get(e.EV_ABS, [])}
        if e.INPUT_PROP_DIRECT in d.input_props() and e.ABS_MT_SLOT in abs_codes:
            return d
    return None


def self_test():
    p = Pinch()
    for slot, tid, x in ((0, 1, 1000), (1, 2, 1300)):
        p.set_slot(slot); p.tracking(tid); p.position(0, x); p.position(1, 1000)
    p.frame()
    p.set_slot(1); p.position(0, 1400)          # 400 / 300 = 1.33 -> one step in
    assert p.frame() == [1], "spread"
    p.position(0, 1200)                         # 200 vs base 375 -> 1.875x closer: two steps out
    assert p.frame() == [-1, -1], "squeeze"
    p.tracking(-1)                              # one finger lifted
    assert p.frame() == [] and p.base is None

    # Touch scroll.
    w = Swipe()
    w.step = 0.05
    assert w.frame([(0.5, 0.5)]) == (False, [])
    assert w.frame([(0.5, 0.51)]) == (False, []), "small moves do not scroll"
    assert w.frame([(0.6, 0.52)]) == (False, []), "sideways moves do not scroll"
    began, steps = w.frame([(0.5, 0.6)])
    assert began and steps == [], "swipe starts"
    assert w.frame([(0.5, 0.71)]) == (False, [1, 1]), "finger down: two steps"
    assert w.frame([(0.5, 0.60)]) == (False, [-1, -1]), "finger up: two steps back"
    w.frame([(0.5, 0.6), (0.7, 0.6)])           # second finger: a pinch
    assert w.frame([(0.5, 0.9)]) == (False, []), "no scroll after a pinch"
    w.frame([])                                 # all fingers up
    assert w.frame([(0.5, 0.5)]) == (False, [])

    # Rotation, from the calibration taps of 2026-12-10 (transform 3).
    assert to_screen(0.99, 0.01, 3) == (0.01, 1 - 0.99), "top-left"
    assert to_screen(0.01, 0.97, 3) == (0.97, 1 - 0.01), "bottom-right"
    assert to_screen(0.2, 0.3, 0) == (0.2, 0.3)

    # Taps.
    t = Tap()
    assert t.frame([(0.5, 0.5)], 0.0) is None
    assert t.frame([(0.505, 0.5)], 0.1) is None
    assert t.frame([], 0.2) == (0.5, 0.5), "short tap"
    t.frame([(0.5, 0.5)], 1.0); assert t.frame([], 1.9) is None, "too long"
    t.frame([(0.5, 0.5)], 2.0); t.frame([(0.5, 0.6)], 2.1); assert t.frame([], 2.2) is None, "moved"
    t.frame([(0.5, 0.5)], 3.0); t.frame([(0.5, 0.5), (0.6, 0.6)], 3.1)
    assert t.frame([], 3.2) is None, "two fingers"
    print("ok")


def main():
    from evdev import InputDevice, UInput, ecodes as e, list_devices

    dev = find_touchscreen(InputDevice, list_devices, e)
    if dev is None:
        print("touchscreen not available yet", file=sys.stderr)
        return 1
    caps = dev.capabilities()
    abs_codes = {c for c, _ in caps.get(e.EV_ABS, [])}
    if e.ABS_MT_SLOT not in abs_codes or e.ABS_MT_POSITION_X not in abs_codes:
        print(f"{dev.path} has no multitouch slots; refusing", file=sys.stderr)
        return 2

    keys = sorted({getattr(e, "KEY_" + k) for combo in TERMINALS.values() for side in combo for k in side})
    ui = UInput({e.EV_KEY: keys}, name=UINPUT_NAME)
    # Virtual mouse. It needs buttons and X/Y, or libinput does not treat it as a mouse.
    mouse = UInput({e.EV_KEY: [e.BTN_LEFT, e.BTN_RIGHT, e.BTN_MIDDLE],
                    e.EV_REL: [e.REL_X, e.REL_Y, e.REL_WHEEL, e.REL_WHEEL_HI_RES]},
                   name=SCROLL_UINPUT_NAME)
    # Copy of the touchscreen: same axes, ranges and "direct touch" property.
    tcaps = {t: c for t, c in dev.capabilities(absinfo=True).items() if t not in (e.EV_SYN, e.EV_FF)}
    vtouch = UInput(tcaps, name=TOUCH_UINPUT_NAME, vendor=dev.info.vendor, product=dev.info.product,
                    bustype=dev.info.bustype, input_props=dev.input_props())
    try:
        dev.grab()
        grabbed = True
    except OSError as err:
        print(f"cannot grab the touchscreen ({err}); Claude windows will not get taps", file=sys.stderr)
        grabbed = False
    print(f"running on {dev.name} ({dev.path}); grabbed={grabbed}", file=sys.stderr)

    pinch, swipe, tap = Pinch(), Swipe(), Tap()
    ax, ay = dev.absinfo(e.ABS_MT_POSITION_X), dev.absinfo(e.ABS_MT_POSITION_Y)
    transform = read_transform()
    route = None      # for the touch now down: "claude" (handled here) or "pass" (sent on)
    frame = []        # events since the last SYN_REPORT
    slot_before = 0   # active slot at the start of the frame

    def screen_points():
        pts = []
        for x, y in pinch.touches.values():
            if x is None or y is None:
                continue
            u = (x - ax.min) / max(1, ax.max - ax.min)
            v = (y - ay.min) / max(1, ay.max - ay.min)
            pts.append(to_screen(u, v, transform))
        return pts

    def move_pointer(gx, gy):
        hypr(f"/dispatch hl.dsp.cursor.move({{ x = {gx}, y = {gy} }})".encode())

    def click(gx, gy):
        move_pointer(gx, gy)
        mouse.write(e.EV_KEY, e.BTN_LEFT, 1); mouse.syn()
        mouse.write(e.EV_KEY, e.BTN_LEFT, 0); mouse.syn()

    def global_xy(sx, sy):
        mon = panel(hypr_json(b"j/monitors"))
        if not mon:
            return None
        w, h = mon["width"] / mon["scale"], mon["height"] / mon["scale"]
        if mon["transform"] % 2:
            w, h = h, w
        return int(mon["x"] + sx * w), int(mon["y"] + sy * h)

    def send_state():
        """When a touch starts to go to the copy: send the full finger state first.
        The copy did not see the touches that went to Claude, so it can be out of step."""
        for slot, (x, y) in pinch.touches.items():
            vtouch.write(e.EV_ABS, e.ABS_MT_SLOT, slot)
            if x is not None:
                vtouch.write(e.EV_ABS, e.ABS_MT_POSITION_X, x)
            if y is not None:
                vtouch.write(e.EV_ABS, e.ABS_MT_POSITION_Y, y)
        vtouch.write(e.EV_ABS, e.ABS_MT_SLOT, slot_before)

    def press(names):
        codes = [getattr(e, "KEY_" + k) for k in names]
        for c in codes:
            ui.write(e.EV_KEY, c, 1)
        ui.syn()
        for c in reversed(codes):
            ui.write(e.EV_KEY, c, 0)
        ui.syn()

    try:
        for ev in dev.read_loop():
            if ev.type == e.EV_ABS:
                if ev.code == e.ABS_MT_SLOT:
                    pinch.set_slot(ev.value)
                elif ev.code == e.ABS_MT_TRACKING_ID:
                    pinch.tracking(ev.value)
                elif ev.code == e.ABS_MT_POSITION_X:
                    pinch.position(0, ev.value)
                elif ev.code == e.ABS_MT_POSITION_Y:
                    pinch.position(1, ev.value)
            if not (ev.type == e.EV_SYN and ev.code == e.SYN_REPORT):
                frame.append(ev)
                continue

            # One full frame is here.
            # Read the rotation again when a new touch starts (2026-12-10, Claude Code session, for kingof9x).
            # Before, it was read only when all fingers lifted. Then the first touch after a turn
            # used the old rotation: the tap went to the wrong place, or the touch went to Ghostty
            # and selected text. The log showed this: portrait touch read as transform=3.
            if route is None and pinch.touches:
                transform = read_transform()
            points = screen_points()
            if route is None and points:
                route = "pass"
                where = None
                if grabbed:
                    try:
                        where = claude_at(*points[0])
                    except Exception as err:  # never lose touches because of a bug here
                        print(f"claude_at failed: {err}", file=sys.stderr)
                        where = None
                    if where:
                        route = "claude"
                        move_pointer(*where)
                if route == "pass" and grabbed:
                    send_state()
                # The per-touch log line was removed here (2026-12-10, Claude Code session, for kingof9x).
                # The portrait fix is confirmed. To get the log back, see /etc commit e6deba4.

            if route == "pass" and grabbed:
                for fev in frame:
                    vtouch.write(fev.type, fev.code, fev.value)
                vtouch.syn()
            frame = []

            if not pinch.touches:
                transform = read_transform()   # the touch dock may have turned the screen
                swipe.step = read_step()       # the user may have changed the speed
            began, wheel = swipe.frame(points)
            tapped = tap.frame(points, time.monotonic())
            if route == "claude":
                for w in wheel:
                    mouse.write(e.EV_REL, e.REL_WHEEL, w)
                    mouse.write(e.EV_REL, e.REL_WHEEL_HI_RES, 120 * w)
                    mouse.syn()
                if tapped:
                    xy = global_xy(*tapped)
                    if xy:
                        click(*xy)
            steps = pinch.frame()
            if steps:
                combo = TERMINALS.get(focused_program())
                if combo:
                    for s in steps:
                        press(combo[0] if s > 0 else combo[1])
            if not pinch.touches:
                route = None
            slot_before = pinch.slot
    except OSError:
        return 1  # device went away; systemd restarts us
    finally:
        if grabbed:
            try:
                dev.ungrab()
            except OSError:
                pass
        ui.close()
        mouse.close()
        vtouch.close()
    return 0


if __name__ == "__main__":
    if "--test" in sys.argv:
        self_test()
        sys.exit(0)
    sys.exit(main())
