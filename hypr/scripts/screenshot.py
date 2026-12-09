#!/usr/bin/env python3
"""Screenshot with an afterlife (Windows Snipping Tool style). Bound to Print (region) and Super+Print (screen).

Captures with grim (+ slurp for a region), saves to ~/Pictures/Screenshots, copies the image, then shows a Caelestia
notification with the thumbnail and three actions: Copy image (again, if the clipboard moved on), Copy text (OCR of
this same capture via ocr.sh --file, no second selection) and Annotate (swappy). Waits for a click for up to 10 min.
Notifications go over D-Bus directly (notify-send is broken until the next full upgrade).
"""
import os
import subprocess
import sys
import time

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.expanduser("~/Pictures/Screenshots")
WAIT_MS = 10 * 60 * 1000


def main() -> int:
    full = len(sys.argv) > 1 and sys.argv[1] == "screen"
    os.makedirs(DIR, exist_ok=True)
    path = os.path.join(DIR, time.strftime("screenshot-%Y%m%d-%H%M%S.png"))

    cmd = ["grim"]
    if not full:
        sel = subprocess.run(["slurp"], capture_output=True, text=True)
        if sel.returncode != 0:  # Esc = cancel quietly
            return 0
        cmd += ["-g", sel.stdout.strip()]
    if subprocess.run(cmd + [path]).returncode != 0:
        return 1

    def copy_image():
        with open(path, "rb") as f:
            subprocess.run(["wl-copy", "--type", "image/png"], stdin=f)

    copy_image()

    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    actions = ["copy-image", "Copy image", "copy-text", "Copy text", "annotate", "Annotate"]
    hints = {"image-path": GLib.Variant("s", "file://" + path)}
    nid = bus.call_sync(
        "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications",
        "Notify",
        GLib.Variant("(susssasa{sv}i)", ("Screenshot", 0, "camera-photo", "Screenshot copied",
                                         os.path.basename(path), actions, hints, 8000)),
        GLib.VariantType("(u)"), Gio.DBusCallFlags.NONE, -1, None,
    ).unpack()[0]

    loop = GLib.MainLoop()

    def on_signal(_conn, _sender, _path, _iface, signal, params):
        args = params.unpack()
        if args[0] != nid:
            return
        if signal == "ActionInvoked":
            action = args[1]
            if action == "copy-image":
                copy_image()
            elif action == "copy-text":
                subprocess.Popen(["sh", os.path.join(HERE, "ocr.sh"), "--file", path])
            elif action == "annotate":
                subprocess.Popen(["swappy", "-f", path])
        loop.quit()  # one action per notification; closing it ends the wait too

    for sig in ("ActionInvoked", "NotificationClosed"):
        bus.signal_subscribe("org.freedesktop.Notifications", "org.freedesktop.Notifications", sig,
                             "/org/freedesktop/Notifications", None, Gio.DBusSignalFlags.NONE, on_signal)
    GLib.timeout_add(WAIT_MS, loop.quit)
    loop.run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
