#!/usr/bin/python3 -I
"""GPD Pocket 4: reverse the built-in touchpad's scroll direction.

The touchpad is a USB mouse emulator (HAILUCK keyboard, interface 1) whose
scroll wheel events run the opposite way to a normal mouse. This takes the
device over, flips its vertical and horizontal wheel events, and re-emits
everything else unchanged through a virtual mouse named "GPD Pocket 4
Touchpad". The desktop then sees a normal mouse, so one global scroll
direction setting applies to it and every other mouse alike.

If the device goes away (unplug, suspend, hibernate), the script exits and
systemd restarts it, which picks the device up again.
"""
import sys

from evdev import InputDevice, UInput, ecodes as e

DEVICE = "/dev/input/by-id/usb-HAILUCK_CO._LTD_USB_KEYBOARD-if01-event-mouse"
NAME = "GPD Pocket 4 Touchpad"
REVERSED = {e.REL_WHEEL, e.REL_WHEEL_HI_RES, e.REL_HWHEEL, e.REL_HWHEEL_HI_RES}


def main():
    try:
        dev = InputDevice(DEVICE)
    except OSError as err:
        print(f"touchpad not available yet: {err}", file=sys.stderr)
        return 1

    # Refuse anything that isn't the pointer interface, so the keyboard can
    # never be taken over by mistake.
    caps = dev.capabilities()
    if e.EV_REL not in caps or e.REL_WHEEL not in caps[e.EV_REL] or e.KEY_A in caps.get(e.EV_KEY, []):
        print(f"{DEVICE} is not the touchpad's pointer interface; refusing", file=sys.stderr)
        return 2

    ui = UInput.from_device(dev, name=NAME, vendor=dev.info.vendor, product=dev.info.product)
    dev.grab()
    try:
        for ev in dev.read_loop():
            if ev.type == e.EV_REL and ev.code in REVERSED:
                ui.write(ev.type, ev.code, -ev.value)
            else:
                ui.write(ev.type, ev.code, ev.value)
    except OSError:
        return 1  # device went away; systemd restarts us
    finally:
        try:
            dev.ungrab()
        except OSError:
            pass
        ui.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
