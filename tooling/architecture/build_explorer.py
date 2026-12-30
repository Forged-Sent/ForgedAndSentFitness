#!/usr/bin/env python3
"""Build an offline, navigable architecture explorer from tracked repo files.

Python 3.11+ stdlib only. Every tracked path is indexed. Symbol extraction and
dependency edges are explicitly lexical/best-effort, not full program analysis.
"""
from __future__ import annotations

import argparse
import ast
import json
import os
import re
import shutil
import subprocess
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[2]
MODEL = "docs/architecture/explorer/model.json"
SOURCE = ROOT / "docs/architecture/explorer"
OUTPUT = ROOT / "build/architecture-explorer"
REPO_URL = "https://github.com/Forged-Sent/ForgedAndSentFitness"
MAX_SOURCE = 180_000
MAX_ACTIVE_PROTOTYPE = 5_000_000  # hard cap for scanning current prototype only
MAX_SYMBOLS = 150
MAX_EXCERPT = 11

DART_CLASS = re.compile(r"^\s*(?:abstract\s+|sealed\s+|final\s+)?class\s+([A-Za-z_]\w*)\b")
DART_FN = re.compile(
    r"^\s*(?:(?:static|external|async)\s+)*(?:Future(?:<[^>]+>)?|"
    r"FutureOr(?:<[^>]+>)?|Widget|String|bool|void|int|double|"
    r"Stream(?:<[^>]+>)?|List(?:<[^>]+>)?|Map(?:<[^>]+>)?)"
    r"\s+(?:(?:get|set)\s+)?([A-Za-z_]\w*)\s*(?:\(|=>|\{)"
)
JS_FN = re.compile(r"^\s*(?:(?:export|async|default)\s+)*function\s+([A-Za-z_$][\w$]*)\s*\(|"
                   r"^\s*(?:const|let)\s+([A-Za-z_$][\w$]*)\s*=\s*(?:async\s*)?\(")
CLASS_JS = re.compile(r"^\s*(?:export\s+)?class\s+([A-Za-z_$][\w$]*)\b")
PS_FN = re.compile(r"^\s*function\s+([A-Za-z_][\w-]*)\s*(?:\(|\{)", re.I)
SH_FN = re.compile(r"^\s*(?:function\s+)?([A-Za-z_]\w*)\(\)\s*\{")
YAML_JOB = re.compile(r"^  ([a-zA-Z][a-zA-Z0-9_-]*):\s*$")
HEADER = re.compile(r"^(#{1,4})\s+(.{1,120})$")
IMPORT_DART = re.compile(r"^\s*(?:import|export|part)\s+['\"]([^'\"]+)['\"]")
IMPORT_JS = re.compile(r"^\s*(?:import|export)\s+.*?from\s+['\"]([^'\"]+)['\"]")
MARKDOWN_LINK = re.compile(r"\]\(([^) #]+)(?:#[^)]+)?\)")
PATH_REF = re.compile(r"(?<![\w.-])(?:[.\w-]+/)+[\w.-]+\.(?:dart|py|js|mjs|md|json|yaml|yml|sh|ps1|cmd|toml|rules|html|command)\b")
SECRET = re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH |)PRIVATE KEY-----|github_pat_|ghp_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9]{20,}", re.I)


def tracked(root: Path) -> list[str]:
    proc = subprocess.run(["git", "ls-files", "-z"], cwd=root, capture_output=True, check=True)
    return sorted(p.decode("utf-8", errors="replace") for p in proc.stdout.split(b"\0") if p)


def category(path: str) -> str:
    if path == "index.html" or path.startswith(("versions/", "dev/")):
        return "prototype"
    if path.startswith("mobile/"):
        return "flutter"
    if path.startswith("firebase/") or path in ("firebase.json", ".firebaserc"):
        return "firebase"
    if path.startswith((".agents/", ".claude/", ".codex/")) or path in ("AGENTS.md", "CLAUDE.md"):
        return "agents"
    if path.startswith(".github/"):
        return "automation"
    if path.startswith("tooling/"):
        return "tooling"
    if path.startswith(("docs/", "README")):
        return "docs"
    if path.startswith("seed/"):
        return "data"
    return "other"


def language(path: str) -> str:
    name = PurePosixPath(path).name
    if name.startswith("app-v") and path.startswith("versions/"):
        return "html-archive"
    return {
        ".py":"python", ".dart":"dart", ".ps1":"powershell", ".sh":"shell", ".command":"shell",
        ".js":"javascript", ".mjs":"javascript", ".yml":"yaml", ".yaml":"yaml",
        ".md":"markdown", ".json":"json", ".rules":"firebase-rules", ".html":"html",
        ".cmd":"batch", ".toml":"toml"
    }.get(PurePosixPath(path).suffix.lower(), "text")


