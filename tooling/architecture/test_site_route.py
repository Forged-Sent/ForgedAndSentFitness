"""Which view and screen an Atlas address opens (docs/architecture/explorer/site.js, atlasRoute).

The same rule serves the first load and every later change of address, Back included, so
Back to the page flow's own address, #flow, shows its first screen again and not the last one.
Run under Node; skipped where Node is not installed.
"""
import json
import shutil
import subprocess
import unittest
from pathlib import Path

SITE = Path(__file__).resolve().parents[2] / "docs/architecture/explorer/site.js"
CASES = [
    # (address, page flow shown, first screen) -> what opens
    ("#flow", True, "launch", {"view": "flow", "screen": "launch"}),
    ("#flow/", True, "launch", {"view": "flow", "screen": "launch"}),
    ("#flow/today", True, "launch", {"view": "flow", "screen": "today"}),
    ("#map", True, "launch", {"view": "map", "screen": ""}),
    ("#docs/whatever", True, "launch", {"view": "docs", "screen": ""}),
    ("#flow", False, "launch", None),          # no page flow in this copy: the address is left alone
    ("#nowhere", True, "launch", None),
    ("", True, "launch", None),
]


@unittest.skipUnless(shutil.which("node"), "NOT VERIFIED here: Node is not installed")
class RouteTest(unittest.TestCase):
    def test_an_address_opens_its_view_and_a_bare_flow_opens_the_first_screen(self):
        source = SITE.read_text(encoding="utf-8")
        start, end = source.index("// atlasRoute:start"), source.index("// atlasRoute:end")
        script = (source[start:end] + "\nconsole.log(JSON.stringify(" + json.dumps(CASES) + ".map(function (c) "
                  "{ return atlasRoute(c[0], c[1], c[2]); })));")
        done = subprocess.run(["node", "-e", script], capture_output=True, text=True, check=True)
        self.assertEqual(json.loads(done.stdout), [case[3] for case in CASES])

    def test_the_address_change_uses_the_same_rule(self):
        source = SITE.read_text(encoding="utf-8")
        handler = source[source.index("window.addEventListener('hashchange'"):]
        self.assertIn("atlasRoute(location.hash", handler[:400])


if __name__ == "__main__":
    unittest.main()
