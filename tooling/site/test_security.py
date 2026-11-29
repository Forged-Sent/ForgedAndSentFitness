import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from security import ProposalHTML, check_canaries, check_output


class SecurityTests(unittest.TestCase):
    def test_emitted_article_rejects_executable_nodes_and_attributes(self):
        for html in ('<script>x</script>', '<img onerror="x">', '<a href="javascript:x">x</a>'):
            parser = ProposalHTML()
            parser.feed('<script src="postscript.js"></script><article>' + html + '</article>')
            self.assertTrue(parser.errors, html)
        parser = ProposalHTML()
        parser.feed('<script src="postscript.js"></script><article><pre>&lt;script&gt;</pre></article>')
        self.assertEqual(parser.errors, [])

    def test_search_index_rejects_raw_title_markup(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            (output / "static").mkdir()
            index = output / "static/contentIndex.json"
            index.write_text(json.dumps({"proposed/pr-1/new": {"title": '<img src=x onerror="x">'}}), encoding="utf-8")
            self.assertIn("search title", check_output(output)[0]["reason"])
            index.write_text(json.dumps({"proposed/pr-1/new": {"title": "Proposed PR #1: Safe title", "content": "&lt;tag&gt;"}}), encoding="utf-8")
            self.assertEqual(check_output(output), [])
            for invalid in ({"title": "Unmarked proposal"}, {"title": "Proposed PR #1: Safe", "tags": ["leaked"]}):
                index.write_text(json.dumps({"proposed/pr-1/new": invalid}), encoding="utf-8")
                self.assertIn("label proposals", check_output(output)[0]["reason"])

    def test_sanitizer_is_last_transformer(self):
        config = Path(__file__).with_name("quartz.config.ts").read_text(encoding="utf-8")
        transformers = config.split("transformers: [", 1)[1].split("filters:", 1)[0]
        self.assertRegex(transformers, r"SanitizeProposed\(\),\s*\],\s*$")

    def test_security_canary_failures_are_fatal(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            (output / "proposed/pr-1").mkdir(parents=True)
            (output / "proposed/pr-1/new.html").write_text('<article><span action="javascript:x">x</span></article>', encoding="utf-8")
            (output / "static").mkdir()
            (output / "static/contentIndex.json").write_text("{}", encoding="utf-8")
            errors = check_output(output)
            self.assertEqual(errors[0]["page"], "proposed/pr-1/new.html")
            with self.assertRaisesRegex(ValueError, "Quartz security canary failed"):
                check_canaries(output)


if __name__ == "__main__":
    unittest.main()