def purpose(path: str, model: dict) -> str:
    for node in model["systems"]:
        if node["stage"] == "current" and path in node.get("files", []):
            return node["purpose"]
    if path.startswith("versions/"):
        return "Archived prototype snapshot. Searchable by filename; large archived source is not embedded."
    return "No curated summary yet. Inspect the linked source; automated symbol and reference extraction is best effort."


def file_data(root: Path, path: str) -> tuple[list[str], bool]:
    file = root / path
    try:
        limit = MAX_ACTIVE_PROTOTYPE if path == "index.html" else MAX_SOURCE
        if file.stat().st_size > limit:
            return [], True
        return file.read_text(encoding="utf-8").splitlines(), False
    except (UnicodeError, OSError):
        return [], True


def make_symbol(path: str, name: str, kind: str, line: int, lines: list[str],
                notes: dict, summary: str = "") -> dict:
    key = f"{path}::{name}"
    short = name.split(".")[-1]
    doc = notes.get(key, notes.get(f"{path}::{short}", ""))
    excerpt = "\n".join(lines[line-1:min(len(lines), line+MAX_EXCERPT-1)])[:1000]
    if SECRET.search(excerpt):
        excerpt = "[Source excerpt suppressed; inspect repository file directly.]"
    return {
        "id":f"{path}:{line}:{name}", "name":name, "kind":kind, "line":line,
        "signature":lines[line-1].strip()[:190], "description":doc or summary or
        "No vetted behavior summary yet. Read the implementation and tests.",
        "curated":bool(doc), "excerpt":excerpt
    }


def symbols_for(path: str, lines: list[str], notes: dict) -> list[dict]:
    out: list[dict] = []
    lang = language(path)
    if lang == "python":
        try:
            tree = ast.parse("\n".join(lines), filename=path)
        except (SyntaxError, ValueError):
            return []
        def visit(nodes, prefix=""):
            for node in nodes:
                if isinstance(node, ast.ClassDef):
                    name = prefix + node.name
                    summary = (ast.get_docstring(node) or "").split("\n")[0][:200]
                    out.append(make_symbol(path, name, "class", node.lineno, lines, notes, summary))
                    visit(node.body, name+".")
                elif isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
                    name = prefix + node.name
                    summary = (ast.get_docstring(node) or "").split("\n")[0][:200]
                    out.append(make_symbol(path, name, "function", node.lineno, lines, notes, summary))
                    visit(node.body, name+".")
        visit(tree.body)
    elif lang in ("dart", "javascript", "html"):
        current_class = ""
        for idx, line in enumerate(lines, 1):
            c = (DART_CLASS if lang == "dart" else CLASS_JS).search(line)
            if c:
                current_class = c.group(1)
                out.append(make_symbol(path, current_class, "class", idx, lines, notes))
            else:
                f = (DART_FN if lang == "dart" else JS_FN).search(line)
                if f:
                    name = next((g for g in f.groups() if g), "")
                    # Dart methods have their owning class as a readable prefix.
                    name = (current_class + "." + name) if current_class and name not in ("main",) else name
                    out.append(make_symbol(path, name, "function", idx, lines, notes))
    elif lang in ("powershell", "shell"):
        expression = PS_FN if lang == "powershell" else SH_FN
        for idx, line in enumerate(lines, 1):
            m = expression.search(line)
            if m:
                out.append(make_symbol(path, m.group(1), "function", idx, lines, notes))
    elif lang == "yaml" and path.startswith(".github/workflows/"):
        for idx, line in enumerate(lines, 1):
            m = YAML_JOB.match(line)
            if m and m.group(1) not in ("on", "permissions", "concurrency"):
                out.append(make_symbol(path, m.group(1), "CI job", idx, lines, notes))
    elif lang == "markdown":
        for idx, line in enumerate(lines, 1):
            m = HEADER.match(line)
            if m:
                out.append(make_symbol(path, m.group(2).strip(), "section", idx, lines, notes))
    elif lang == "json" and path in ("firebase.json", "tooling/versions.json", "mobile/pubspec.yaml"):
        try:
            for key in json.loads("\n".join(lines)):
                out.append(make_symbol(path, key, "config key", 1, lines, notes))
        except (ValueError, TypeError):
            pass
    return out


