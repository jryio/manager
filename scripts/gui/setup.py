#!/usr/bin/env python3
"""Per-console Peekaboo onboarding. No saved screenshots, UI text or credentials."""

import argparse
import json
import os
import plistlib
import re
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
BRIDGE = HOME / "Library/Application Support/Peekaboo/bridge.sock"
CLI = HOME / ".local/bin/peekaboo"
CATALOG = json.loads(Path(__file__).with_name("apps.json").read_text())

# Only static messages go to stdout. Matching text never leaves the target.
GATES = {
    "choosy": [
        ("your trial period", "trial active, registration pending"),
        ("choosy is the macos default browser", "app claims default, verify with macOS"),
    ],
    "copilot-money": [("already have an account", "account onboarding")],
    "linear": [("continue with saml", "workspace login")],
    "mullvad-vpn": [("enter your account number", "account login")],
    "pdf-expert": [("start 7-day free trial", "trial offered, check entitlement")],
    "orbstack": [("welcome to orbstack", "setup and terms review"), ("pro trial", "Pro trial active")],
    "lm-studio": [("by continuing you agree", "terms review")],
    "obsidian": [("create new vault", "vault selection")],
    "little-snitch": [("network extension", "extension review")],
    "hex": [("setting up hex", "onboarding visible"), ("microphone", "check microphone access")],
    "ollama-app": [
        ("welcome to ollama!", "welcome"),
        ("install the cli", "CLI installation"),
        ("run this command in your terminal", "CLI instructions visible"),
    ],
    "openin": [
        ("open settings on continue", "setup finish"),
        ("enable notifications", "startup choices"),
        ("build [trial]", "trial, license activation available"),
        ("make openin as a default browser", "browser choice"),
    ],
}
COMMON = [
    ("sign in", "sign-in offered"),
    ("log in", "login offered"),
    ("enter license", "license entry"),
    ("activate license", "activation offered"),
    ("free trial", "trial offered"),
    ("grant access", "permission review"),
    ("license agreement", "terms review"),
]


class Hold(Exception):
    """Safe-to-print reason for pausing this app."""


def peek(*args, action=False):
    try:
        p = subprocess.run(
            [str(CLI), *args, "--json"],
            check=False,
            capture_output=True,
            timeout=20,
            env=dict(os.environ, PEEKABOO_BRIDGE_SOCKET=str(BRIDGE)),
        )
    except subprocess.TimeoutExpired:
        if action:
            return  # Dispatch uncertain. Observe, never repeat.
        raise Hold("bridge timeout") from None
    if action:
        return
    try:
        result = json.loads(p.stdout)
    except ValueError:
        raise Hold("invalid bridge response") from None
    if p.returncode or not result.get("success"):
        raise Hold("UI unavailable")
    return result["data"]


def elements(data):
    return [
        e
        for e in data["ui_elements"]
        if e["id"].startswith("elem")
        and e.get("role") not in ("textField", "textArea", "secureTextField")
    ]


def evidence(key, tree):
    text = "\n".join((e.get("label") or "").lower() for e in elements(tree))
    return [msg for tag, msg in GATES.get(key, []) + COMMON if tag in text]


