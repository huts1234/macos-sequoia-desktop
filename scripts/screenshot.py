#!/usr/bin/env python3
"""Take a screenshot through xdg-desktop-portal on GNOME Wayland.

Usage:
    screenshot.py OUTPUT.png

The portal saves the screenshot into the user's Pictures directory
(usually ~/图片 or ~/Pictures). This helper copies it to OUTPUT.png and
removes the portal-created temporary file so the Pictures folder stays clean.
"""
from __future__ import annotations

import os
import shutil
import sys
import urllib.parse

import gi

gi.require_version("Gio", "2.0")
gi.require_version("GLib", "2.0")
from gi.repository import Gio, GLib

PORTAL_BUS = "org.freedesktop.portal.Desktop"
PORTAL_PATH = "/org/freedesktop/portal/desktop"
REQUEST_IFACE = "org.freedesktop.portal.Request"


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: screenshot.py OUTPUT.png", file=sys.stderr)
        return 2

    out_path = os.path.abspath(os.path.expanduser(sys.argv[1]))
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    token = f"macos_skill_{os.getpid()}"
    sender = bus.get_unique_name().lstrip(":").replace(".", "_")
    expected_handle = f"/org/freedesktop/portal/desktop/request/{sender}/{token}"

    state = {"done": False, "response": None, "uri": None}
    loop = GLib.MainLoop()
    accepted_paths = {expected_handle}

    def on_response(conn, sender_name, object_path, iface, signal, params):
        if object_path not in accepted_paths or state["done"]:
            return
        response, results = params.unpack()
        state["done"] = True
        state["response"] = response
        if response == 0 and "uri" in results:
            state["uri"] = str(results["uri"])
        if loop.is_running():
            loop.quit()

    bus.signal_subscribe(
        PORTAL_BUS,
        REQUEST_IFACE,
        "Response",
        None,
        None,
        Gio.DBusSignalFlags.NONE,
        on_response,
    )

    options = {
        "handle_token": GLib.Variant("s", token),
        "modal": GLib.Variant("b", True),
        "interactive": GLib.Variant("b", False),
    }
    try:
        reply = bus.call_sync(
            PORTAL_BUS,
            PORTAL_PATH,
            "org.freedesktop.portal.Screenshot",
            "Screenshot",
            GLib.Variant("(sa{sv})", ("", options)),
            GLib.VariantType("(o)"),
            Gio.DBusCallFlags.NONE,
            30000,
            None,
        )
    except GLib.Error as exc:
        print(f"screenshot portal call failed: {exc}", file=sys.stderr)
        return 1

    request_handle = reply.unpack()[0]
    accepted_paths.add(request_handle)
    if not state["done"]:
        loop.run()

    if state["response"] != 0 or not state["uri"]:
        print(
            f"screenshot request was not successful (response={state['response']})",
            file=sys.stderr,
        )
        return 1

    parsed = urllib.parse.urlparse(state["uri"])
    src_path = urllib.parse.unquote(parsed.path)
    if not os.path.isfile(src_path):
        print(f"screenshot file missing: {src_path}", file=sys.stderr)
        return 1

    os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
    if os.path.abspath(src_path) != out_path:
        shutil.copyfile(src_path, out_path)
        # Remove the portal-created copy in Pictures, but never delete anything
        # outside a standard Pictures location.
        pictures = os.path.realpath(os.path.expanduser("~/图片"))
        pictures_en = os.path.realpath(os.path.expanduser("~/Pictures"))
        src_dir = os.path.realpath(os.path.dirname(src_path))
        if (
            src_dir in (pictures, pictures_en)
            and os.path.basename(src_path).startswith("Screenshot")
        ):
            try:
                os.remove(src_path)
            except OSError:
                pass
    print(out_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