def resolve_relative(path: str, target: str, known: set[str]) -> str | None:
    if target.startswith(("http:", "https:", "#", "mailto:", "data:")):
        return None
    # Repo-relative names as well as relative to current file.
    possibilities = [target, str(PurePosixPath(path).parent / target)]
    for candidate in possibilities:
        parts = []
        for piece in candidate.split("/"):
            if piece in ("", "."):
                continue
            if piece == "..":
                if parts:
                    parts.pop()
                else:
                    return None
            else:
                parts.append(piece)
        name = "/".join(parts)
        for value in (name, name+"/README.md", name+"/index.html"):
            if value in known and value != path:
                return value
    return None


def dependencies(path: str, lines: list[str], known: set[str], modules: dict) -> tuple[list[dict], list[str]]:
    found: dict[str, dict] = {}
    external: set[str] = set()
    lang = language(path)
    def add(target: str, kind: str, line: int, confidence: str):
        if target != path and target in known:
            rank = {"import": 4, "documentation link": 3, "mentions path": 1}
            existing = found.get(target)
            if existing is None or rank[kind] > rank[existing["kind"]]:
                found[target] = {"target":target,"kind":kind,"line":line,"confidence":confidence}
    for ix, line in enumerate(lines, 1):
        if lang in ("dart", "javascript", "html"):
            m = (IMPORT_DART if lang == "dart" else IMPORT_JS).match(line)
            if m:
                value = m.group(1)
                if value.startswith(("package:", "dart:")):
                    external.add(value.split("/")[0] if value.startswith("package:") else value)
                else:
                    target = resolve_relative(path, value, known)
                    if target:
                        add(target, "import", ix, "explicit")
        if lang == "python":
            m = re.match(r"^\s*(?:from\s+([\w.]+)\s+import|import\s+([\w.]+))", line)
            if m:
                module = next((v for v in m.groups() if v), "")
                target = modules.get(module) or modules.get(module.split(".")[-1])
                if target:
                    add(target, "import", ix, "inferred-module")
        if lang == "markdown":
            for ref in MARKDOWN_LINK.findall(line):
                target = resolve_relative(path, ref, known)
                if target:
                    add(target, "documentation link", ix, "explicit")
        if len(line) < 500:
            for ref in PATH_REF.findall(line):
                target = resolve_relative(path, ref, known)
                if target:
                    add(target, "mentions path", ix, "lexical")
    return sorted(found.values(), key=lambda e:(e["target"],e["kind"])), sorted(external)


def build_catalog(root: Path, paths: list[str], model: dict, ref: str, strict: bool = False) -> dict:
    paths = sorted(dict.fromkeys(paths))
    known = set(paths)
    modules = {PurePosixPath(p).stem:p for p in paths if p.endswith(".py")}
    for p in paths:
        if p.endswith(".py"):
            modules[p[:-3].replace("/",".")] = p
    catalog = []
    for p in paths:
        lines, omitted = file_data(root,p)
        edges, external = dependencies(p,lines,known,modules)
        all_symbols = symbols_for(p,lines,model["symbolNotes"])
        symbol_list = all_symbols[:MAX_SYMBOLS]
        catalog.append({
            "path":p,"category":category(p),"language":language(p),
            "largeOrBinary":omitted,"symbols":symbol_list,
            "symbolCount":len(all_symbols),
            "symbolOverflow":len(all_symbols) > MAX_SYMBOLS,
            "deps":edges,
            "externals":external,"description":purpose(p,model)
        })
    back: dict[str,set[str]] = {p:set() for p in paths}
    for f in catalog:
        for dep in f["deps"]:
            back[dep["target"]].add(f["path"])
    for f in catalog:
        f["usedBy"] = sorted(back[f["path"]])
    errors = []
    for node in model["systems"]:
        if node.get("stage") != "planned":
            for owned in node.get("files", []):
                if owned not in known:
                    errors.append(f"Model {node['id']} references absent file {owned}")
    if errors:
        raise ValueError("\n".join(errors))
    documents = []
    for p in paths:
        if p.endswith(".md"):
            try:
                body = (root/p).read_text(encoding="utf-8")
                if len(body) <= 120_000:
                    title = next((line.lstrip("# ").strip() for line in body.splitlines()
                                  if line.startswith("# ")), PurePosixPath(p).name)
                    documents.append({"path":p,"title":title,"markdown":body})
            except (OSError, UnicodeError):
                continue
    page_flow = None
    if model.get("pageFlowSource"):
        import runpy
        path = model["pageFlowSource"]
        if path not in known:
            raise ValueError(f"Page flow source is not tracked: {path}")
        builder = runpy.run_path(str(Path(__file__).with_name("page_flow.py")))["build_page_flow"]
        page_flow = builder(root, known, model, json.loads((root / path).read_text(encoding="utf-8")), strict=strict)
    return {
        "schema":1, "repository":REPO_URL,"ref":ref,
        "model":model, "documents":documents, "pageFlow":page_flow,
        "stats":{
            "files":len(catalog),
            "documents":len(documents),
            "symbols":sum(len(f["symbols"]) for f in catalog),
            "links":sum(len(f["deps"]) for f in catalog),
            "archived":sum(f["path"].startswith("versions/") for f in catalog),
            "largeOmitted":sum(f["largeOrBinary"] for f in catalog)
        },
        "files":catalog
    }


