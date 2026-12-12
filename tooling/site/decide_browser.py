#!/usr/bin/env python3
"""Drive the Decide page's controls in headless Chrome or Edge, and check what Post would open.

Two uses. ``test_decide_browser.py`` gives it cards written by ``decide.py``. Run as a
script, it serves the site that ``build.py`` built, on loopback, and drives the real page:
once loaded directly, and once reached by the link on the home page. In both, every choice
of every card is clicked as a person would click it, and the address **Post my answer**
would then open is read back and checked by the rules a posted answer is checked by.

Nothing is opened on GitHub and nothing is sent. Python 3.11+, stdlib only.
"""
from __future__ import annotations

import argparse
import html
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import threading
from http.server import ThreadingHTTPServer
from urllib.parse import parse_qs, unquote, unquote_to_bytes, urlsplit

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import decide  # noqa: E402
import serve  # noqa: E402

NAMES = ("google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "chrome", "microsoft-edge", "msedge")
PLACES = (
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
    r"Google\Chrome\Application\chrome.exe",
    r"Microsoft\Edge\Application\msedge.exe",
)
NOTE = "Water first & nothing else #1? Two lines:\nsecond line."
RESULT = "decide-browser-result"
# Waits for the page's own script to add its controls, then clicks through every card.
DRIVER = """
(function () {
  var tries = 0;
  function report(value) {
    var result = document.createElement('pre');
    result.id = %(result)s;
    result.textContent = JSON.stringify(value);
    document.body.appendChild(result);
  }
  function ready() {
    // The sections the page's script turns into cards: each has a place for the Post button.
    var asked = document.querySelectorAll('article section[id^="user-content-"]');
    var waiting = Array.prototype.filter.call(asked, function (section) {
      return document.getElementById('user-content-post-' + section.id.slice('user-content-'.length));
    });
    return document.readyState === 'complete' &&
      waiting.every(function (section) { return section.classList.contains('decide-card') && section.querySelector('a.decide-post'); });
  }
  function collect() {
    var out = [];
    Array.prototype.forEach.call(document.querySelectorAll('section.decide-card'), function (section) {
      var radios = section.querySelectorAll('input[type=radio]'), post = section.querySelector('a.decide-post');
      var note = section.querySelector('textarea');
      var card = {id: section.id, before: post.getAttribute('href'), disabled: post.getAttribute('aria-disabled'),
                  preselected: Array.prototype.some.call(radios, function (r) { return r.checked; }), urls: []};
      if (radios.length) {
        Array.prototype.forEach.call(radios, function (radio) { radio.click(); card.urls.push(post.href); });
        // Back on the first choice, a lettered one, a note is typed: both must be in the address.
        radios[0].click();
        note.value = %(note)s; note.dispatchEvent(new Event('input')); card.noted = post.href;
      }
      else { note.value = %(note)s; note.dispatchEvent(new Event('input')); card.urls.push(post.href); }
      // Post is pressed as a reader would press it. This listener hears the click after the page's
      // own, says whether the page cancelled it, and stops it there: nothing is sent to GitHub.
      var heard = null;
      function hear(event) { heard = {cancelled: event.defaultPrevented, href: post.getAttribute('href')}; event.preventDefault(); }
      document.addEventListener('click', hear);
      post.click();
      document.removeEventListener('click', hear);
      card.pressed = heard;
      out.push(card);
    });
    // Sections with no Post button at all: an area note, which must never offer one.
    var quiet = Array.prototype.filter.call(document.querySelectorAll('article section[id^="user-content-"]'), function (section) {
      return !section.querySelector('a.decide-post');
    }).map(function (section) { return section.id; });
    report({cards: out, quiet: quiet, slug: document.body.getAttribute('data-slug'), from: document.referrer});
  }
  function wait() {
    if (ready()) return collect();
    if (++tries > 200) return report({error: 'the controls never appeared', slug: document.body.getAttribute('data-slug')});
    setTimeout(wait, 50);
  }
  wait();
})();
""" % {"result": json.dumps(RESULT), "note": json.dumps(NOTE)}
# On the home page: follow the first link to the Decide page, as a reader would.
FOLLOW = """
(function () {
  var links = Array.prototype.filter.call(document.querySelectorAll('a[href]'), function (a) {
    var url = new URL(a.href, location.href);
    return /\\/decide\\/?$/.test(url.pathname) && !url.hash;
  });
  if (links.length) links[0].click();
  else { var p = document.createElement('pre'); p.id = %s; p.textContent = JSON.stringify({error: 'the home page has no link to the Decide page'}); document.body.appendChild(p); }
})();
""" % json.dumps(RESULT)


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


class BrowserUnavailable(Exception):
    """The browser could not be run, as distinct from the page being wrong."""


def run(executable: str, address: str) -> dict:
    """Load one address and return what the driver reported.

    The browser runs with its sandbox. Some runners do not let it start that way; only then is it
    run once more without, and that is said. The pages are this repository's own, served from loopback.
    """
    try:
        return load(executable, address, sandbox=True)
    except BrowserUnavailable as first:
        try:
            result = load(executable, address, sandbox=False)
        except BrowserUnavailable:
            raise first from None
        print(f"NOTE: the browser did not start with its sandbox ({first}); it was run without it.", file=sys.stderr)
        return result


def load(executable: str, address: str, sandbox: bool) -> dict:
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        command = [executable, "--headless=new", "--disable-gpu", *([] if sandbox else ["--no-sandbox"]), "--no-first-run", "--disable-extensions",
                   f"--user-data-dir={Path(folder) / 'profile'}", "--virtual-time-budget=20000", "--dump-dom", address]
        try:
            done = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=180)
        except (OSError, subprocess.TimeoutExpired) as error:
            raise BrowserUnavailable(f"the browser did not run ({type(error).__name__})") from error
    found = re.search(r'<pre id="%s">([\s\S]*?)</pre>' % RESULT, done.stdout)
    if not found:
        if "<body" not in done.stdout:
            raise BrowserUnavailable(f"the browser returned no page (exit {done.returncode})")
        return {"error": "the page's script did not finish in the browser"}
    return json.loads(html.unescape(found[1]))


