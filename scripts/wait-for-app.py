#!/usr/bin/env python3
"""Wait for a unique enabled control via Peekaboo. Never click or print UI contents."""
import argparse
import os
from pathlib import Path
import json
import subprocess
import sys
import time


def observe(cli, deadline, *args):
    result = subprocess.run(
        [cli, *args, "--json"], capture_output=True, timeout=max(0.01, deadline - time.monotonic())
    )
    reply = json.loads(result.stdout)
    if result.returncode or not reply.get("success"):
        code = (reply.get("error") or {}).get("code")
        if code in ("APP_NOT_FOUND", "WINDOW_NOT_FOUND"):
            return None
        raise RuntimeError("Observation failed. Check the bridge, permissions and target.")
    return reply["data"]


def probe(args, deadline):
    target = ["--app", args.bundle]
    info = observe(args.cli, deadline, "window", "list", *target)
    if not info:
        return None
    if info["target_application_info"]["bundle_id"] != args.bundle:
        raise RuntimeError("Bundle mismatch.")
    windows = [w for w in info["windows"] if w["layer"] == 0]
    if not windows:
        return None
    if len(windows) != 1:
        raise RuntimeError("Multiple windows. Inspect manually.")
    window = windows[0]
    if window["observation_capability"] != "combined_eligible":
        return None
    wid = str(window["window_id"])
    tree = observe(args.cli, deadline, "see", *target, "--window-id", wid,
                   "--tree", "--no-screenshot", "--fresh")
    if not tree:
        return None
    if tree.get("is_dialog") is not False or tree.get("used_cache") is not False:
        raise RuntimeError("Dialog or stale observation. Inspect manually.")
    matches = [e for e in tree["ui_elements"]
               if e.get("role") == args.role and e.get("label") == args.label]
    if len(matches) > 1:
        raise RuntimeError("Ambiguous control. Inspect manually.")
    if matches and matches[0].get("is_enabled") and matches[0].get("is_actionable"):
        return wid
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle")
    parser.add_argument("role")
    parser.add_argument("label")
    parser.add_argument("--cli", help="Override the local Peekaboo executable")
    parser.add_argument("--timeout", type=int, default=20, metavar="SECONDS")
    args = parser.parse_args()
    if not args.cli:
        if os.getuid() == 0 or os.stat("/dev/console").st_uid != os.getuid():
            parser.error("Run as the signed-in desktop user.")
        args.cli = str(Path.home() / ".local/bin/peekaboo")
        os.environ["PEEKABOO_BRIDGE_SOCKET"] = str(Path.home() / "Library/Application Support/Peekaboo/bridge.sock")
    deadline = time.monotonic() + args.timeout
    try:
        while time.monotonic() < deadline:
            wid = probe(args, deadline)
            if wid:
                print(f"Ready: {args.bundle} window {wid}")
                return 0
            time.sleep(max(0, min(1, deadline - time.monotonic())))
    except subprocess.TimeoutExpired:
        pass
    except RuntimeError as error:
        print(error, file=sys.stderr)
        return 2
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        print("Check the CLI, SSH connection and Peekaboo JSON format.", file=sys.stderr)
        return 2
    print("Timed out. Inspect the window before continuing.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
