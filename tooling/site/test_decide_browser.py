"""The Decide page's controls in a real browser.

``decide.inline.js`` runs in headless Chrome or Edge on the cards ``decide.py`` writes. Each
choice is clicked as a person would click it, and the address the Post button would then
open is read back and given to the same rules that check a posted answer. Nothing is opened
or sent. Where no such browser can be started the test is skipped and says so; when the
browser runs, a wrong address fails.
"""
import copy
import html
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parent))
import decide
from test_decide import ANSWERS, FUEL, PRACTICE, QUESTIONS, W1

HERE = Path(__file__).resolve().parent
NAMES = ("google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "chrome", "microsoft-edge", "msedge")
PLACES = (
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
    r"Google\Chrome\Application\chrome.exe",
    r"Microsoft\Edge\Application\msedge.exe",
)
NOTE = "Water first & nothing else #1? Two lines:\nsecond line."
DRIVER = """
(function () {
  var out = [];
  Array.prototype.forEach.call(document.querySelectorAll('section.decide-card'), function (section) {
    var radios = section.querySelectorAll('input[type=radio]'), post = section.querySelector('a.decide-post');
    var note = section.querySelector('textarea');
    var card = {id: section.id, before: post.getAttribute('href'), disabled: post.getAttribute('aria-disabled'),
                preselected: Array.prototype.some.call(radios, function (r) { return r.checked; }), urls: []};
    if (radios.length) Array.prototype.forEach.call(radios, function (radio) { radio.click(); card.urls.push(post.href); });
    else { note.value = %s; note.dispatchEvent(new Event('input')); card.urls.push(post.href); }
    out.push(card);
  });
  var result = document.createElement('pre');
  result.id = 'result';
  result.textContent = JSON.stringify(out);
  document.body.appendChild(result);
})();
""" % json.dumps(NOTE)


def browser() -> str | None:
    for name in NAMES:
        found = shutil.which(name)
        if found:
            return found
    roots = [os.environ.get(key) for key in ("PROGRAMFILES", "PROGRAMFILES(X86)", "LOCALAPPDATA")]
    for place in PLACES:
        for candidate in ([Path(place)] if place.startswith("/") else [Path(root) / place for root in roots if root]):
            if candidate.is_file():
                return str(candidate)
    return None


def as_served(page: str) -> str:
    """The cards as the site's sanitizer leaves them: the same markup, every id prefixed."""
    cards = re.findall(r"<section id=[\s\S]*?</section>", page)
    body = '<div id="decide-filter"></div>\n'
    for card in cards:
        if f'id="{PRACTICE}"' in card:
            body += "<h2>Try it: a practice question</h2>\n"
        body += card + "\n"
    body = re.sub(r'\bid="', 'id="user-content-', body)
    script = (HERE / "decide.inline.js").read_text(encoding="utf-8")
    return ('<!doctype html><html><head><meta charset="utf-8"><title>Decide</title></head>'
            f'<body data-slug="decide"><article>{body}</article>'
            f"<script>{script}</script><script>{DRIVER}</script></body></html>")


class BrowserTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        executable = browser()
        if not executable:
            raise unittest.SkipTest("NOT VERIFIED here: no Chrome or Edge was found to run the page's script")
        with patch.object(decide.question_source, "load", side_effect=lambda root: copy.deepcopy(QUESTIONS)):
            cls.view = decide.view(HERE.parents[1], {"answers": ANSWERS})
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
            page = Path(folder) / "decide.html"
            page.write_text(as_served(decide.page(cls.view)), encoding="utf-8")
            command = [executable, "--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
                       "--disable-extensions", f"--user-data-dir={Path(folder) / 'profile'}", "--dump-dom", page.as_uri()]
            try:
                done = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
            except (OSError, subprocess.TimeoutExpired) as error:
                raise unittest.SkipTest(f"NOT VERIFIED here: the browser did not run ({type(error).__name__})")
        found = re.search(r'<pre id="result">([\s\S]*?)</pre>', done.stdout)
        if done.returncode != 0 or not found:
            # The browser, not the page: a page fault would still leave the cards in the dump.
            if 'data-slug="decide"' not in done.stdout:
                raise unittest.SkipTest(f"NOT VERIFIED here: the browser returned no page (exit {done.returncode})")
            raise AssertionError("the page's script did not finish in the browser: " + done.stdout[-2000:])
        cls.cards = {card["id"].removeprefix("user-content-"): card for card in json.loads(html.unescape(found[1]))}
        cls.known = decide.question_source.by_id(QUESTIONS)

    def answer(self, url: str):
        parts = urlsplit(url)
        self.assertEqual((parts.scheme, parts.netloc, parts.path, parts.fragment),
                         ("https", "github.com", "/Forged-Sent/ForgedAndSentFitness/issues/new", ""))
        query = parse_qs(parts.query, keep_blank_values=True)
        self.assertLessEqual(set(query), {"template", "title", "question", "option", "note"})
        self.assertEqual(query["template"], [decide.answer_rules.FORM])
        self.assertEqual(query["title"], ["Answer: " + query["question"][0]])
        self.assertFalse(decide.answer_rules.too_long(url))
        # What GitHub's form makes of those fields, read back as the collector reads an answer.
        body = (f"### Question\n\n{query['question'][0]}\n\n### Your answer\n\n{query['option'][0]}\n\n"
                f"### Your note\n\n{query.get('note', ['_No response_'])[0]}\n")
        fields = decide.answer_rules.parse_body(body)
        return fields, decide.answer_rules.check(fields, self.known, set())

    def test_every_card_gets_its_controls_and_nothing_is_chosen_for_him(self):
        self.assertEqual(set(self.cards), {W1, FUEL, PRACTICE})
        for card in self.cards.values():
            self.assertIsNone(card["before"], card["id"])
            self.assertEqual(card["disabled"], "true", card["id"])
            self.assertFalse(card["preselected"], card["id"])

    def test_clicking_a_choice_makes_an_address_that_is_an_answer_to_that_choice(self):
        keys = []
        for url in self.cards[W1]["urls"]:
            fields, (status, question, key) = self.answer(url)
            self.assertEqual(status, "ok", fields)
            self.assertEqual(question["id"], W1)
            keys.append(key)
        self.assertEqual(keys, ["A", "B", "C", "none", "more"])
        practice = [self.answer(url)[1] for url in self.cards[PRACTICE]["urls"]]
        self.assertEqual([(status, key) for status, _, key in practice], [("ok", key) for key in ("A", "B", "none", "more")])

    def test_a_card_without_choices_posts_the_note_as_the_answer(self):
        (url,) = self.cards[FUEL]["urls"]
        fields, (status, question, key) = self.answer(url)
        self.assertEqual((status, key), ("ok", "note"), fields)
        self.assertEqual(question["id"], FUEL)
        self.assertEqual(fields["note"], NOTE)


if __name__ == "__main__":
    unittest.main()