def recipe(key, version, tree):
    """Only audited English builds. Never infer consent from a generic Next button."""
    if (
        tree.get("is_dialog") is not False
        or tree.get("used_cache") is not False
        or not tree.get("mutation_targeting_available")
        or not tree.get("snapshot_id")
    ):
        return None
    ui = elements(tree)
    labels = {e.get("label") or "" for e in ui}
    if any(
        re.search(
            r"terms|privacy|agree|trial|subscribe|purchase|activate|license|sign in|allow access",
            label,
            re.IGNORECASE,
        )
        for label in labels
    ):
        return None
    buttons = [
        e
        for e in ui
        if e["role"] == "button"
        and e.get("is_enabled")
        and e.get("is_actionable")
        and e.get("label")
        not in ("close button", "minimize button", "zoom button", "full screen button")
    ]
    if (
        key == "openin"
        and version == "4.5.3"
        and tree["window_title"] == "OpenIn Setup"
        and len(buttons) == 2
        and {b["label"] for b in buttons} == {"Continue", "Make OpenIn as a default browser…"}
    ):
        return next(b["id"] for b in buttons if b["label"] == "Continue")
    if len(buttons) != 1 or buttons[0]["label"] != "Continue":
        return None
    if (
        key == "ollama-app"
        and version == "0.40.26"
        and tree["window_title"] == "Ollama"
        and {
            "Welcome to Ollama!",
            "Connect your apps",
            "Easily switch models",
            "Your data stays yours",
        }
        <= labels
    ):
        return buttons[0]["id"]
    if key == "openin" and version == "4.5.3" and tree["window_title"] == "OpenIn Setup":
        # Login items are already managed separately. Preserve both existing choices.
        if {"OpenIn Setup", "Start at login", "Enable notifications"} <= labels and sum(
            e["role"] == "checkbox" for e in ui
        ) == 2:
            return buttons[0]["id"]
        if {"Open Settings on Continue", "OpenIn Setup"} <= labels and any(
            label.startswith("Congratulations! We just configured OpenIn") for label in labels
        ):
            return buttons[0]["id"]
    return None


def process_id(bundle, executable):
    for app in peek("app", "list", "--include-hidden", "--include-background")["apps"]:
        if app.get("bundle_id") == bundle:
            pid = str(int(app["pid"]))
            path = subprocess.run(
                ["/bin/ps", "-p", pid, "-o", "comm="], text=True, check=False, capture_output=True
            ).stdout.strip()
            if path == str(executable):
                return pid
    return None


def windows(pid, bundle):
    data = peek("window", "list", "--pid", pid)
    app = data["target_application_info"]
    if app["bundle_id"] != bundle or str(app["pid"]) != pid:
        raise Hold("target changed")
    return [
        w
        for w in data["windows"]
        if w["layer"] == 0 and w["observation_capability"] == "combined_eligible"
    ]


def observe(pid, wid):
    return peek("see", "--pid", pid, "--window-id", str(wid), "--fresh", "--tree", "--no-screenshot")


# Preferences with a visible, independently checkable postcondition. Never
# include credentials, consent, purchases, network exposure or URL ownership.
PREFERENCES = {
    "openin": ("4.5.3", "General", ["Show menu bar icon", "Disable tips", "Reduce animation"]),
    "orbstack": (
        "2.3.2",
        "General",
        ["Show in menu bar", "Hold ⌘Q to quit", "Automatically download updates"],
    ),
    "ollama-app": ("0.40.26", "Ollama", ["Auto-download updates"]),
}


# Image-independent alignment for SwiftUI switches with AX labels "0"/"1".
def checkbox(tree, label):
    ui = elements(tree)
    direct = [e for e in ui if e["role"] == "checkbox" and e.get("label") == label]
    if direct:
        return direct[0] if len(direct) == 1 else None
    rows = [
        e["bounds"] for e in ui if e["role"] == "other" and e.get("label") == label and e.get("bounds")
    ]
    if len(rows) != 1:
        return None

    def center(b):
        return b["y"] + b["height"] / 2

    matches = [
        e
        for e in ui
        if e["role"] == "checkbox"
        and e.get("bounds")
        and e.get("label") in ("0", "1")
        and abs(center(e["bounds"]) - center(rows[0])) < 3
        and e["bounds"]["x"] > rows[0]["x"]
    ]
    return matches[0] if len(matches) == 1 else None


def preference_values(key, version, tree):
    if key not in PREFERENCES:
        return {}
    pin, title, labels = PREFERENCES[key]
    if (
        version != pin
        or tree.get("window_title") != title
        or tree.get("is_dialog")
        or tree.get("used_cache")
        or not tree.get("mutation_targeting_available")
    ):
        return {}
    found = {}
    for label in labels:
        control = checkbox(tree, label)
        if control and control.get("value") in ("0", "1"):
            found[label] = control
    return found


