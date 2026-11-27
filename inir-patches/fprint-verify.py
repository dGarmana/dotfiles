#!/usr/bin/python3 -I
"""Fingerprint verify helper for the iNiR lock screen.

Talks to fprintd directly instead of going through PAM. Quickshell's PamContext.abort()
kills its PAM child mid-verify, and the Elan MOC driver never finishes the cancel that
fprintd then issues, leaving the sensor "already claimed" until fprintd is restarted.
This helper always ends a scan with VerifyStop + Release, including on SIGTERM/SIGINT.

Keeps scanning after a no-match; exits on the first match.
Exit codes: 0 match, 1 stopped by signal, 2 device/driver error, 3 sensor already claimed
(fprintd wedged), 4 no device or no enrolled prints.
"""
import signal
import sys

from gi.repository import Gio, GLib

try:
    from gi.repository import GLibUnix
    unix_signal_add = GLibUnix.signal_add
except ImportError:
    unix_signal_add = GLib.unix_signal_add

BUS_NAME = "net.reactivated.Fprint"
DEV_IFACE = "net.reactivated.Fprint.Device"

loop = GLib.MainLoop()
bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
state = {"dev": None, "claimed": False, "verifying": False, "code": 2}


def call(path, iface, method, args=None, reply=None, timeout=20000):
    return bus.call_sync(BUS_NAME, path, iface, method, args, reply,
                         Gio.DBusCallFlags.NONE, timeout, None)


def dev_call(method, args=None):
    return call(state["dev"], DEV_IFACE, method, args)


def finish(code):
    state["code"] = code
    if state["verifying"]:
        state["verifying"] = False
        try:
            dev_call("VerifyStop")
        except GLib.Error:
            pass
    if state["claimed"]:
        state["claimed"] = False
        try:
            dev_call("Release")
        except GLib.Error:
            pass
    loop.quit()
    return GLib.SOURCE_REMOVE


def start_verify():
    try:
        dev_call("VerifyStart", GLib.Variant("(s)", ("any",)))
        state["verifying"] = True
    except GLib.Error as e:
        print(f"VerifyStart failed: {e.message}", file=sys.stderr)
        finish(4 if "NoEnrolledPrints" in e.message else 2)
    return GLib.SOURCE_REMOVE


def on_status(_conn, _sender, _path, _iface, _signal, params):
    result, done = params.unpack()
    print(result, flush=True)
    if result == "verify-match":
        finish(0)
    elif result in ("verify-disconnected", "verify-unknown-error"):
        finish(2)
    elif done:
        # no-match (or a terminal retry): stop this attempt and scan again.
        state["verifying"] = False
        try:
            dev_call("VerifyStop")
        except GLib.Error:
            pass
        GLib.timeout_add(300, start_verify)


def main():
    try:
        state["dev"] = call("/net/reactivated/Fprint/Manager", "net.reactivated.Fprint.Manager",
                            "GetDefaultDevice", None, GLib.VariantType("(o)"))[0]
    except GLib.Error as e:
        print(f"no device: {e.message}", file=sys.stderr)
        return 4

    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        unix_signal_add(GLib.PRIORITY_HIGH, sig, finish, 1)

    bus.signal_subscribe(BUS_NAME, DEV_IFACE, "VerifyStatus", state["dev"], None,
                         Gio.DBusSignalFlags.NONE, on_status)
    try:
        # Opening the Elan sensor includes a USB reset and can take ~6 s.
        dev_call("Claim", GLib.Variant("(s)", ("",)))
        state["claimed"] = True
    except GLib.Error as e:
        print(f"Claim failed: {e.message}", file=sys.stderr)
        return 3 if "AlreadyInUse" in e.message else 2

    GLib.idle_add(start_verify)
    loop.run()
    return state["code"]


if __name__ == "__main__":
    sys.exit(main())
