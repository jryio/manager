"""Offline contracts for Settings automation. No desktop access required."""
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch


def script(name):
    spec = importlib.util.spec_from_file_location(name, Path(__file__).with_name(name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


settings = script("textedit-settings")
ready = script("wait-for-app")


class SettingsTests(unittest.TestCase):
    def test_unknown_layout_stops(self):
        for controls in ([], [{"label": "New Document", "role": "checkbox", "value": "0"}]):
            with patch.object(settings, "snapshot", return_value=("s", controls)), \
                    patch.object(settings, "act") as act:
                with self.assertRaises(RuntimeError):
                    settings.write_and_check("1", 90, 96)
                act.assert_not_called()

    def test_existing_or_changed_value_is_preserved(self):
        with patch.object(settings, "width", return_value=(96, "s", {})), \
                patch.object(settings, "act") as act:
            self.assertEqual(settings.write_and_check("1", 96, 96), "1")
            with self.assertRaises(RuntimeError):
                settings.write_and_check("1", 100, 95)
            act.assert_not_called()

    def test_verify_after_reopen_and_never_repeat_dispatch(self):
        for saved in (96, 100):
            reads = [(value, "s", {"id": "field"}) for value in (96, 100, saved)]
            close = {"role": "button", "label": "close button", "id": "close"}
            with patch.object(settings, "width", side_effect=reads), \
                    patch.object(settings, "snapshot", return_value=("s2", [close])), \
                    patch.object(settings, "settings_window", return_value=None), \
                    patch.object(settings, "open_settings", return_value="2"), \
                    patch.object(settings, "invoke") as invoke:
                if saved == 100:
                    self.assertEqual(settings.write_and_check("1", 100, 96), "2")
                else:
                    with self.assertRaises(RuntimeError):
                        settings.write_and_check("1", 100, 96)
                self.assertEqual([call[0][0] for call in invoke.call_args_list], ["set-value", "click"])

    def test_multiple_windows_stop(self):
        info = {"target_application_info": {"bundle_id": "example"},
                "windows": [{"layer": 0}, {"layer": 0}]}
        with patch.object(ready, "observe", return_value=info):
            with self.assertRaisesRegex(RuntimeError, "Multiple windows"):
                ready.probe(unittest.mock.Mock(bundle="example"), 0)


if __name__ == "__main__":
    unittest.main()