def produce_data_js(catalog: dict) -> str:
    raw = json.dumps(catalog, ensure_ascii=False, separators=(",",":"),sort_keys=True)
    safe = raw.replace("<","\\u003c").replace(">","\\u003e").replace("&","\\u0026")
    return "/* Generated from tracked repository sources. Do not edit. */\nwindow.FS_ATLAS_DATA = " + safe + ";\n"


ASSET = re.compile(r"(?:docs/design/reference|mobile/test)/[A-Za-z0-9._/-]+\.png\Z")


def whole_png(data: bytes) -> bool:
    """Whether `data` is a whole PNG file: the signature, then chunks each with a correct checksum,
    the header chunk first, at least one image data chunk, and an empty end chunk last, with nothing
    after it. Pixels are not decoded."""
    import struct
    import zlib
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        return False
    at, first, image = 8, True, False
    while at + 12 <= len(data):
        length, kind = struct.unpack(">I4s", data[at:at + 8])
        end = at + 12 + length
        if end > len(data):
            return False
        body = data[at + 8:at + 8 + length]
        if struct.unpack(">I", data[at + 8 + length:end])[0] != zlib.crc32(kind + body):
            return False
        if first and (kind != b"IHDR" or length != 13):
            return False
        first, at = False, end
        image = image or kind == b"IDAT"
        if kind == b"IEND":
            return at == len(data) and length == 0 and image
    return False


