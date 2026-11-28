import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from security import ProposalHTML, check_output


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
            index.write_text(json.dumps({"proposed/pr-1/new": {"title": '<img src=x onerror="x">'}}))
            with self.assertRaisesRegex(ValueError, "search title"):
                check_output(output)
            index.write_text(json.dumps({"proposed/pr-1/new": {"title": "Proposed PR #1: Safe title", "content": "&lt;tag&gt;"}}))
            check_output(output)
            for invalid in ({"title": "Unmarked proposal"}, {"title": "Proposed PR #1: Safe", "tags": ["leaked"]}):
                index.write_text(json.dumps({"proposed/pr-1/new": invalid}))
                with self.assertRaisesRegex(ValueError, "label proposals"):
                    check_output(output)

    def test_sanitizer_is_last_transformer(self):
        config = Path(__file__).with_name("quartz.config.ts").read_text()
        transformers = config.split("transformers: [", 1)[1].split("filters:", 1)[0]
        self.assertRegex(transformers, r"SanitizeProposed\(\),\s*\],\s*$")


if __name__ == "__main__":
    unittest.main()
