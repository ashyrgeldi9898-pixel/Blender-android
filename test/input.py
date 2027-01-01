#!/usr/bin/env python3
"""Write commands for Android's `uinput` tool, which adds a USB mouse and keyboard to the device.

Goes the same way as real devices: kernel, system, pointer capture.
"""
import json
import sys

EV_SYN, EV_KEY, EV_REL = 0, 1, 2
REL_X, REL_Y, REL_WHEEL = 0, 1, 8
LEFT, RIGHT, MIDDLE, SIDE, EXTRA = 272, 273, 274, 275, 276
KEYS = {c: k for c, k in zip("qwertyuiop", range(16, 26))}
KEYS.update(zip("asdfghjkl", range(30, 39)))
KEYS.update(zip("zxcvbnm", range(44, 51)))
KEYS.update(esc=1, enter=28, shift=42, ctrl=29, alt=56, tab=15, backspace=14, f2=60, f12=88, space=57)
# One device with both, like a wireless set with a single receiver. Commands for separate devices
# would run at the same time.
MOUSE = KEYBOARD = 1
out = []


def command(device, what, **args):
    out.append(json.dumps({"id": device, "command": what, **args}))


def wait(ms):
    command(MOUSE, "delay", duration=ms)


def inject(device, *events):
    flat = []
    for event in events:
        flat += event
    command(device, "inject", events=flat + [EV_SYN, 0, 0])


def move(x, y, steps=20, pause=30):
    for _ in range(steps):
        inject(MOUSE, [EV_REL, REL_X, x], [EV_REL, REL_Y, y])
        command(MOUSE, "delay", duration=pause)


def button(code, down):
    inject(MOUSE, [EV_KEY, code, int(down)])
    command(MOUSE, "delay", duration=300)


def key(name, down=None):
    for state in ((1, 0) if down is None else (int(down),)):
        inject(KEYBOARD, [EV_KEY, KEYS[name], state])
        command(KEYBOARD, "delay", duration=150)


def wheel(amount):
    inject(MOUSE, [EV_REL, REL_WHEEL, amount])
    command(MOUSE, "delay", duration=300)


def register():
    command(MOUSE, "register", name="Test Mouse and Keyboard", vid=0x046D, pid=0x1001, bus="usb", configuration=[
        {"type": 100, "data": [EV_KEY, EV_REL]},
        {"type": 101, "data": list(range(1, 128)) + [LEFT, RIGHT, MIDDLE, SIDE, EXTRA]},
        {"type": 102, "data": [REL_X, REL_Y, REL_WHEEL]}])
    wait(3000)


register()
# The first key after connecting a keyboard takes the emulator seconds.
key("shift"); wait(5000)
settle = 5000
for step in sys.argv[1:]:
    if step == "center":
        # To the top left corner, then into the viewport.
        # Slowly, because the system accelerates the pointer.
        move(-200, -200, 12); move(5, 4, 48, 20); wait(3000)
    elif step == "orbit":
        # Far more than the width of the screen, in one direction.
        button(MIDDLE, True); move(15, 0, 160); button(MIDDLE, False); wait(settle)
    elif step == "late":
        # Like "orbit", with a pause after the press.
        button(MIDDLE, True); wait(1500); move(15, 0, 160); button(MIDDLE, False); wait(settle)
    elif step == "toolbar":
        # Drag a box with the left button.
        button(LEFT, True); wait(500); move(15, 0, 160); button(LEFT, False); wait(settle)
    elif step == "pan":
        # From the edge of the screen, where the pointer is captured at once.
        move(20, 0, 60, 10); wait(1000); button(MIDDLE, True); move(15, 0, 120); button(MIDDLE, False); wait(settle)
    elif step == "grab":
        key("g"); move(15, 0, 160); button(LEFT, True); button(LEFT, False); wait(settle)
    elif step == "sidebar":
        key("n"); wait(settle)
    elif step == "wheel":
        for _ in range(5):
            wheel(1)
        wait(settle)
    elif step == "menu":
        button(RIGHT, True); button(RIGHT, False); wait(settle)
    elif step == "rename":
        key("f2"); wait(3000)
        for letter in "qwe":
            key(letter)
        key("enter"); wait(settle)
    elif step == "side":
        button(SIDE, True); button(SIDE, False); button(EXTRA, True); button(EXTRA, False); wait(3000)
    elif step == "escape":
        key("esc"); wait(settle)
print("\n".join(out))
