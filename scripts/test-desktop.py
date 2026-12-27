"""Offline tests of desktop routing, including a destination without a checkout."""

import json
import os
import runpy
import shlex
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

driver = runpy.run_path(str(Path(__file__).with_name("desktop")))


class DesktopTests(unittest.TestCase):
    def test_alias_and_separate_config(self):
        args = driver["ssh_command"]("operator@studio.local", "profile with spaces")
        self.assertEqual(
            args[:-1], ["ssh", "-T", "-F", "profile with spaces", "--", "operator@studio.local"]
        )
        for value in ("", "-oProxyCommand=anything", "two hosts"):
            with self.assertRaises(ValueError):
                driver["ssh_command"](value, None)

    def test_noninteractive_remote_helpers(self):
        command = shlex.split(driver["ssh_command"]("studio", None)[-1])
        for tool in ("textedit", "setup", "wait"):
            with self.subTest(tool=tool), tempfile.TemporaryDirectory() as tmp:
                result = subprocess.run(
                    [sys.executable, *command[1:]],
                    input=driver["payload"](tool, ["--help"]),
                    cwd=tmp,
                    env={**os.environ, "TMPDIR": tmp},
                    capture_output=True,
                    text=True,
                    check=True,
                )
                self.assertIn("usage:", result.stdout)
                self.assertEqual(list(Path(tmp).iterdir()), [])

    @unittest.skipIf(os.getuid() == 0, "Desktop automation refuses root")
    def test_target_home_and_argument_boundaries(self):
        if os.stat("/dev/console").st_uid != os.getuid():
            self.skipTest("requires the signed-in Mac user")
        with tempfile.TemporaryDirectory(prefix="Desktop user ") as tmp:
            cli = Path(tmp) / ".local/bin/peekaboo"
            cli.parent.mkdir(parents=True)
            cli.write_text('#!/bin/sh\nprintf "%s\\n" "$PEEKABOO_BRIDGE_SOCKET" "$@"\n')
            cli.chmod(0o700)
            args = ["menu", "click", "--item", "Name with 'quotes' & $HOME"]
            request = driver["payload"]("peek", args)
            self.assertEqual(json.loads(request)["args"][1:], args)
            result = subprocess.run(
                [sys.executable, "-c", driver["REMOTE"]],
                input=request,
                text=True,
                env={**os.environ, "HOME": tmp},
                capture_output=True,
                check=True,
            )
            self.assertEqual(
                result.stdout.splitlines(),
                [tmp + "/Library/Application Support/Peekaboo/bridge.sock", *args],
            )


if __name__ == "__main__":
    unittest.main()
