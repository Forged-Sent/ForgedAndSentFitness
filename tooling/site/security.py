"""Canaries and emitted-output checks for untrusted proposed Markdown."""
from __future__ import annotations

from html.parser import HTMLParser
import json
from pathlib import Path
import re

from content import live_page
from proposals import prepare_proposals


class ProposalHTML(HTMLParser):
    def __init__(self):
        super().__init__()
        self.in_article = False
        self.errors = []
        self.links = []
        self.text = []

    def handle_starttag(self, tag, attrs):
        if tag == "article":
            self.in_article = True
        attrs = dict(attrs)
        if tag == "a":
            self.links.append(attrs.get("href", ""))
        if not self.in_article:
            return
        if tag in {"script", "style", "iframe", "form", "object", "embed", "svg", "math"}:
            self.errors.append(f"unexpected {tag} in proposed article")
        for key, value in attrs.items():
            if key.startswith("on") or key in {"style", "srcdoc"}:
                self.errors.append(f"unexpected {key} on {tag}")
            if key in {"href", "src", "action"} and re.match(r"(?i)\s*(javascript|vbscript|data):", value or ""):
                self.errors.append(f"unsafe {key} on {tag}")

    def handle_endtag(self, tag):
        if tag == "article":
            self.in_article = False

    def handle_data(self, text):
        self.text.append(text)


def check_output(output: Path) -> None:
    for path in sorted((output / "proposed").rglob("*.html")):
        parser = ProposalHTML()
        parser.feed(path.read_text(encoding="utf-8"))
        if parser.errors:
            raise ValueError(f"{path}: proposed HTML: {'; '.join(parser.errors)}")
    index = json.loads((output / "static/contentIndex.json").read_text(encoding="utf-8"))
    for slug, item in index.items():
        # Quartz search uses innerHTML for these fields. Description already
        # escapes body text; titles must remain plain text too.
        for field in ("title", "content"):
            if "<" in item.get(field, ""):
                raise ValueError(f"{slug}: search {field}: raw HTML in search index")
        if any("<" in tag for tag in item.get("tags", [])):
            raise ValueError(f"{slug}: search tags: raw HTML in search index")
        proposal = re.match(r"^proposed/pr-(\d+)/", slug)
        if proposal and (not item.get("title", "").startswith(f"Proposed PR #{proposal[1]}: ")
                         or item.get("tags")):
            raise ValueError(f"{slug}: search must label proposals and omit their tags")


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

## Section

#canary-body-tag #shared-main-tag

[Local](#section) [Next](next.md#target)

```mermaid
flowchart LR
CANARY --> SAFE
```
''', "docs/next.md": "# Next\n\n## Target\n\nSafe text.\n"}
        prs.append({"number": number, "title": title, "author": {"login": "canary"},
                    "headRefOid": "a" * 40, "isCrossRepository": False,
                    "headRepositoryOwner": {"login": "Forged-Sent"},
                    "headRepository": {"name": "ForgedAndSentFitness"},
                    "documents": docs, "changed_docs": [{"path": p, "status": "added"} for p in docs]})
    data = {"generated_at": "security test", "pull_requests": prs}
    (content / "knowledge").mkdir(parents=True)
    (content / "knowledge/LIVE.md").write_text(live_page(data), encoding="utf-8")
    (content / "index.md").write_text("# Security verification only\n\n#shared-main-tag\n", encoding="utf-8")
    prepare_proposals(content, data)


def check_canaries(output: Path) -> None:
    check_output(output)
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