def configure(key, version, tree, pid, wid, policy):
    observed = preference_values(key, version, tree)
    for label, desired in policy.get(key, {}).items():
        if label not in observed:
            raise Hold("setting missing or ambiguous: " + label)
        control = observed[label]
        if control["value"] == str(int(desired)):
            continue
        if not control.get("is_enabled") or not control.get("is_actionable"):
            raise Hold("setting unavailable: " + label)
        peek("click", "--snapshot", tree["snapshot_id"], "--on", control["id"], action=True)
        for _ in range(6):
            time.sleep(0.4)
            tree = observe(pid, wid)
            observed = preference_values(key, version, tree)
            if observed.get(label, {}).get("value") == str(int(desired)):
                break
        else:
            raise Hold("change unverified, inspect before retry: " + label)
    return [name + (" on" if box["value"] == "1" else " off") for name, box in observed.items()]


def settings(pid, name):
    menu = peek("menu", "list", "--pid", pid)
    items = [
        item["title"]
        for group in menu["menu_structure"]
        if group["title"] == name
        for item in group.get("items", [])
        if item.get("enabled")
        and item["title"] in ("Settings…", "Settings...", "Preferences…", "Preferences...")
    ]
    if len(items) != 1:
        raise Hold("no unique Settings menu")
    peek("menu", "click", "--pid", pid, "--path", name + " > " + items[0], action=True)


def load_policy(path):
    data = json.loads(path.read_text())
    if not isinstance(data, dict):
        raise Hold("Expected preferences object")
    for key, prefs in data.items():
        if (
            key not in PREFERENCES
            or not isinstance(prefs, dict)
            or any(
                name not in PREFERENCES[key][2] or type(value) is not bool
                for name, value in prefs.items()
            )
        ):
            raise Hold("Only documented boolean preferences are supported")
    return data


