"""Offline behavior of the headless CLI. Run after building the command target."""
import json
from pathlib import Path
import subprocess
import unittest


CLI = Path(__file__).resolve().parents[1] / ".build/quotes/jdgold"


class Quotes(unittest.TestCase):
    def test_no_implicit_network_or_ui(self):
        for args in ([], ["--source", "other"], ["--json", "extra"]):
            with self.subTest(args=args):
                p = subprocess.run([CLI, *args], text=True, capture_output=True, timeout=5)
                self.assertEqual(p.returncode, 2)
                self.assertEqual(json.loads(p.stdout)["status"], "error")

    def test_metadata(self):
        result = json.loads(subprocess.check_output([CLI, "--describe"], timeout=5))
        self.assertEqual(result["name"], "jdgold")
        self.assertEqual(len(result["markets"]), 5)
        self.assertTrue(all(m["unit"] in ("CNY/g", "USD/troy oz") for m in result["markets"]))


if __name__ == "__main__":
    unittest.main()
