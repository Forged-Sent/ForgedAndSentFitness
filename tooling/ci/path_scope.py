#!/usr/bin/env python3
"""Fail-safe CI classification. Unknown paths trigger all CI jobs.

CI is mandatory while independent AI/human review is optional. Unknown files
trigger the full matrix without requiring a second person's approval.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "policy"))
from review_scope import is_lightweight_path


# Static documentation assets (screenshots, diagrams). Design mockup HTML is
# only allowed under docs/design/; CI never executes either, so the policy
# job remains mandatory while platform builds are unnecessary. Review is advisory.
DOC_ASSET_SUFFIXES = (".png", ".jpg", ".jpeg", ".gif", ".svg", ".webp")

# Every file under the Architecture Atlas's source folder is documentation,
# a new one included: page-flow.json, model.json, the recipes, and the Atlas's
# page, script and style. No platform build (Flutter, iOS, Mac, Windows, the
# prototype) reads anything in this folder. The architecture-atlas job of
# ci-gate.yml has no `if:` and so runs on every pull request: it checks the
# scripts with `node --check`, runs the tooling/architecture tests and builds
# the Atlas from these files; the same job runs build_explorer.py --check. A file outside this folder that nothing above names still runs
# the full matrix.
ATLAS_SOURCE_PREFIX = "docs/architecture/explorer/"


def classify(paths: list[str]) -> dict[str, bool]:
    result = dict.fromkeys(("windows", "mobile", "mac", "prototype", "rules"), False)

    def enable(*names: str) -> None:
        for name in names:
            result[name] = True

    files = [p for p in paths if p]
    if not files:
        enable(*result)
        return result

    for path in files:
        if is_lightweight_path(path):
            if path != "README.md":
                enable("prototype")
        elif path in ("dev/make_preview.py",) or (
                path.startswith("dev/patches/") and path.endswith(".py")):
            # Executable preview code deserves scrutiny, while the
            # prototype job runs syntax checks without expensive Flutter.
            enable("prototype")
        elif path.startswith("seed/") and path.endswith(".json"):
            # Protected scoring/authorization seed files still get JSON
            # verification; novel non-JSON content is unknown/full matrix.
            enable("prototype")
        elif path.startswith("dev/firebase/"):
            enable(*result)
        elif path.startswith("mobile/"):
            # Keep the backend contract tests on client changes too.
            enable("mobile", "mac", "rules")
        elif path in ("firebase/firestore.rules", "firebase/storage.rules") or path.startswith("tooling/firebase/"):
            enable("rules")
        elif path.startswith((".github/workflows/", ".github/actions/",
                             "tooling/ci/", "tooling/policy/")):
            enable(*result)
        elif (path.startswith(("tooling/windows/", "launchers/windows/"))
              or ("/" not in path and path.endswith(".cmd"))):
            enable("windows")
        elif (path.startswith(("tooling/macos/", "launchers/mac/"))
              or ("/" not in path and path.endswith(".command"))):
            enable("mac")
        elif path.startswith("tooling/mcp/"):
            enable("windows", "mac")
        elif path == "tooling/versions.json":
            enable("windows", "mobile", "mac", "rules")
        elif path.startswith("tooling/"):
            enable(*result)
        elif path.startswith((".vscode/", ".codex/")) or path == ".mcp.json":
            enable("windows", "mac")
        elif (path.startswith(("firebase/", "functions/"))
              or path in ("firebase.json", ".firebaserc", "firestore.indexes.json",
                          ".gitignore", ".gitattributes")):
            enable(*result)
        elif path.startswith(".claude/settings") and path.endswith(".json"):
            enable(*result)
        elif (path in ("AGENTS.md", "CLAUDE.md")
              or path.startswith((".github/", ".claude/", ".agents/"))
              or (path.startswith(("docs/", "planning/")) and path.endswith(".md"))
              or (path.startswith("docs/") and path.lower().endswith(DOC_ASSET_SUFFIXES))
              or (path.startswith("docs/design/") and path.lower().endswith(".html"))
              or (path.startswith("docs/knowledge/batch/") and path.endswith(".json"))
              or path.startswith(ATLAS_SOURCE_PREFIX)):
            # Changes to known instructions and documentation get the always-on
            # policy job and human review, not expensive Flutter compilation.
            pass
        else:
            # Per-file evaluation matters: any unknown file in a mixed PR
            # must broaden CI regardless of previously recognized paths.
            enable(*result)
    return result


def plan(paths: list[str], draft: bool, main: bool) -> dict[str, bool]:
    """All job conditions come from this single plan. Unknown input fails wide."""
    scope = classify(paths)
    package = scope["mobile"] and not draft
    return {
        "policy": True,
        "changes": True,
        "architecture-atlas": True,
        "prototype-checks": scope["prototype"],
        "windows-checks": scope["windows"],
        "windows-preview": scope["windows"],
        "flutter": scope["mobile"],
        "mac-checks": scope["mac"] and not draft,
        # Web and unit tests also run on Linux. Keep the Mac duplicate on main,
        # on full sweeps and for non-mobile changes (e.g. the Mac installer).
        "mac-preview": scope["mac"] and not draft and (
            main or not scope["mobile"] or scope["windows"] or any(
                p.startswith(("tooling/macos/", "launchers/mac/")) or p.endswith(".command") for p in paths)),
        "ios-simulator": package,
        "windows-goldens": package,
        "android-restart": package,
        "firebase-rules": scope["rules"],
    }


def docs_only(paths: list[str]) -> bool:
    return bool(paths) and all(p == "README.md" or p.startswith(("docs/", "planning/"))
                               for p in paths) and not any(classify(paths).values())


def push_is_docs(lines: list[str]) -> bool:
    import subprocess

    def git(*args):
        return subprocess.check_output(["git", *args])

    if len(lines) != 1:
        return False
    local, sha, remote, previous = lines[0].split()
    if not ((local == "HEAD" or local.startswith("refs/heads/")) and remote.startswith("refs/heads/")
            and sha == git("rev-parse", "HEAD").decode().strip()):
        return False
    # Include the whole PR, plus the actual update (including renames away from code).
    bases = ["refs/remotes/origin/main..." + sha]
    if previous.strip("0"):
        bases.append(previous + ".." + sha)
    paths = [p for base in bases for p in git(
        "diff", "--name-only", "--no-renames", "-z", base).decode().split("\0") if p]
    return docs_only(paths)


if __name__ == "__main__":
    if sys.argv[1:] == ["--docs-push"]:
        raise SystemExit(0 if push_is_docs(sys.stdin.readlines()) else 1)
    if len(sys.argv) != 4 or sys.argv[2] not in ("true", "false"):
        sys.exit("usage: path_scope.py NUL_PATHS DRAFT EVENT")
    paths = Path(sys.argv[1]).read_bytes().decode().split("\0")
    jobs = plan([p for p in paths if p], sys.argv[2] == "true", sys.argv[3] != "pull_request")
    print("plan=" + json.dumps(jobs, separators=(",", ":")))
