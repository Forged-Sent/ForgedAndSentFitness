"""Canaries and emitted-output checks for untrusted proposed Markdown and the Decide page."""
from __future__ import annotations

from html.parser import HTMLParser
import json
from pathlib import Path
import posixpath
import re
from urllib.parse import unquote, urlsplit

from content import links as main_links, live_page
from proposals import prepare_proposals


class ProposalHTML(HTMLParser):
    def __init__(self):
        super().__init__()
        self.in_article = False
        self.errors = []
        self.links = []
        self.text = []
        self.ids = set()

    def handle_starttag(self, tag, attrs):
        if tag == "article":
            self.in_article = True
        attrs = dict(attrs)
        if "id" in attrs:
            self.ids.add(attrs["id"])
        if tag == "a":
            self.links.append(attrs.get("href", ""))
        if not self.in_article:
            return
        if tag in {"script", "style", "iframe", "form", "object", "embed", "svg", "math", "base", "meta"}:
            self.errors.append(f"unexpected {tag} in proposed article")
        for key, value in attrs.items():
            if key.startswith("on") or key in {"style", "srcdoc", "action", "method", "enctype",
                                             "form", "formaction", "formmethod", "formenctype", "formtarget"}:
                self.errors.append(f"unexpected {key} on {tag}")
            normalized = re.sub(r"[\x00-\x20\x7f]", "", value or "")
            if key in {"href", "src", "action"} and re.match(r"(?i)(javascript|vbscript|data):", normalized):
                self.errors.append(f"unsafe {key} on {tag}")

    def handle_endtag(self, tag):
        if tag == "article":
            self.in_article = False

    def handle_data(self, text):
        self.text.append(text)


def check_output(output: Path) -> list[dict]:
    """Return page-attributed failures; the caller decides isolation vs failure."""
    errors = []
    # The Decide page carries notes typed by the team. It is held to the same rule as a
    # proposed page, and a failure there is not isolated: it fails the build.
    decide = [output / "decide.html"] if (output / "decide.html").is_file() else []
    for path in sorted([*(output / "proposed").rglob("*.html"), *(output / "decide").rglob("*.html"), *decide]):
        parser = ProposalHTML()
        parser.feed(path.read_text(encoding="utf-8"))
        if parser.errors:
            errors.append({"page": path.relative_to(output).as_posix(), "link": "",
                           "reason": "proposed HTML: " + "; ".join(parser.errors)})
    index = json.loads((output / "static/contentIndex.json").read_text(encoding="utf-8"))
    for slug, item in index.items():
        # Quartz search uses innerHTML for these fields. Description already
        # escapes body text; titles must remain plain text too.
        for field in ("title", "content"):
            if "<" in item.get(field, ""):
                errors.append({"page": slug + ".html", "link": "",
                               "reason": f"search {field}: raw HTML in search index"})
        if any("<" in tag for tag in item.get("tags", [])):
            errors.append({"page": slug + ".html", "link": "", "reason": "search tags: raw HTML in search index"})
        proposal = re.match(r"^proposed/pr-(\d+)/", slug)
        if proposal and (not item.get("title", "").startswith(f"Proposed PR #{proposal[1]}: ")
                         or item.get("tags")):
            errors.append({"page": slug + ".html", "link": "", "reason": "search must label proposals and omit their tags"})
    return errors


def write_canaries(content: Path) -> None:
    titles = ["FIRST %% #canary-tag www.example.invalid ![[LIVE]]", "LAST %% done <img src=x onerror=CANARY>"]
    prs = []
    for number, title in enumerate(titles, 900001):
        docs = {"docs/attack.md": '''---
aliases: ../../index
---
# Canary &lt;img src=x onerror=CANARY&gt;

<script>CANARY</script><iframe srcdoc="CANARY"></iframe><style>CANARY</style>
<img src="x" onerror="CANARY"><a href="javascript:CANARY">bad URL</a>
<span action="javascript:CANARY" method="post" enctype="text/plain">Form attribute canary</span>
<a href="JaVaScRiPt:CANARY">mixed case</a><a href="java&#x09;script:CANARY">tab</a>
<a href="java&#x0a;script:CANARY">newline</a><a href="&#106;avascript:CANARY">entity</a>
<img src="data:image/svg+xml,CANARY"><a href="vbscript:CANARY">VB</a>
<object data="CANARY"></object><embed src="CANARY"><svg onload="CANARY"></svg>
<base href="https://example.invalid/"><meta http-equiv="refresh" content="0;url=https://example.invalid/">
<form action="https://example.invalid/"><input formaction="javascript:CANARY"></form>
<table><tr><td>Allowed table</td></tr></table><code>Allowed code</code>
<a href="https://example.invalid/allowed" title="Allowed title">Allowed link</a>

## Section

#canary-body-tag #shared-main-tag

[Local](#section) [Next](next.md#target)
[[Release v1.2 notes#Some Heading]]
[Reference][next-ref]

[next-ref]: next.md#target "Reference title"

```mermaid
flowchart LR
CANARY --> SAFE
```
''', "docs/next.md": "# Next\n\n## Target\n\nSafe text.\n",
                "docs/Release v1.2 notes.md": "# Release v1.2 notes\n\n## Some Heading\n\nSafe text.\n"}
        prs.append({"number": number, "title": title, "author": {"login": "canary"},
                    "headRefOid": "a" * 40, "isCrossRepository": False,
                    "headRepositoryOwner": {"login": "Forged-Sent"},
                    "headRepository": {"name": "ForgedAndSentFitness"},
                    "labels": [{"name": "www.example.invalid label@example.invalid"}],
                    "statusCheckRollup": [{"name": "https://example.invalid/check", "conclusion": "SUCCESS"}],
                    "documents": docs, "changed_docs": [{"path": p, "status": "added"} for p in docs]})
    rejected = dict(prs[0], number=900003, title="Control-character canary",
                    documents={"docs/control.md": "# Control \x7f\x80\n"},
                    changed_docs=[{"path": "docs/control.md", "status": "added"}])
    prs.append(rejected)
    prs.append(dict(prs[0], number=900004, proposal_error="Could not preview https://example.invalid/error"))
    data = {"generated_at": "security test", "pull_requests": prs}
    (content / "knowledge").mkdir(parents=True)
    (content / "knowledge/LIVE.md").write_text(live_page(data), encoding="utf-8")
    (content / "index.md").write_text(main_links('''# Security verification only

#shared-main-tag

[Root](../README.md "Title") [Reference][root]

[root]: ../README.md "Reference title"

<a href="../README.md">HTML link</a>
''', "index.md", {"index.md", "knowledge/LIVE.md"}), encoding="utf-8")
    prepare_proposals(content, data)
    (content / "knowledge/LIVE.md").write_text(live_page(data), encoding="utf-8")
    # The Decide page escapes every typed word before it gets here. This canary skips that
    # on purpose, to show the sanitizer alone is enough.
    (content / "decide").mkdir()
    (content / "decide/index.md").write_text('''# Decide canary

<section id="canary-card" class="CANARY" onclick="CANARY" style="CANARY">
<p>DECIDE CANARY TEXT</p>
<script>CANARY</script><img src="x" onerror="CANARY"><a href="javascript:CANARY">bad URL</a>
<form action="https://example.invalid/"><input formaction="javascript:CANARY"></form>
<iframe srcdoc="CANARY"></iframe><style>CANARY</style><svg onload="CANARY"></svg>
<details id="canary-changes"><summary>Kept</summary><p>Folded text</p></details>
</section>
''', encoding="utf-8")