def copy_assets(root: Path, output: Path, paths: list[str], known: set[str]) -> None:
    """Copy the pictures the page flow names to <output>/assets/<path in the repository>.

    Only tracked PNG files from the two picture folders are copied, and the
    folder is rebuilt each time, so nothing a build no longer names stays behind.
    """
    target = output / "assets"
    if target.exists():
        shutil.rmtree(target)
    import runpy
    # The same rule the page flow uses to decide a picture can be shown. The
    # page flow lists a file that fails it as drift, so this is the backstop.
    plain_file = runpy.run_path(str(Path(__file__).with_name("page_flow.py")))["plain_file"]
    for path in paths:
        if not ASSET.fullmatch(path) or ".." in Path(path).parts or path not in known:
            raise ValueError(f"Not a tracked picture the Atlas may copy: {path}")
        # A tracked name can be a symbolic link, and copying follows links.
        if not plain_file(root, path):
            raise ValueError(f"Not a tracked picture the Atlas may copy: {path} (a symbolic link, or not a file in the repository)")
        # A .png name is not a picture: the bytes must be one, whole, or the Atlas would publish any file.
        if not whole_png((root / path).read_bytes()):
            raise ValueError(f"Not a tracked picture the Atlas may copy: {path} (not a PNG: not a whole, unbroken one)")
        (target / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(root / path, target / path)


def write(root: Path, output: Path, catalog: dict) -> None:
    output.mkdir(parents=True,exist_ok=True)
    source = root / "docs/architecture/explorer"
    for name in ("index.html","site.css","site.js","page-flow.js"):
        shutil.copyfile(source/name,output/name)
    copy_assets(root, output, (catalog.get("pageFlow") or {}).get("assets") or [], {f["path"] for f in catalog["files"]})
    catalog_js = produce_data_js(catalog)
    (output/"data.js").write_text(catalog_js,encoding="utf-8")
    html = (source/"index.html").read_text(encoding="utf-8")
    css = (source/"site.css").read_text(encoding="utf-8")
    site_js = (source/"site.js").read_text(encoding="utf-8")
    flow_js = (source/"page-flow.js").read_text(encoding="utf-8")
    if any("</script" in js.lower() for js in (site_js, flow_js)) or "</style" in css.lower():
        raise ValueError("Unsafe inline asset terminator; cannot build single-file HTML")
    newline = chr(10)
    inline = (
        ('<link rel="stylesheet" href="site.css">', '<style>' + newline + css + newline + '</style>'),
        ('<script src="data.js"></script>', '<script>' + newline + catalog_js + newline + '</script>'),
        ('<script src="page-flow.js"></script>', '<script>' + newline + flow_js + newline + '</script>'),
        ('<script src="site.js"></script>', '<script>' + newline + site_js + newline + '</script>'),
    )
    for old, new in inline:
        if html.count(old) != 1:
            raise ValueError("Missing or repeated offline HTML asset reference: " + old)
        html = html.replace(old, new)
    (output/"Architecture-Atlas.html").write_text(html,encoding="utf-8")


def report_attention(page_flow: dict | None, source: str | None) -> None:
    """Say which page-flow evidence went stale. This never changes the exit code."""
    items = (page_flow or {}).get("attention") or []
    if not items:
        return
    print(f"Page flow: {len(items)} item(s) need attention. The build passes; each one earns no credit "
          f"until {source} is updated (see 'When evidence goes stale' in docs/architecture/explorer/README.md).")
    for item in items:
        line = f"{item['message']} [{'; '.join(item['where'])}]"
        print("  - " + line)
        if os.environ.get("GITHUB_ACTIONS") == "true":
            # Workflow commands end at a newline; escape so a quote cannot start another one.
            text = line.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
            print(f"::warning file={source},title=Atlas page-flow evidence is stale::{text}")


def release_gaps(flow: dict, channel: str, revision: str) -> list[str]:
    """Check one complete candidate independently of ordinary PR progress."""
    gaps = []
    for screen in flow["screens"]:
        incomplete = [item for item in screen["items"]
                      if revision not in item["verifiedRevisions"] or item["openBlockers"]]
        if screen["availability"] != "implemented" or screen["openBlockers"] or incomplete:
            gaps.append(f"{screen['id']}: {len(incomplete)} items lack candidate proof or have blockers")
    for group in flow["release"]:
        for item in group["items"]:
            if channel == "pilot" and item["scope"] == "public":
                continue
            if item["state"] != "closed" or item.get("revision") != revision:
                gaps.append(f"{group['id']}/{item['id']}: {item['basis']} · {item['state']} for this candidate")
    return gaps


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Generate an offline browser-ready site (default)")
    parser.add_argument("--check", action="store_true", help="Validate model references and source index without writing")
    parser.add_argument("--strict", action="store_true",
                        help="Fail when page-flow evidence has gone stale. Without it, stale evidence loses "
                             "its credit, is listed under Needs attention, and the build passes")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--release", choices=("pilot", "public"), help="Check the full app against one source SHA")
    parser.add_argument("--revision", help="Full source SHA of the build, before recording evidence")
    args=parser.parse_args()
    if bool(args.release) != bool(args.revision) or (args.revision and not re.fullmatch("[a-f0-9]{40}", args.revision)):
        parser.error("--release and --revision require each other and a full commit SHA")
    if args.release:
        args.check = args.strict = True
    try:
        model=json.loads((ROOT/MODEL).read_text(encoding="utf-8"))
        paths=tracked(ROOT)
        head=subprocess.run(["git","rev-parse","HEAD"],cwd=ROOT,check=True,capture_output=True,text=True).stdout.strip()
        catalog=build_catalog(ROOT,paths,model,head,strict=args.strict)
        if not args.check:
            write(ROOT,args.output,catalog)
    except (OSError,ValueError,subprocess.CalledProcessError) as exc:
        print(f"Architecture Explorer ERROR: {exc}")
        return 1
    stats=catalog["stats"]
    print(f"Architecture index: {stats['files']} files, {stats['symbols']} symbols, {stats['links']} traceable links; {stats['archived']} archived snapshots.")
    report_attention(catalog.get("pageFlow"), model.get("pageFlowSource"))
    if args.release:
        if subprocess.run(["git", "merge-base", "--is-ancestor", args.revision, head], cwd=ROOT).returncode:
            print("Candidate revision is not in this checkout's history.")
            return 1
        gaps = release_gaps(catalog["pageFlow"], args.release, args.revision)
        if any((ROOT / "docs/knowledge/batch").glob("*.json")):
            gaps.append("Reconcile pending progress notes against the candidate first.")
        for gap in gaps:
            print("OPEN", gap)
        print(f"{args.release}: {len(gaps)} outstanding screens or release checks. No deployment or approval.")
        return int(bool(gaps))
    if not args.check:
        print(f"Open: {(args.output/'index.html').resolve()}")
    return 0


if __name__=="__main__":
    raise SystemExit(main())
