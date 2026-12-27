import json
import re
import unittest
from pathlib import Path
from unittest.mock import patch

import setup as ui


def tree(*labels, title="OpenIn Setup"):
    return {
        "window_title": title,
        "is_dialog": False,
        "used_cache": False,
        "mutation_targeting_available": True,
        "snapshot_id": "receipt",
        "ui_elements": [
            {
                "id": f"elem_{i}",
                "label": label,
                "role": "button"
                if label in ("Continue", "Make OpenIn as a default browser…")
                else "other",
                "is_enabled": True,
                "is_actionable": True,
            }
            for i, label in enumerate(labels)
        ],
    }


class Setup(unittest.TestCase):
    def test_catalog(self):
        root = Path(__file__).resolve().parents[2]
        nix = (root / "modules/darwin/homebrew.nix").read_text()
        gui = nix.split("++ lib.optionals (host.guiAppCasks or true) [")[1].split("];")[0]
        self.assertEqual(set(re.findall(r'"([^"]+)"', gui)) | {"hex"}, set(ui.CATALOG))
        ui.load_policy(Path(__file__).with_name("example.json"))

    def test_duplicate_user_and_system_bundles_stop(self):
        with patch.object(ui.Path, "is_dir", return_value=True), self.assertRaisesRegex(
            ui.Hold, "multiple installed copies"
        ):
            ui.review("openin", launch=True)

    def test_openin_preserves_handler(self):
        page = tree("Make OpenIn as a default browser…", "Continue")
        self.assertEqual(ui.recipe("openin", "4.5.3", page), "elem_1")
        self.assertIsNone(ui.recipe("openin", "5", page))
        for bad in ("is_dialog", "used_cache"):
            self.assertIsNone(ui.recipe("openin", "4.5.3", {**page, bad: True}))
        for bad in ("Continue", "Terms of service", "Purchase License", "Activate"):
            page = tree("Make OpenIn as a default browser…", "Continue", bad)
            self.assertIsNone(ui.recipe("openin", "4.5.3", page))

    def test_ollama_requires_known_page(self):
        page = tree(
            "Welcome to Ollama!",
            "Connect your apps",
            "Easily switch models",
            "Your data stays yours",
            "Continue",
            title="Ollama",
        )
        self.assertEqual(ui.recipe("ollama-app", "0.40.26", page), "elem_4")
        self.assertIsNone(ui.recipe("ollama-app", "0.40.26", tree("Continue")))

    def test_no_secret_fields_or_titles_in_results(self):
        items = [{"title": "Linear private test", "category": "LOGIN"}] * 2
        self.assertEqual(ui.credential_counts(items, "linear"), "login=2")
        self.assertEqual(ui.credential_counts(items, "hex"), "no title match")

    def test_unique_and_idempotent(self):
        label = "Auto-download updates"
        page = tree(label, title="Ollama")
        page["ui_elements"][0].update(role="checkbox", value="0")
        desired = {"ollama-app": {label: True}}
        after = json.loads(json.dumps(page))
        after["ui_elements"][0]["value"] = "1"
        with (
            patch.object(ui, "peek") as send,
            patch.object(ui, "observe", return_value=after),
            patch.object(ui.time, "sleep"),
        ):
            for state in (page, after):
                ui.configure("ollama-app", "0.40.26", state, "1", 3, desired)
            send.assert_called_once()
            page["ui_elements"] *= 2
            with self.assertRaises(ui.Hold):
                ui.configure("ollama-app", "0.40.26", page, "1", 3, desired)
            send.assert_called_once()

    def test_no_second_click_after_ambiguous_dispatch(self):
        page = tree("Hold ⌘Q to quit", title="General")
        page["ui_elements"][0].update(role="checkbox", value="0")
        with (
            patch.object(ui, "peek") as send,
            patch.object(ui, "observe", return_value=page),
            patch.object(ui.time, "sleep"),
            self.assertRaises(ui.Hold),
        ):
            ui.configure("orbstack", "2.3.2", page, "1", 3, {"orbstack": {"Hold ⌘Q to quit": True}})
        send.assert_called_once()


if __name__ == "__main__":
    unittest.main()