def read_address(url: str) -> dict:
    """The fields of a form address, as GitHub's form would hand them back. Raises ValueError."""
    parts = urlsplit(url)
    if (parts.scheme, parts.netloc, parts.path, parts.fragment) != ("https", "github.com", f"/{decide.answer_rules.REPOSITORY}/issues/new", ""):
        raise ValueError("not the form's address: " + url[:120])
    query = parse_qs(parts.query, keep_blank_values=True)
    if not set(query) <= {"template", "title", "question", "option", "note"} or any(len(v) != 1 for v in query.values()):
        raise ValueError("the address carries something other than the form's fields")
    if not {"template", "title", "question", "option"} <= set(query):
        raise ValueError("the address leaves out one of the form's fields")
    if query.get("template") != [decide.answer_rules.FORM] or query.get("title") != ["Answer: " + query.get("question", [""])[0]]:
        raise ValueError("the address names the wrong form or title")
    if decide.answer_rules.too_long(url):
        raise ValueError("the address is too long to survive signing in")
    body = (f"### Question\n\n{query['question'][0]}\n\n### Your answer\n\n{query['option'][0]}\n\n"
            f"### Your note\n\n{query.get('note', ['_No response_'])[0]}\n")
    fields = decide.answer_rules.parse_body(body)
    if fields is None:
        raise ValueError("the form's text could not be read back")
    return fields


_RAW = re.compile(r"[\x00-\x20\x7f]")


def _as_said(url: str) -> tuple:
    """An address as what it says. Only the form's fields are decoded, each on its own.

    The scheme, host, path and fragment are kept as written: a server may route "%6Eew" apart
    from "new". The query is split at "&" and "=" before anything is decoded, so "%26" never
    becomes a second field; a "+" is a space, as a form reads it, so "+" and "%2B" stay different.
    """
    def plain(text: str) -> bytes:
        return unquote_to_bytes(text.replace("+", " "))
    rest, hashed, fragment = url.partition("#")
    where, asked, query = rest.partition("?")
    fields = tuple((plain(name), plain(value) if equals else None)
                   for name, equals, value in (pair.partition("=") for pair in query.split("&")))
    return where, asked, fields, hashed, fragment


def same_address(first: str, second: str) -> bool:
    """Whether two addresses differ only in how their characters are written.

    A link's href attribute keeps the address as the page typed it; the href property is the
    browser's own writing of it, and Chrome writes an apostrophe in the query as %27. Both are
    compared as said, so that difference passes and any other one fails. A raw space or control
    character is never written two ways: a browser drops a tab or a line break, and trims the
    ends, so two addresses that differ and hold one are not the same.
    """
    if first == second:
        return True
    if _RAW.search(first) or _RAW.search(second):
        return False
    return _as_said(first) == _as_said(second)


