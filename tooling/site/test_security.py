import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from security import ProposalHTML, check_canaries, check_output


class SecurityTests(unittest.TestCase):
    def test_emitted_article_rejects_executable_nodes_and_attributes(self):
        vectors = ('<script>x</script>', '<img onerror="x">', '<a href="javascript:x">x</a>',
                   '<a href="JaVaScRiPt:x">x</a>', '<a href=" java&#x09;script:x">x</a>',
                   '<a href="java&#10;script:x">x</a>', '<a href="&#106;avascript:x">x</a>',
                   '<img src="data:image/svg+xml,x">', '<a href="vbscript:x">x</a>',
                   '<iframe srcdoc="x"></iframe>', '<object data="x"></object>', '<embed src="x">',
                   '<svg></svg>', '<style>x</style>', '<base href="https://example.invalid">',
                   '<meta http-equiv="refresh" content="0;url=x">', '<form></form>',
                   '<span style="x">x</span>', '<input formaction="x">')
        for html in vectors:
            parser = ProposalHTML()
            parser.feed('<script src="postscript.js"></script><article>' + html + '</article>')
            self.assertTrue(parser.errors, html)
        parser = ProposalHTML()
        parser.feed('''<script src="postscript.js"></script><article><pre>&lt;script&gt;</pre>
<h2 id="user-content-heading">Heading</h2><ul><li>Item</li></ul>
<table><tr><td>Cell</td></tr></table><code>Code</code>
<a href="https://example.invalid" title="Safe">Link</a><a href="#user-content-heading">Local</a>
<img src="https://example.invalid/image.png" alt="Safe"></article>''')
        self.assertEqual(parser.errors, [])

    def test_search_index_rejects_raw_markup_in_all_rendered_fields(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            (output / "static").mkdir()
            index = output / "static/contentIndex.json"
            for field in ("title", "content", "tags"):
                value = '<img src=x onerror="x">'
                item = {"title": "Proposed PR #1: Safe", field: [value] if field == "tags" else value}
                index.write_text(json.dumps({"proposed/pr-1/new": item}), encoding="utf-8")
                self.assertIn("search " + field, check_output(output)[0]["reason"])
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

    def test_the_decide_page_is_held_to_the_same_rule_as_a_proposed_page(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            (output / "decide").mkdir()
            (output / "static").mkdir()
            (output / "static/contentIndex.json").write_text("{}", encoding="utf-8")
            page = output / "decide/index.html"
            page.write_text('<article><section id="user-content-q"><p>Safe</p><a href="https://github.com/x/y/issues/1">Chad</a></section></article>', encoding="utf-8")
            self.assertEqual(check_output(output), [])
            for bad in ('<img src="x" onerror="x">', '<script>x</script>', '<a href="javascript:x">x</a>', '<form></form>', '<p style="x">x</p>'):
                page.write_text("<article>" + bad + "</article>", encoding="utf-8")
                self.assertEqual([e["page"] for e in check_output(output)], ["decide/index.html"], bad)

    def test_complete_safe_canary_output_is_accepted(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            pages = {
                "knowledge/LIVE.html": "FIRST LAST Preview unavailable U+007F",
                "proposed/index.html": "FIRST LAST Preview unavailable U+007F",
                "tags/shared-main-tag.html": "Main only",
                "proposed/pr-900001/attack.html": '''<article>
<a href="next#user-content-target">Next</a><a href="next#user-content-target">Reference</a>
<a href="Release%20v1.2%20notes#user-content-Some%20Heading">Wiki</a>
<table><tr><td>Allowed table</td></tr></table><code>Allowed code</code>
<a href="https://example.invalid/allowed" title="Allowed title">Allowed link</a></article>''',
                "proposed/pr-900001/Release v1.2 notes.html": '<h2 id="user-content-Some Heading">Heading</h2>',
                "index.html": '<a href="https://github.com/Forged-Sent/ForgedAndSentFitness/blob/main/README.md">Root</a>' * 3,
                "decide/index.html": '<article><section id="user-content-canary-card"><p>DECIDE CANARY TEXT</p>'
                                     '<details id="user-content-canary-changes"><summary>Kept</summary></details></section></article>',
                "static/contentIndex.json": json.dumps({"proposed/pr-900001/attack": {
                    "title": "Proposed PR #900001: Canary", "content": "Safe", "tags": []}}),
            }
            for name, text in pages.items():
                file = output / name
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_text(text, encoding="utf-8")
            check_canaries(output)
            attack = output / "proposed/pr-900001/attack.html"
            attack.write_text(attack.read_text(encoding="utf-8").replace("<article>", '<article><span action="javascript:x">x</span>'), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Quartz security canary failed.*unexpected action"):
                check_canaries(output)


if __name__ == "__main__":
    unittest.main()