def check_canaries(output: Path) -> None:
    errors = check_output(output)
    if errors:
        raise ValueError("Quartz security canary failed: " + json.dumps(errors))
    for name in ("knowledge/LIVE.html", "proposed/index.html"):
        parser = ProposalHTML()
        parser.feed((output / name).read_text(encoding="utf-8"))
        text = "".join(parser.text)
        if "FIRST" not in text or "LAST" not in text:
            raise ValueError(f"{name}: metadata swallowed another PR row")
        if any("example.invalid" in link or "tags/canary-tag" in link for link in parser.links):
            raise ValueError(f"{name}: metadata became an autolink or tag")
    if (output / "tags/canary-tag.html").exists():
        raise ValueError("metadata generated a tag page")
    if (output / "tags/canary-body-tag.html").exists():
        raise ValueError("proposed body generated a tag page")
    shared_tag = (output / "tags/shared-main-tag.html").read_text(encoding="utf-8")
    if "Canary" in shared_tag:
        raise ValueError("proposed page appeared in a shared main tag listing")
    index = json.loads((output / "static/contentIndex.json").read_text(encoding="utf-8"))
    if not index["proposed/pr-900001/attack"]["title"].startswith("Proposed PR #900001: Canary"):
        raise ValueError("proposed canary missing from actual search index")
    parser = ProposalHTML()
    parser.feed((output / "proposed/pr-900001/attack.html").read_text(encoding="utf-8"))
    article = (output / "proposed/pr-900001/attack.html").read_text(encoding="utf-8")
    for allowed in ('<table>', '<code>Allowed code</code>', 'href="https://example.invalid/allowed"', 'title="Allowed title"'):
        if allowed not in article:
            raise ValueError(f"allowed proposal HTML was lost: {allowed}")
    if sum(link.endswith("next#user-content-target") for link in parser.links) != 2:
        raise ValueError("proposed Markdown reference did not resolve to its heading")
    links = [urlsplit(link) for link in parser.links if "Release" in link]
    if len(links) != 1:
        raise ValueError("dotted wikilink was not rendered as a link")
    target = output / (posixpath.normpath(posixpath.join("proposed/pr-900001", unquote(links[0].path))) + ".html")
    heading = ProposalHTML()
    heading.feed(target.read_text(encoding="utf-8"))
    if unquote(links[0].fragment) not in heading.ids:
        raise ValueError("wikilink heading fragment does not match rendered ID")
    main = ProposalHTML()
    main.feed((output / "index.html").read_text(encoding="utf-8"))
    if sum(link.endswith("/blob/main/README.md") for link in main.links) != 3:
        raise ValueError("main titled/reference/HTML links were not rewritten")
    if (output / "proposed/pr-900003").exists() or any(k.startswith("proposed/pr-900003/") for k in index):
        raise ValueError("control-character proposal survived isolation")
    for name in ("knowledge/LIVE.html", "proposed/index.html"):
        text = (output / name).read_text(encoding="utf-8")
        if "U+007F" not in text or "Preview unavailable" not in text:
            raise ValueError(f"{name}: rejected control-character canary was not reported")
    decide = (output / "decide/index.html").read_text(encoding="utf-8")
    article = decide[decide.index("<article"):decide.index("</article>")]
    for kept in ('id="user-content-canary-card"', 'id="user-content-canary-changes"', "DECIDE CANARY TEXT", "<summary>Kept</summary>"):
        if kept not in article:
            raise ValueError(f"decide/index.html: the Decide page lost what it needs: {kept}")
    if "CANARY\"" in article or "class=\"CANARY" in article:
        raise ValueError("decide/index.html: a typed attribute survived the sanitizer")