def problems(result: dict, questions: list[dict], notes: list[str] = ()) -> list[str]:
    """What is wrong with what the browser reported, for these questions. Empty when nothing is.

    `notes` are the area notes: Atlas items with no record and no choices, shown with no Post button.
    """
    if "error" in result:
        return [result["error"]]
    slug = result.get("slug") or ""
    if slug != "decide" and not slug.startswith("decide/"):
        return ["the page is not the Decide page"]
    known = decide.question_source.by_id({"questions": questions})
    cards = {card["id"].removeprefix("user-content-"): card for card in result["cards"]}
    found = []
    if len(cards) != len(result["cards"]):
        names = [card["id"] for card in result["cards"]]
        found.append(f"a card is on the page more than once: {sorted({name for name in names if names.count(name) > 1})[:5]}")
    quiet = {name.removeprefix("user-content-") for name in result.get("quiet") or []}
    for note in notes:
        if note not in quiet:
            found.append(f"{note}: an area note offers a Post button")
    if set(cards) != {q["id"] for q in questions}:
        found.append(f"the cards are not the open questions: {sorted(set(cards) ^ {q['id'] for q in questions})[:5]}")
    for question in questions:
        card = cards.get(question["id"])
        if card is None:
            continue
        if card["before"] is not None or card["disabled"] != "true" or card["preselected"]:
            found.append(f"{question['id']}: something is chosen or can be posted before he chooses")
        expected = ([o["key"] for o in question["options"]] + ["none", "more"]) if question["options"] else ["note"]
        keys = []
        for url in card["urls"]:
            try:
                fields = read_address(url)
            except ValueError as error:
                found.append(f"{question['id']}: {error}")
                continue
            status, asked, key = decide.answer_rules.check(fields, known, set())
            if status != "ok" or asked is not question:
                found.append(f"{question['id']}: an address that would be refused ({status})")
            elif key == "note" and fields["note"] != NOTE:
                found.append(f"{question['id']}: the note did not come back as typed")
            keys.append(key)
        if keys != expected:
            found.append(f"{question['id']}: choices {keys}, expected {expected}")
        shown = card.get("noted") if question["options"] else (card["urls"][-1] if card["urls"] else None)
        pressed = card.get("pressed")
        # The attribute is the address as typed and "shown" the browser's writing of it: compared as said.
        if (not isinstance(pressed, dict) or pressed.get("cancelled") is not False or not shown
                or not isinstance(pressed.get("href"), str) or not same_address(pressed["href"], shown)):
            found.append(f"{question['id']}: pressing Post did not go to the address the card showed")
        if question["options"]:
            # A note typed on a card with choices travels with the choice, whole.
            try:
                fields = read_address(card.get("noted") or "")
            except ValueError as error:
                found.append(f"{question['id']}: with a note typed, {error}")
                continue
            status, asked, key = decide.answer_rules.check(fields, known, set())
            if (status, key) != ("ok", question["options"][0]["key"]) or asked is not question or fields["note"] != NOTE:
                found.append(f"{question['id']}: a note typed beside a choice did not come back with that choice, as typed")
    return found


class Handler(serve.Handler):
    """The generated site, with the driver added to the two pages under test and to nothing else."""
    scripts: dict[str, str] = {}

    def do_GET(self):
        script = self.scripts.get(unquote(urlsplit(self.path).path))
        if script is None:
            return super().do_GET()
        out, self.wfile = self.wfile, io.BytesIO()
        try:
            super().do_GET()
        finally:
            captured, self.wfile = self.wfile.getvalue(), out
        head, _, body = captured.partition(b"\r\n\r\n")
        body = body.replace(b"</body>", b"<script>" + script.encode("utf-8") + b"</script></body>", 1)
        head = re.sub(rb"Content-Length: \d+", b"Content-Length: " + str(len(body)).encode(), head)
        out.write(head + b"\r\n\r\n" + body)

    def log_message(self, *args):
        pass


def check_built(site: Path, executable: str) -> tuple[list[str], str]:
    """Drive the built Decide page. Returns (problems, a line saying what was checked)."""
    loaded = decide.question_source.load(ROOT)["questions"]
    questions = [q for q in loaded if not decide.priority.placeholder(q)]
    notes = [q["id"] for q in loaded if decide.priority.placeholder(q)]
    Handler.scripts = {serve.PREFIX + "decide/": DRIVER, serve.PREFIX: FOLLOW}
    previous, serve.ROOT = serve.ROOT, site
    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    base = f"http://127.0.0.1:{server.server_address[1]}{serve.PREFIX}"
    found, addresses = [], 0
    try:
        for name, address in (("loaded directly", base + "decide/"), ("reached from the home page", base)):
            result = run(executable, address)
            found += [f"{name}: {problem}" for problem in problems(result, questions, notes)]
            if name.startswith("reached") and "error" not in result and not (result.get("from") or "").startswith(base):
                found.append(f"{name}: the page was not reached by the home page's link")
            addresses = max(addresses, sum(len(card["urls"]) for card in result.get("cards", [])))
    finally:
        server.shutdown()
        server.server_close()
        serve.ROOT = previous
    return found, (f"{len(questions)} cards, {len(notes)} area notes with no Post button, {addresses} addresses, "
                   "loaded directly and reached from the home page")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--site", type=Path, default=ROOT / "build/docs-site/public", help="the folder build.py wrote")
    parser.add_argument("--require-browser", action="store_true", help="fail, instead of skipping, where no browser can be run")
    args = parser.parse_args()
    if not (args.site / "decide/index.html").is_file():
        print(f"FAIL: no built Decide page under {args.site}; run tooling/site/build.py first")
        return 1
    executable = browser()
    try:
        if not executable:
            raise BrowserUnavailable("no Chrome or Edge was found")
        found, checked = check_built(args.site.resolve(), executable)
    except BrowserUnavailable as error:
        print(f"{'FAIL' if args.require_browser else 'NOT VERIFIED'}: the built Decide page was not driven in a browser: {error}")
        return 1 if args.require_browser else 0
    for problem in found:
        print("FAIL: " + problem)
    if not found:
        print("PASS: the built Decide page in a browser: " + checked)
    return 1 if found else 0


if __name__ == "__main__":
    raise SystemExit(main())
