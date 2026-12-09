#!/usr/bin/env python3
"""Screenshot with an afterlife (Windows Snipping Tool style). Bound to Print (region) and Super+Print (screen).

Captures with grim (+ slurp for a region), saves to ~/Pictures/Screenshots, copies the image, then shows a Caelestia
notification with the thumbnail and three actions: Copy image (again, if the clipboard moved on), Copy text (OCR of
this same capture via ocr.sh --file, no second selection) and Annotate (swappy). Region captures freeze the
screen first (hyprpicker -r -z), like Snipping Tool. Waits for a click for up to 10 min.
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


def wait_for_layer(namespace: str, timeout: float = 1.0) -> None:
    """Wait until a layer surface with this namespace is mapped (hyprctl layers), at most `timeout` seconds."""
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        out = subprocess.run(["hyprctl", "layers", "-j"], capture_output=True, text=True).stdout
        if f'"namespace": "{namespace}"' in out:
            return
        time.sleep(0.03)


def reserve_path() -> str:
    """A unique file per capture: millisecond name, created with O_EXCL so two captures can never share it."""
    stamp = time.strftime("screenshot-%Y%m%d-%H%M%S") + f"-{int(time.time() * 1000) % 1000:03d}"
    for n in range(100):
        path = os.path.join(DIR, stamp + (f"-{n}" if n else "") + ".png")
        try:
            os.close(os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o644))
            return path
        except FileExistsError:
            continue
    raise SystemExit("no free screenshot filename")


def main() -> int:
    full = len(sys.argv) > 1 and sys.argv[1] == "screen"
    os.makedirs(DIR, exist_ok=True)
    cmd = ["grim"]
    if not full:
        # Freeze frame: hyprpicker -r -z shows a still of the screen as an overlay, so tooltips, menus and video
        # frames hold still while the region is dragged; grim then captures that still. Killed right after.
        # -d: no colour-preview circle at the cursor (it would end up in the capture).
        try:
            freeze = subprocess.Popen(["hyprpicker", "-r", "-z", "-d"], stdout=subprocess.DEVNULL,
                                      stderr=subprocess.DEVNULL, start_new_session=True)
            wait_for_layer("hyprpicker")  # slurp must open on top of the still, not under it
        except OSError:  # hyprpicker missing: capture unfrozen rather than not at all
            freeze = None
        try:
            sel = subprocess.run(["slurp"], capture_output=True, text=True)
            if sel.returncode != 0:  # Esc = cancel quietly
                return 0
            cmd += ["-g", sel.stdout.strip()]
            path = reserve_path()  # after the selection, so a cancelled slurp leaves nothing behind
            ok = subprocess.run(cmd + [path]).returncode == 0
        finally:
            if freeze:
                freeze.terminate()
    else:
        path = reserve_path()
        ok = subprocess.run(cmd + [path]).returncode == 0
    if not ok:
        os.unlink(path)
        return 1

    def copy_image() -> bool:
        with open(path, "rb") as f:
            return subprocess.run(["wl-copy", "--type", "image/png"], stdin=f).returncode == 0

    title = "Screenshot copied" if copy_image() else "Screenshot saved, not copied"

    bus = Gio.bus_get_sync(Gio.BusType.SESSION)

    def notify(summary, body, acts=(), hints=None, timeout=8000):
        return bus.call_sync(
            "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications",
            "Notify",
            GLib.Variant("(susssasa{sv}i)", ("Screenshot", 0, "camera-photo", summary, body, list(acts),
                                             hints or {}, timeout)),
            GLib.VariantType("(u)"), Gio.DBusCallFlags.NONE, -1, None,
        ).unpack()[0]

    # Short labels: Caelestia's sidebar puts ✕ + these + its own copy button in one row, and longer ones push
    # the last action off the edge.
    actions = ["copy-image", "Image", "copy-text", "Text", "annotate", "Edit"]
    hints = {"image-path": GLib.Variant("s", "file://" + path)}
    try:
        nid = notify(title, "Saved in Screenshots", actions, hints)   # short: a long file name gets cut off
    except GLib.Error:  # no notification daemon (e.g. Caelestia restarting): the file is saved and copied already
        return 0

    loop = GLib.MainLoop()

    def on_signal(_conn, _sender, _path, _iface, signal, params):
        args = params.unpack()
        if args[0] != nid:
            return
        if signal == "ActionInvoked":
            action = args[1]
            if action == "copy-image" and not copy_image():
                try:
                    notify("Clipboard copy failed", os.path.basename(path), timeout=4000)
                except GLib.Error:
                    pass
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
