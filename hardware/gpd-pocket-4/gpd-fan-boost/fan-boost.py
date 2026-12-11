#!/usr/bin/python3 -I
"""GPD Pocket 4: add two higher fan speeds on top of the firmware curve.

The firmware (EC) curve stays in charge (pwm1_enable=2) until the CPU gets
hot. Then this takes manual control: speed 3 (pwm 192, ~4300 rpm) from
70 C, speed 4 (pwm 255, ~5350 rpm) from 80 C. Below 62 C for 10 s it hands
control back to the firmware. On any exit it restores automatic mode,
because in manual mode the gpd_fan driver holds the fan fixed regardless of
temperature. pwm1_enable=0 means FULL speed on this driver, never write it.
"""
import glob, os, signal, sys, time

LEVELS = {3: 192, 4: 255}
ENTER3, ENTER4 = 70.0, 80.0      # C: switch up
LEAVE4, LEAVE3 = 74.0, 62.0      # C: switch down
HOLD_DOWN = 10.0                 # s below LEAVE3 before returning to auto
POLL = 2.0

def hwmon(name):
    for d in glob.glob("/sys/class/hwmon/hwmon*"):
        try:
            if open(d + "/name").read().strip() == name:
                return d
        except OSError:
            pass
    sys.exit(f"fan-boost: hwmon '{name}' not found")

FAN = hwmon("gpdfan")
TEMP = hwmon("k10temp") + "/temp1_input"   # Tctl

def write(f, v):
    with open(f"{FAN}/{f}", "w") as fh:
        fh.write(str(v))

def read_temp():
    return int(open(TEMP).read()) / 1000.0

def restore(*_):
    try:
        write("pwm1_enable", 2)
    finally:
        sys.exit(0)

signal.signal(signal.SIGTERM, restore)
signal.signal(signal.SIGINT, restore)

speed, cool_since = 0, None   # 0 = firmware curve
try:
    write("pwm1_enable", 2)
    while True:
        t = read_temp()
        new = speed
        if t >= ENTER4:
            new = 4
        elif speed == 4 and t >= LEAVE4:
            new = 4
        elif t >= ENTER3 or (speed and t >= LEAVE3):
            new = 3
        elif speed:
            cool_since = cool_since or time.monotonic()
            new = 0 if time.monotonic() - cool_since >= HOLD_DOWN else speed
        if t >= LEAVE3:
            cool_since = None
        if new != speed:
            print(f"fan-boost: {t:.1f} C -> speed {new or 'auto'}", flush=True)
        if new:
            # Re-assert every poll: the EC can reset mode after resume.
            write("pwm1_enable", 1)
            write("pwm1", LEVELS[new])
        elif speed:
            write("pwm1_enable", 2)
        speed = new
        time.sleep(POLL)
finally:
    write("pwm1_enable", 2)
