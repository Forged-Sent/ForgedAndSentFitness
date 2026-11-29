"""Shared URL rewriting for the Markdown/HTML forms accepted by the docs site."""
from __future__ import annotations

import html
import posixpath
import re
from urllib.parse import unquote

# Destinations may use angle brackets, escaped punctuation or balanced parens.
DESTINATION = r"<[^>\r\n]*>|(?:\\.|[^\\\s()<>]|\((?:\\.|[^\\()])*\))+"
TITLE = r'''(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\([^)]*\))'''


def repository_path(source: str, path: str) -> str:
    decoded = unquote(path)
    target = posixpath.normpath(posixpath.join(posixpath.dirname(source), decoded))
    if target == ".." or target.startswith(("../", "/")) or "\\" in decoded:
        raise ValueError(f"{source}: link escapes repository root: {path}")
    return target


def rewrite_links(text: str, destination, wiki=None) -> str:
    """Preserve code examples and link labels/titles; rewrite only URL values."""
    protected = []
    marker = "\x00site-code-"
    while marker in text:
        marker += "-"

    def protect(value: str) -> str:
        token = f"{marker}{len(protected)}\x00" + "\n" * value.count("\n")
        protected.append((token, value))
        return token

    # List indentation belongs to the container, not to a code block. Track
    # content columns so nested items and continuation paragraphs stay prose.
    # Indented code cannot interrupt a paragraph (CommonMark section 4.4).
    parts, block, fence = [], [], None
    lists, paragraph = [], False
    fence_indent = 0
    for line in text.splitlines(keepends=True):
        expanded = line.expandtabs(4)
        indent = len(expanded) - len(expanded.lstrip(" "))
        if fence:
            block.append(line)
            if re.fullmatch(r" {0," + str(fence_indent + 3) + "}" + re.escape(fence[0]) + "{" + str(len(fence)) + r",}[ \t]*\n?", expanded):
                parts.append(protect("".join(block)))
                block, fence = [], None
            continue
        if not line.strip():
            parts.append(line)
            paragraph = False
            continue
        while lists and indent < lists[-1]:
            lists.pop()
        base = lists[-1] if lists else 0
        item = re.match(r" {0," + str(base + 3) + r"}(?:[-+*]|\d{1,9}[.)])([ \t]+|$)", expanded)
        if item:
            # More than four padding spaces means one separator plus code.
            padding = len(item[1])
            base = item.end() - padding + (padding if 1 <= padding <= 4 else 1)
            lists.append(base)
            paragraph = False
            remainder = expanded[base:]
        else:
            remainder = expanded[base:]
        opening = re.match(r" {0,3}(`{3,}|~{3,})", remainder)
        if opening:
            block, fence, fence_indent = [line], opening[1], base
            paragraph = False
        elif len(remainder) - len(remainder.lstrip(" ")) >= 4 and not paragraph:
            parts.append(protect(line))
        else:
            parts.append(line)
            paragraph = not bool(re.match(r" {0,3}(?:#{1,6}(?:\s|$)|(?:[-*_][ \t]*){3,}$)", remainder))
    if block:
        parts.append(protect("".join(block)))
    # A span may cross a soft line break, never a blank paragraph or an
    # already-protected block. Otherwise a stray backtick can hide later links.
    text = re.sub(r"(?<!`)(`+)(?!`)((?:(?!\n[ \t]*\n|\x00)[\s\S])*?)(?<!`)\1(?!`)",
                  lambda m: protect(m[0]), "".join(parts))
    text = re.sub(r"<!--[\s\S]*?-->", lambda m: protect(m[0]), text)

    def value(raw: str, image: bool = False) -> str:
        angled = raw.startswith("<") and raw.endswith(">")
        decoded = html.unescape(re.sub(r"\\([!\"#$%&'()*+,\-./:;<=>?@\[\]\\^_`{|}~])", r"\1",
                                      raw[1:-1] if angled else raw))
        result = destination(decoded, image)
        if result == decoded:
            return raw
        return "<" + result + ">" if angled else result

    def inline(match: re.Match) -> str:
        # Walk back across nested label brackets to distinguish ![image] from
        # [link], including an image used as the label of an outer link.
        cursor, depth = match.start() - 1, 1
        while cursor >= 0 and depth:
            if text[cursor] in "[]" and (cursor == 0 or text[cursor - 1] != "\\"):
                depth += 1 if text[cursor] == "]" else -1
            cursor -= 1
        image = cursor >= 0 and text[cursor] == "!"
        return match["prefix"] + value(match["url"], image) + match["tail"]

    pattern = r"(?P<prefix>(?<!\\)\]\([ \t]*)(?P<url>" + DESTINATION + r")(?P<tail>(?:\s+" + TITLE + r")?\s*\))"
    text = re.sub(pattern, inline, text)
    images = {" ".join((m[2] or m[1]).split()).casefold()
              for m in re.finditer(r"!\[([^]\n]*)\](?:\[([^]\n]*)\])?(?!\()", text)}

    def definition(match: re.Match) -> str:
        if match["label"].startswith("^"):
            return match[0]  # A footnote is prose, not a URL definition.
        image = " ".join(match["label"].split()).casefold() in images
        return match["prefix"] + value(match["url"], image)

    text = re.sub(r"(?m)^(?P<prefix> {0,3}\[(?P<label>[^]\n]+)\]:[ \t]*)(?P<url>" + DESTINATION + ")",
                  definition, text)

    def tag(match: re.Match) -> str:
        def attribute(attr: re.Match) -> str:
            if attr["name"].lower() not in {"href", "src"} or attr["url"] is None:
                return attr[0]
            raw = attr["url"].strip("\"'")
            resolved = destination(html.unescape(raw), attr["name"].lower() == "src")
            return attr["prefix"] + attr["name"] + '="' + html.escape(resolved, quote=True) + '"'
        # Consume every attribute, including quoted non-URL values, so a title
        # containing the word href cannot be mistaken for another attribute.
        return re.sub(r'''(?P<prefix>\s+)(?P<name>[^\s/=<>]+)(?:\s*=\s*(?P<url>"[^"]*"|'[^']*'|[^\s>]+))?''',
                      attribute, match[0], flags=re.I)

    text = re.sub(r'''<[/!]?[A-Za-z](?:[^<>'"]|"[^"]*"|'[^']*')*>''', tag, text)
    if wiki:
        # Obsidian escapes the alias pipe inside Markdown tables.
        text = re.sub(r"(!?)\[\[([^#|\]]+?)(#[^|\]]*?)?(\\?\|[^\]]*)?\]\]", wiki, text)
    for token, original in reversed(protected):
        text = text.replace(token, original)
    return text
