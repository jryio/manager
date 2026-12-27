#!/usr/bin/env python3
"""Exercise TextEdit's New Document width through the visible Settings UI."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time

APP = "com.apple.TextEdit"
TARGET = ["--app", APP]


def invoke(*args, observe=False):
    result = subprocess.run([cli, *args, "--json"], env=env, capture_output=True, timeout=25)
    # Peekaboo can return nonzero after dispatch. Never replay a mutation.
    if not observe:
        return
    reply = json.loads(result.stdout)
    if result.returncode or not reply.get("success"):
        raise RuntimeError("Observation failed. Check the app, permissions and bridge.")
    return reply["data"]


def wait_for(read, description):
    end = time.monotonic() + 15
    while time.monotonic() < end:
        value = read()
        if value:
            return value
        time.sleep(0.5)
    raise RuntimeError("Timed out waiting for " + description)


def settings_window():
    info = invoke("window", "list", *TARGET, observe=True)
    if info["target_application_info"]["bundle_id"] != APP:
        raise RuntimeError("Unexpected application.")
    matches = [w for w in info["windows"] if w["window_title"] == "Settings"]
    if len(matches) > 1:
        raise RuntimeError("Ambiguous Settings windows.")
    if matches:
        return str(matches[0]["window_id"])


def open_settings():
    if not settings_window():
        invoke("menu", "click", *TARGET, "--item", "Settings…")
    return wait_for(settings_window, "English TextEdit Settings")


def snapshot(wid):
    data = invoke("see", *TARGET, "--window-id", wid, "--fresh", "--tree",
                  "--no-screenshot", observe=True)
    if (data["window_title"] != "Settings" or data["is_dialog"] or data["used_cache"]
            or not data["mutation_targeting_available"]):
        raise RuntimeError("Settings changed or is blocked.")
    return data["snapshot_id"], data["ui_elements"]


def one(elements, **attrs):
    found = [e for e in elements if all(e.get(k) == v for k, v in attrs.items())]
    if len(found) != 1:
        raise RuntimeError("Unexpected Settings layout. Inspect manually.")
    return found[0]


def act(snap, element, *action):
    invoke(*action, "--snapshot", snap, "--on", element["id"])


def width(wid):
    snap, elements = snapshot(wid)
    tab = one(elements, label="New Document", role="checkbox")
    if str(tab["value"]) != "1":
        raise RuntimeError("Select New Document first. Other tabs are left untouched.")
    left = one(elements, label="Width:")["bounds"]
    right = one(elements, label="characters")["bounds"]
    field = one(elements, role="textField", identifier="_NS:91", is_value_settable=True,
                is_enabled=True)
    bounds = field["bounds"]
    # Require both semantic and visual anchors. Never guess by tab order.
    if not (left["x"] < bounds["x"] < right["x"] and
            all(bounds["y"] <= a["y"] + a["height"]/2 <= bounds["y"] + bounds["height"]
                for a in (left, right)) and str(field["value"]).isdigit()):
        raise RuntimeError("Unexpected width control.")
    return int(field["value"]), snap, field


def write_and_check(wid, value, expected):
    current, snap, field = width(wid)
    if current == value:
        return wid
    if current != expected:
        raise RuntimeError("Width changed. Inspect before editing.")
    act(snap, field, "set-value", str(value))
    wait_for(lambda: width(wid)[0] == value, "field update")
    snap, elements = snapshot(wid)
    act(snap, one(elements, role="button", label="close button"), "click")
    wait_for(lambda: not settings_window(), "Settings to close")
    wid = open_settings()
    if width(wid)[0] != value:
        raise RuntimeError("Width did not persist after reopening.")
    print(f"Verified after reopening Settings: {value} characters")
    return wid


def run(options):
    permissions = invoke("permissions", "status", observe=True)
    grants = {p["name"] for p in permissions["permissions"] if p["isGranted"]}
    if permissions["source"] != "bridge" or not {"Screen Recording", "Accessibility"} <= grants:
        raise RuntimeError("Grant Peekaboo.app Screen Recording and Accessibility.")
    invoke("app", "launch", "--bundle-id", APP, "--foreground", "--wait-ready")
    wid = open_settings()
    original = width(wid)[0]
    print(f"Current width: {original} characters", flush=True)
    if options.width is not None:
        write_and_check(wid, options.width, original)
    elif options.round_trip:
        trial = 97 if original != 97 else 96
        try:
            write_and_check(wid, trial, original)
        finally:
            wid = open_settings()
            if width(wid)[0] == trial:
                write_and_check(wid, original, trial)
            elif width(wid)[0] != original:
                raise RuntimeError("Unexpected concurrent edit. Check the original width above.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--grot", action="store_true", help="Use AVA's grot-peek wrapper")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--width", type=int, metavar="CHARS")
    mode.add_argument("--round-trip", action="store_true", help="Test then restore the original")
    args = parser.parse_args()
    if args.width is not None and not 20 <= args.width <= 240:
        parser.error("Choose 20–240 characters.")
    env = os.environ.copy()
    cli = "grot-peek" if args.grot else str(Path.home()/".local/bin/peekaboo")
    if not args.grot:
        env["PEEKABOO_BRIDGE_SOCKET"] = str(Path.home()/"Library/Application Support/Peekaboo/bridge.sock")
    try:
        run(args)
    except (RuntimeError, OSError, ValueError, KeyError, subprocess.TimeoutExpired) as exc:
        sys.exit(f"Stopped: {exc}")