def review(key, launch=False, apply=False, show_settings=False, policy=None):
    policy = policy or {}
    name = CATALOG[key][0]
    candidates = [root / (name + ".app") for root in (HOME / "Applications", Path("/Applications"))]
    installed = [app for app in candidates if app.is_dir()]
    if len(installed) > 1:
        raise Hold("multiple installed copies, select one manually")
    if not installed:
        raise Hold("bundle absent at expected paths")
    app = installed[0]
    with (app / "Contents/Info.plist").open("rb") as stream:
        info = plistlib.load(stream)
    version = info.get("CFBundleShortVersionString", "?")
    bundle = info["CFBundleIdentifier"]
    exe = app / "Contents/MacOS" / info["CFBundleExecutable"]
    if (
        key in ("openin", "ollama-app", "orbstack")
        and bundle
        != {
            "orbstack": "dev.kdrag0n.MacVirt",
            "openin": "app.loshadki.OpenIn",
            "ollama-app": "com.electron.ollama",
        }[key]
    ):
        raise Hold("unexpected bundle identity")
    pid = process_id(bundle, exe)
    if launch:
        peek("app", "launch", str(app), "--foreground", "--wait-ready", action=True)
    end = time.monotonic() + (12 if launch else 0)
    while True:
        pid = pid or process_id(bundle, exe)
        visible = windows(pid, bundle) if pid else []
        if visible or time.monotonic() >= end:
            break
        time.sleep(0.5)
    if not pid:
        raise Hold("installed, process not verified")
    if not visible and not (show_settings or key in policy):
        return "no accessible window, check menu bar or system dialog"
    if show_settings or key in policy:
        already = False
        if key in PREFERENCES:
            for w in visible:
                if w["window_title"] == PREFERENCES[key][1] and preference_values(
                    key, version, observe(pid, w["window_id"])
                ):
                    already = True
                    break
        if not already:
            settings(pid, name)
        for _ in range(12):
            time.sleep(0.5)
            visible = windows(pid, bundle)
            title = PREFERENCES[key][1] if key in PREFERENCES else "Settings"
            matches = [w for w in visible if w["window_title"] == title]
            if len(matches) == 1 and (
                key not in PREFERENCES
                or preference_values(key, version, observe(pid, matches[0]["window_id"]))
            ):
                visible = matches
                break
        else:
            raise Hold("Settings window not verified")
    states = []
    for win in visible[:3]:
        tree = observe(pid, win["window_id"])
        states.extend(evidence(key, tree))
        states.extend(configure(key, version, tree, pid, win["window_id"], policy if apply else {}))
        if key == "ollama-app":
            exposed = checkbox(tree, "Expose Ollama to the network")
            if exposed and exposed.get("value") == "0":
                states.append("network exposure off")
        if key == "hex":
            for item in elements(tree):
                if item.get("identifier") == "launch-at-login" and str(item.get("value")).lower() in (
                    "1",
                    "true",
                ):
                    states.append("launch at login enabled")
        target = recipe(key, version, tree)
        if target and len(visible) == 1 and not policy and not show_settings:
            if not apply:
                states.append("reviewed Continue available")
                continue
            if process_id(bundle, exe) != pid or windows(pid, bundle) != visible:
                raise Hold("target changed before click")
            peek("click", "--snapshot", tree["snapshot_id"], "--on", target, action=True)
            for _ in range(8):
                time.sleep(0.5)
                current = windows(pid, bundle)
                if len(current) != 1:
                    continue
                after = observe(pid, current[0]["window_id"])
                found = evidence(key, after)
                if found and not set(evidence(key, tree)).intersection(found) and elements(after):
                    return "screen changed, review next step: " + (", ".join(found) or "inspect locally")
            return "dispatch unverified, inspect before retry"
    return ", ".join(dict.fromkeys(states)) or "window observed, setup unverified"


# Matching is a hint only. Never request field values or log titles, item IDs or URLs.
def credential_counts(items, key):
    name = CATALOG[key][0]
    aliases = {
        "bartender": ["Bartender"],
        "cleanshot": ["CleanShot", "CleanShot X"],
        "zoom": ["Zoom"],
        "openin": ["OpenIn", "Open In"],
        "logi-options-plus": ["Logitech", "Logi Options"],
        "mullvad-vpn": ["Mullvad"],
        "google-chrome": ["Google Chrome"],
        "copilot-money": ["Copilot Money", "Copilot"],
    }
    patterns = ["[ ._-]*".join(map(re.escape, alias.split())) for alias in aliases.get(key, [name])]
    pattern = re.compile(r"(?<![a-z0-9])(?:" + "|".join(patterns) + r")(?![a-z])", re.IGNORECASE)
    categories = {"SOFTWARE_LICENSE": "license", "SECURE_NOTE": "note", "LOGIN": "login"}
    counts = {}
    for item in items:
        category = categories.get(item.get("category"))
        if category and pattern.search(item.get("title", "")):
            counts[category] = counts.get(category, 0) + 1
    return ", ".join(f"{k}={v}" for k, v in sorted(counts.items())) or "no title match"


