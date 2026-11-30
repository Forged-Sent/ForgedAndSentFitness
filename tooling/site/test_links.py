from pathlib import Path
import sys
import re
import subprocess
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from content import links, plugin_views, RESUME_QUERIES
from proposals import proposal_links


class LinkTests(unittest.TestCase):
    def test_main_rewrites_titles_angles_references_and_html(self):
        text = '''[Root](../README.md "Title") [Space](<../a file.md>)
[Root][ref]
[ref]: ../README.md "Reference title"
<a href="../README.md">Root</a>
<https://example.com/path>
'''
        result = links(text, "index.md", {"index.md"})
        base = "https://github.com/Forged-Sent/ForgedAndSentFitness/blob/main/"
        self.assertIn(f']({base}README.md "Title")', result)
        self.assertIn(f'](<{base}a%20file.md>)', result)
        self.assertIn(f'[ref]: {base}README.md "Reference title"', result)
        self.assertIn(f'href="{base}README.md"', result)
        self.assertIn('<https://example.com/path>', result)

    def test_proposed_reference_images_and_html_links_stay_at_the_right_source(self):
        text = '''![Added][img]
[img]: images/new.png "Image title"
[Main][doc]
[doc]: HOME.md
<a href="HOME.md">Main</a><img src="images/new.png">
'''
        result = proposal_links(text, "docs/new.md", 100, set(), {"index.md"}, "a" * 40)
        raw = "https://raw.githubusercontent.com/Forged-Sent/ForgedAndSentFitness/" + "a" * 40 + "/docs/images/new.png"
        self.assertIn(f'[img]: {raw} "Image title"', result)
        self.assertIn('[doc]: ../../index.md', result)
        self.assertIn('href="../../index.md"', result)
        self.assertIn(f'src="{raw}"', result)

    def test_code_examples_and_footnotes_are_not_rewritten(self):
        examples = ["`[Root](../README.md)`", "~~~md\n[x](../README.md)\n~~~\n",
                    "````md\n```\n[x](../README.md)\n```\n````\n", "    [x](../README.md)\n",
                    "```unclosed\n[x](../README.md)\n", "[^note]: Footnote prose\n",
                    '<!-- <a href="../README.md">[x](../README.md)</a> -->',
                    '<!-- `[x](../README.md)` -->',
                    '`\n```md\n[x](../README.md)\n```\n`',
                    '- Example\n\n      [x](../README.md)\n',
                    '- Example\n\n  ```md\n  [x](../README.md)\n  ```\n']
        for example in examples:
            self.assertEqual(links(example, "index.md", {"index.md"}), example)
        result = links("```md\nexample\n```\n[ref]: ../README.md\n", "index.md", {"index.md"})
        self.assertIn('[ref]: https://github.com/', result)

    def test_list_items_and_continuations_are_prose_in_main_and_proposals(self):
        text = '''- Parent
    - [Root](../README.md)
        ![Image](images/new.png)
        [[SYSTEM\\|System]]

      [Continuation](../README.md)

1.  Parent

    [Paragraph](../README.md)

Paragraph
    [Hanging indent](../README.md)
'''
        main = links(text, "index.md", {"index.md", "architecture/SYSTEM.md"})
        self.assertEqual(main.count("/blob/main/README.md"), 4)
        self.assertIn('/main/docs/images/new.png', main)
        self.assertIn('[[architecture/SYSTEM\\|System]]', main)
        proposed = proposal_links(text, "docs/new.md", 100, set(), {"architecture/SYSTEM.md"}, "a" * 40)
        self.assertEqual(proposed.count("/blob/" + "a" * 40 + "/README.md"), 4)
        self.assertIn('![Image](https://raw.githubusercontent.com/', proposed)
        self.assertIn('[System](../../architecture/SYSTEM.md)', proposed)
        tabbed = '- Parent\n\t- [Root](../README.md)\n\t  [[SYSTEM]]\n'
        self.assertIn('/blob/main/README.md', links(tabbed, "index.md", {"architecture/SYSTEM.md"}))
        self.assertIn('[SYSTEM](../../architecture/SYSTEM.md)', proposal_links(
            tabbed, "docs/new.md", 100, set(), {"architecture/SYSTEM.md"}, "a" * 40))

    def test_inline_code_does_not_cross_blank_paragraphs(self):
        text = '`unclosed\n \n[Root](../README.md)\n\nclosing`'
        self.assertIn('/blob/main/README.md', links(text, "index.md", {"index.md"}))
        multiline = '`[Root](../README.md)\ncontinued`'
        self.assertEqual(links(multiline, "index.md", {"index.md"}), multiline)

    def test_backtick_runs_preserve_code_and_rewrite_unmatched_prose(self):
        examples = ["``[Root](../README.md) ` inner``", "`[Root](../README.md)\\`",
                    r"\``[Root](../README.md)`", r"\\`[Root](../README.md)`"]
        for example in examples:
            with self.subTest(example=example):
                self.assertEqual(links(example, "index.md", {"index.md"}), example)
        for text in (r"\`[Root](../README.md)`", "x ``[Root](../README.md)`",
                     "`unclosed\r\n \r\n[Root](../README.md)\r\n\r\nclosing`"):
            with self.subTest(text=text):
                self.assertIn('/blob/main/README.md', links(text, "index.md", {"index.md"}))

    def test_large_unmatched_and_many_matched_spans_finish_within_budget(self):
        # Run the real proposal rewriter in a killable process, so a quadratic
        # regression fails promptly instead of hanging the whole test runner.
        worker = r'''
from proposals import proposal_links
unmatched = 'x ' + ' '.join('`' * i + ' [Root](../README.md)' for i in range(1, 1301))
matched = ('x `[Root](../README.md)` ' * 30000) + '[Root](../README.md)'
for text, expected in ((unmatched, 1300), (matched, 1)):
    assert len(text.encode()) < 1_000_000
    result = proposal_links(text, 'docs/new.md', 1, set(), set(), 'a' * 40)
    assert result.count('/blob/' + 'a' * 40 + '/README.md') == expected
    if text == matched:
        assert result.count('`[Root](../README.md)`') == 30000
'''
        result = subprocess.run([sys.executable, "-c", worker], cwd=Path(__file__).resolve().parent,
                                capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_html_attribute_values_are_not_reinterpreted_as_attributes(self):
        text = '''<a title="href='../example.md' > example" href="../README.md">Root</a>'''
        result = links(text, "index.md", {"index.md"})
        self.assertIn('title="href=\'../example.md\' > example"', result)
        self.assertIn('href="https://github.com/Forged-Sent/ForgedAndSentFitness/blob/main/README.md"', result)

    def test_relative_urls_cannot_escape_repository_or_use_backslashes(self):
        for url in ("../../../../other/repo/main/a.png", "%2e%2e/%2e%2e/a.png", "/outside.png", "..%5c..%5coutside.png"):
            for form in (f'![x]({url})', f'[x]({url})', f'[x]: {url}', f'<img src="{url}">'):
                with self.subTest(form=form), self.assertRaisesRegex(ValueError, "escapes repository"):
                    proposal_links(form, "docs/new.md", 100, set(), set(), "a" * 40)

    def test_wikilinks_keep_dotted_names_and_encode_heading_fragments(self):
        result = proposal_links('[[Release v1.2 notes#Some Heading]] [[next#Some Heading]]',
                                "docs/new.md", 100, {"docs/Release v1.2 notes.md", "docs/next.md"}, set(), "a" * 40)
        self.assertIn('Release%20v1.2%20notes.md#user-content-Some%20Heading', result)
        self.assertIn('next.md#user-content-Some%20Heading', result)
        self.assertNotIn('/blob/', result)

    def test_balanced_parentheses_and_nested_image_labels(self):
        result = proposal_links('[![x](images/a(1).png)](HOME.md "Home")', "docs/new.md", 1,
                                set(), {"index.md"}, "a" * 40)
        self.assertIn('/docs/images/a%281%29.png', result)
        self.assertIn('](../../index.md "Home")', result)

    def test_resume_sorts_equal_dates_by_filename_before_applying_limit(self):
        note = "---\nstatus: active\nupdated: 2026-11-28\n---\n"
        pages = {f"knowledge/handoffs/task-{n:02}.md": note for n in reversed(range(12))}
        pages["knowledge/handoffs/newest.md"] = note.replace("11-28", "11-29")
        query = "```dataview\n" + RESUME_QUERIES["dataview"] + "\n```"
        result = plugin_views(query, "knowledge/RESUME.md", pages)
        selected = re.findall(r"\]\(handoffs/([^)]*)\)", result)
        self.assertEqual(selected, ["newest.md"] + [f"task-{n:02}.md" for n in range(9)])
        for n in range(9, 12):
            self.assertNotIn(f"task-{n:02}.md", result)


if __name__ == "__main__":
    unittest.main()
