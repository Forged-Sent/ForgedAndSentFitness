import copy
from contextlib import ExitStack, redirect_stdout
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build
from test_proposals import pull


class BuildTests(unittest.TestCase):
    def exercise_build(self, fault, root):
        (root / "docs").mkdir()
        (root / "docs/HOME.md").write_text("# Home\n![[LIVE]]\n", encoding="utf-8")
        snapshot = root / "snapshot.json"
        snapshot.write_text(json.dumps({"generated_at": "test", "pull_requests": [pull(100), pull(101)]}), encoding="utf-8")
        renders = []

        def atlas(work):
            (work / "atlas").mkdir()
            (work / "atlas/Architecture-Atlas.html").write_text("<html><head></head><body>Atlas</body></html>", encoding="utf-8")
            picture = work / "atlas/assets/docs/design/reference/s1-today/v254-today-dark.png"
            picture.parent.mkdir(parents=True)
            picture.write_bytes(b"png")

        def renderer(quartz, content, output):
            renders.append(sorted(p.relative_to(content).as_posix() for p in content.rglob("*.md")))
            index = {}
            for path in renders[-1]:
                slug = path.removesuffix(".md")
                body = "<h1>Safe page</h1>"
                if path == "proposed/pr-100/new.md" and fault not in {"proposed-index", "decisions-index"}:
                    body = '<span action="javascript:x">Unsafe</span>' if fault != "link" else '<a href="../../#missing">Bad</a>'
                if fault in {"proposed-index", "decisions-index"} and path == fault.replace("-", "/") + ".md" and "proposed/pr-100/new.md" in renders[-1]:
                    body = '<a href="../proposed/pr-100/missing%26name">Bad proposal filename</a>'
                if fault == "main-link" and path == "index.md":
                    body = '<a href="missing">Bad main link</a>'
                page = output / (slug + ".html")
                page.parent.mkdir(parents=True, exist_ok=True)
                page.write_text("<html><head></head><body><article>" + body + "</article></body></html>", encoding="utf-8")
                title = "Safe"
                if slug.startswith("proposed/pr-"):
                    number = slug.split("/")[1][3:]
                    title = f"Proposed PR #{number}: Safe"
                if fault == "main-security" and path == "index.md":
                    title = "<unsafe>"
                if fault == "second-pass" and len(renders) == 2 and path == "proposed/pr-101/new.md":
                    title = "<unsafe>"
                index[slug] = {"title": title, "tags": []}
            (output / "static").mkdir()
            (output / "static/contentIndex.json").write_text(json.dumps(index), encoding="utf-8")

        with ExitStack() as stack:
            for name, value in (("ROOT", root), ("configure_quartz", lambda _: None),
                                ("verify_quartz", lambda *_: None), ("build_atlas", atlas), ("quartz_build", renderer)):
                stack.enter_context(patch.object(build, name, value))
            stack.enter_context(patch.object(build.subprocess, "check_output", return_value=build.QUARTZ_SHA))
            stack.enter_context(redirect_stdout(io.StringIO()))
            result = build.build(root / "quartz", snapshot)
        return result, renders

    def test_full_build_retries_with_whole_pr_removed_for_links_and_security(self):
        for fault in ("link", "security", "proposed-index", "decisions-index"):
            with self.subTest(fault=fault), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                result, renders = self.exercise_build(fault, root)
                self.assertEqual(len(renders), 2)
                self.assertIn("proposed/pr-100/new.md", renders[0])
                self.assertNotIn("proposed/pr-100/new.md", renders[1])
                self.assertIn("proposed/pr-101/new.md", renders[1])
                self.assertEqual(set(result["proposal_errors"]), {"100"})
                self.assertEqual(result["broken_internal_links"], [])
                self.assertEqual(result["security_errors"], [])
                self.assertTrue((root / "build/docs-site/public/index.html").exists())
                self.assertFalse((root / "build/docs-site/public/proposed/pr-100").exists())
                # The Atlas's pictures are published beside its page, on the last render too.
                self.assertEqual(result["atlas_pictures"], 1)
                self.assertEqual((root / "build/docs-site/public/atlas/assets/docs/design/reference/s1-today/v254-today-dark.png").read_bytes(), b"png")
                self.assertIn("Preview unavailable", (root / "build/docs-site/content/knowledge/LIVE.md").read_text(encoding="utf-8"))

    def test_newly_discovered_pr_failures_are_isolated_on_later_passes(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            result, renders = self.exercise_build("second-pass", root)
            self.assertEqual(len(renders), 3)
            self.assertEqual(set(result["proposal_errors"]), {"100", "101"})
            self.assertEqual(result["broken_internal_links"], [])
            self.assertEqual(result["security_errors"], [])
            self.assertTrue((root / "build/docs-site/public/index.html").is_file())
            index = (root / "build/docs-site/public/static/contentIndex.json").read_text(encoding="utf-8")
            self.assertNotIn("proposed/pr-", index)

    def test_main_failures_still_fail_with_a_report(self):
        for fault in ("main-link", "main-security"):
            with self.subTest(fault=fault), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                with self.assertRaisesRegex(ValueError, "Rendered output validation failed"):
                    self.exercise_build(fault, root)
                report = json.loads((root / "build/docs-site/report.json").read_text(encoding="utf-8"))
                self.assertTrue(report["broken_internal_links"] or report["security_errors"])

    def test_only_pictures_are_published_beside_the_atlas(self):
        with tempfile.TemporaryDirectory() as folder:
            atlas, published = Path(folder) / "atlas", Path(folder) / "public/atlas"
            self.assertEqual(build.publish_atlas_pictures(atlas, published), 0)
            for name in ("docs/design/reference/a/one.png", "mobile/test/app/goldens/two.png"):
                (atlas / "assets" / name).parent.mkdir(parents=True)
                (atlas / "assets" / name).write_bytes(b"png")
            self.assertEqual(build.publish_atlas_pictures(atlas, published), 2)
            self.assertEqual(sorted(p.relative_to(published).as_posix() for p in published.rglob("*.png")),
                             ["assets/docs/design/reference/a/one.png", "assets/mobile/test/app/goldens/two.png"])
            (atlas / "assets/docs/notes.html").write_text("<script>alert(1)</script>", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Not a picture the Atlas may publish: docs/notes.html"):
                build.publish_atlas_pictures(atlas, published)

    def test_atlas_filter_removes_excluded_documents_and_dependencies(self):
        visible, hidden = "docs/HOME.md", "docs/knowledge/archive/old.md"
        source = {"documents": [{"path": p} for p in (visible, hidden)], "stats": {"files": 2},
                  "files": [{"path": visible, "symbols": ["one"], "deps": [{"target": hidden}, {"target": "tooling/site/build.py"}], "usedBy": [hidden]},
                            {"path": hidden, "symbols": [], "deps": [], "usedBy": []}]}
        original = copy.deepcopy(source)
        result = build.filter_atlas_catalog(source)
        self.assertEqual(source, original)
        self.assertEqual(result["documents"], [{"path": visible}])
        self.assertEqual(result["stats"], {"files": 1, "documents": 1, "symbols": 1, "links": 1})
        self.assertEqual(result["files"][0]["usedBy"], [])
        self.assertEqual(result["files"][0]["deps"], [{"target": "tooling/site/build.py"}])

    def test_quartz_dependency_overlay_does_not_replace_quartz_type_dependencies(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            config = root / "tooling/site"
            config.mkdir(parents=True)
            for name in ("quartz.config.ts", "quartz.layout.ts", "Navigation.tsx", "Proposed.tsx", "Titles.ts", "proposed.test.mjs", "package.json", "package-lock.json"):
                (config / name).write_text("fixture", encoding="utf-8")
            quartz = root / "quartz"
            for path, value in (("site/node_modules/rehype-sanitize/package.json", "sanitizer"),
                                ("site/node_modules/@types/hast/index.d.ts", "sanitizer types"),
                                ("node_modules/@types/hast/index.d.ts", "Quartz types")):
                file = quartz / path
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_text(value, encoding="utf-8")
            with patch.object(build, "ROOT", root), patch.object(build, "run") as run, patch.object(build.shutil, "which", return_value="npm"):
                build.configure_quartz(quartz)
            self.assertEqual((quartz / "node_modules/@types/hast/index.d.ts").read_text(encoding="utf-8"), "Quartz types")
            self.assertEqual((quartz / "node_modules/rehype-sanitize/node_modules/@types/hast/index.d.ts").read_text(encoding="utf-8"), "sanitizer types")
            self.assertTrue(any("--ignore-scripts" in call.args[0] for call in run.call_args_list))


if __name__ == "__main__":
    unittest.main()