def lookup(account, keys):
    try:
        result = subprocess.run(
            [
                "op",
                "item",
                "list",
                "--account",
                account,
                "--format=json",
                "--categories",
                "Software License,Login,Secure Note",
            ],
            check=False,
            capture_output=True,
            timeout=90,
        )
        if result.returncode:
            raise Hold("Unlock 1Password locally and verify CLI integration and account.")
        items = json.loads(result.stdout)
        return {key: credential_counts(items, key) for key in keys}
    except (OSError, ValueError, subprocess.TimeoutExpired, TypeError, AttributeError):
        raise Hold("1Password lookup unavailable. No credential fields requested.") from None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apps", nargs="*", help="Cask names, defaults to all for inventory")
    parser.add_argument("--launch", action="store_true", help="Open selected apps in the foreground")
    parser.add_argument("--apply", action="store_true", help="Advance reviewed welcome pages only")
    parser.add_argument("--guide", action="store_true", help="Open apps individually for local review")
    parser.add_argument("--settings", action="store_true", help="Open selected apps’ Settings")
    parser.add_argument("--policy", type=Path, help="Approved boolean preferences JSON")
    parser.add_argument("--onepassword", metavar="ACCOUNT", help="Match item titles in one account")
    parser.add_argument(
        "--licenses-only", action="store_true", help="Print match counts without GUI access"
    )
    parser.add_argument("--example", action="store_true", help="Use the bundled example policy")
    args = parser.parse_args()
    if args.example:
        if args.policy:
            parser.error("Choose either --example or --policy")
        args.policy = Path(__file__).with_name("example.json")
    policy = load_policy(args.policy) if args.policy else {}
    if set(policy) - set(args.apps):
        parser.error("Select each app named in the policy.")
    if set(args.apps) - CATALOG.keys():
        parser.error("Unknown app. See apps.json.")
    if (args.launch or args.apply or args.settings) and not args.apps:
        parser.error("Specify explicit app names for launch or apply.")
    if args.guide and not sys.stdin.isatty():
        parser.error("Guide requires a terminal.")
    keys = list(dict.fromkeys(args.apps or CATALOG))
    if args.licenses_only and not args.onepassword:
        parser.error("--licenses-only requires --onepassword ACCOUNT")
    matches = lookup(args.onepassword, keys) if args.onepassword else {}
    if args.licenses_only:
        for key in keys:
            print(key, matches[key])
        return
    if os.getuid() == 0 or Path("/dev/console").stat().st_uid != os.getuid():
        parser.error("Run as the active desktop user.")
    grants = peek("permissions", "status")
    ok = {p["name"] for p in grants["permissions"] if p["isGranted"]}
    if grants["source"] != "bridge" or not {"Screen Recording", "Accessibility"} <= ok:
        raise Hold("Grant Screen Recording and Accessibility to Peekaboo.app.")
    if (HOME / ".local/state/manager/brew-bundle.failed").exists():
        print("Homebrew reported a failure. Check scripts/audit.sh.")
    incomplete = False
    for key in keys:
        if matches:
            print(key, "1Password candidates:", matches[key])
        try:
            if args.guide:
                print(key, CATALOG[key][1])
                choice = input("Enter opens, s skips, q quits: ").strip()
                if choice == "q":
                    break
                if choice:
                    continue
            result = review(key, args.launch or args.guide, args.apply, args.settings, policy)
            print(key, result, flush=True)
            if args.apply and key == "openin":
                for next_step in ("browser choice", "setup finish"):
                    if not result.startswith("screen changed") or next_step not in result:
                        break
                    result = review(key, apply=True)
                    print(key, result, flush=True)
            if args.guide:
                if (
                    "reviewed Continue available" in result
                    and input("a advances this welcome screen, Enter skips: ").strip() == "a"
                ):
                    print(key, review(key, apply=True))
                if input("s opens Settings, Enter keeps this screen: ").strip() == "s":
                    print(key, review(key, show_settings=True))
                input("Handle settings and activation in the app. Enter to recheck: ")
                print(key, review(key))
        except Hold as exc:
            incomplete = True
            print(key, exc)
        except (OSError, ValueError, KeyError, TypeError, AttributeError, plistlib.InvalidFileException):
            incomplete = True
            print(key, "unexpected app or bridge response, inspect manually")
    if incomplete and policy and args.apply:
        sys.exit(2)


if __name__ == "__main__":
    try:
        main()
    except Hold as exc:
        sys.exit(str(exc))
    except (OSError, ValueError, KeyError, TypeError):
        sys.exit("Check the GUI profile, macOS desktop and Peekaboo installation.")
