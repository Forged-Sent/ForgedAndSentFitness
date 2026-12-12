"""Regression tests for a complete, offline and safe Architecture Atlas."""
import tempfile
import unittest
from pathlib import Path

from build_explorer import build_catalog, copy_assets, produce_data_js, symbols_for, dependencies

import struct
import zlib


def chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


# A whole PNG: one red pixel. Every chunk carries its checksum; IHDR first, IEND last.
PNG = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(b"\x00\xff\x00\x00")) + chunk(b"IEND", b""))


class ExplorerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        (self.root/"mobile/lib/src").mkdir(parents=True)
        (self.root/"docs").mkdir()
        (self.root/"versions").mkdir()
        (self.root/"mobile/lib/main.dart").write_text(
            "import 'src/widget.dart';\nFuture<void> main() async {}\n", encoding="utf-8")
        (self.root/"mobile/lib/src/widget.dart").write_text(
            "class Home {\n  Widget build() => Container();\n}\n", encoding="utf-8")
        (self.root/"docs/readme.md").write_text(
            "# Guide\n[Flutter](../mobile/lib/main.dart)\n", encoding="utf-8")
        (self.root/"versions/app-v1.html").write_text(
            "<div>" + "z"*180001 + "</div>", encoding="utf-8")
        self.paths = ["mobile/lib/main.dart","mobile/lib/src/widget.dart","docs/readme.md","versions/app-v1.html"]
        self.model = {"systems":[{"stage":"current","id":"client","purpose":"Tiny app",
                                   "files":["mobile/lib/main.dart"]}],
                      "symbolNotes":{"mobile/lib/main.dart::main":"Initializes this test app."}}

    def tearDown(self):
        self.tmp.cleanup()

    def test_all_tracked_paths_and_reverse_dependency(self):
        doc = build_catalog(self.root,self.paths,self.model,"abc123")
        self.assertEqual(doc["stats"]["files"],4)
        files={f["path"]:f for f in doc["files"]}
        self.assertEqual(files["mobile/lib/main.dart"]["deps"][0]["target"],
                         "mobile/lib/src/widget.dart")
        self.assertIn("mobile/lib/main.dart",files["mobile/lib/src/widget.dart"]["usedBy"])
        self.assertEqual(files["mobile/lib/main.dart"]["symbols"][0]["description"],
                         "Initializes this test app.")
        self.assertTrue(files["versions/app-v1.html"]["largeOrBinary"])
        self.assertEqual(files["versions/app-v1.html"]["symbols"],[])
        self.assertEqual(doc["stats"]["archived"],1)

    def test_active_large_html_source_is_indexed_but_bounded(self):
        active = self.root / "index.html"
        active.write_text("<script>\n" + "function activeFeature() {}\n" +
                          ("x" * 200) * 1100 + "\n</script>", encoding="utf-8")
        doc = build_catalog(self.root, self.paths + ["index.html"], self.model, "abc123")
        file = next(f for f in doc["files"] if f["path"] == "index.html")
        self.assertFalse(file["largeOrBinary"])
        self.assertIn("activeFeature", [s["name"] for s in file["symbols"]])
        self.assertLessEqual(len(file["symbols"]), 150)

    def test_symbol_overflow_is_reported(self):
        active = self.root / "index.html"
        active.write_text("\n".join("function feature%d() {}" % i
                       for i in range(180)), encoding="utf-8")
        doc = build_catalog(self.root, self.paths + ["index.html"], self.model, "abc123")
        file = next(f for f in doc["files"] if f["path"] == "index.html")
        self.assertEqual(len(file["symbols"]), 150)
        self.assertEqual(file["symbolCount"], 180)
        self.assertTrue(file["symbolOverflow"])

    def test_invalid_model_owned_file_is_rejected(self):
        self.model["systems"][0]["files"]=["mobile/lib/never-existed.dart"]
        with self.assertRaisesRegex(ValueError,"absent file"):
            build_catalog(self.root,self.paths,self.model,"abc123")

    def test_safe_embedded_data_encoding(self):
        data={"label":"</script><script>alert('x')</script>","files":[]}
        script=produce_data_js(data)
        self.assertNotIn("</script>",script)
        self.assertIn("\\u003c",script)
        self.assertIn("window.FS_ATLAS_DATA",script)

    def test_python_classes_functions_and_docstrings(self):
        lines=["class Repo:","    '''Repository interface.'''",
               "    def load(self):","        '''Load data.'''","        pass",
               "def run():","    pass"]
        results=symbols_for("tooling/x.py",lines,{})
        self.assertIn("Repo.load",[x["name"] for x in results])
        self.assertIn("run",[x["name"] for x in results])
        self.assertEqual(next(x for x in results if x["name"]=="Repo")["description"],
                         "Repository interface.")

    def test_explicit_import_is_not_mislabeled_dynamic_call(self):
        edges,_=dependencies("mobile/lib/main.dart",
            ["import 'src/widget.dart';","final result=dispatchViaReflection();"],
            set(self.paths),{})
        self.assertEqual(len(edges),1)
        self.assertEqual(edges[0]["kind"],"import")
        self.assertEqual(edges[0]["confidence"],"explicit")


    def test_only_the_pictures_the_page_flow_names_are_copied_beside_the_atlas(self):
        picture, golden = "docs/design/reference/s1-today/v254-today-dark.png", "mobile/test/app/goldens/shell_dark.png"
        for path in (picture, golden, "docs/design/reference/s1-today/README.md"):
            (self.root/path).parent.mkdir(parents=True, exist_ok=True)
            (self.root/path).write_bytes(PNG)
        out = self.root/"build"
        (out/"assets/left-over").mkdir(parents=True)
        copy_assets(self.root, out, [picture, golden], {picture, golden})
        copied = sorted(p.relative_to(out/"assets").as_posix() for p in (out/"assets").rglob("*") if p.is_file())
        self.assertEqual(copied, [picture, golden])
        copy_assets(self.root, out, [], set())
        self.assertFalse((out/"assets").exists())

    def test_a_file_that_is_not_a_tracked_picture_is_never_copied(self):
        (self.root/"docs/design/reference/a").mkdir(parents=True)
        (self.root/"docs/design/reference/a/b.png").write_bytes(b"png")
        refused = [
            ("mobile/lib/main.dart", {"mobile/lib/main.dart"}),                      # not a picture
            ("docs/readme.md", {"docs/readme.md"}),                                  # not in a picture folder
            ("docs/design/reference/a/b.png", set()),                                # there, and not tracked
            ("docs/design/reference/../../mobile/lib/main.png", {"mobile/lib/main.png"}),
            ("/etc/passwd.png", {"/etc/passwd.png"}),
        ]
        for path, known in refused:
            with self.subTest(path=path), self.assertRaisesRegex(ValueError, "Not a tracked picture"):
                copy_assets(self.root, self.root/"build", [path], known)

    def test_a_picture_that_is_a_symbolic_link_is_never_copied(self):
        # Copying follows links: a tracked .png that is a link could carry any file into the Atlas.
        outside = tempfile.TemporaryDirectory()
        self.addCleanup(outside.cleanup)
        secret = Path(outside.name)/"secret.txt"
        secret.write_text("not for the Atlas", encoding="utf-8")
        (Path(outside.name)/"folder").mkdir()
        (Path(outside.name)/"folder/b.png").write_bytes(b"png")
        (self.root/"docs/design/reference/a").mkdir(parents=True)
        (self.root/"docs/design/reference/a/real.png").write_bytes(b"png")
        links = [("docs/design/reference/a/out.png", secret, False),                          # a file outside
                 ("docs/design/reference/a/in.png", self.root/"docs/design/reference/a/real.png", False),  # a link, even inside
                 ("docs/design/reference/linked", Path(outside.name)/"folder", True)]          # a linked folder
        try:
            for name, to, folder in links:
                (self.root/name).symlink_to(to, target_is_directory=folder)
        except OSError:
            self.skipTest("this machine does not let the test make symbolic links")
        for path in ("docs/design/reference/a/out.png", "docs/design/reference/a/in.png", "docs/design/reference/linked/b.png"):
            with self.subTest(path=path), self.assertRaisesRegex(ValueError, "Not a tracked picture"):
                copy_assets(self.root, self.root/"build", [path], {path})
            self.assertFalse((self.root/"build/assets"/path).exists())

    def test_a_tracked_file_named_png_that_is_not_a_png_is_refused(self):
        (self.root/"docs/design/reference/a").mkdir(parents=True)
        lookalike = PNG[:33] + b"anything at all after a real header"
        no_image = PNG[:33] + chunk(b"IEND", b"")
        long_end = PNG[:-12] + chunk(b"IEND", b"more")
        bad_sum = PNG[:-1] + bytes([PNG[-1] ^ 1])
        for name, content in (("text.png", b"not a picture"), ("short.png", PNG[:5]),
                              ("jpeg.png", b"\xff\xd8\xff\xe0" + b"0" * 20), ("lookalike.png", lookalike),
                              ("cut.png", PNG[:-12]), ("checksum.png", bad_sum), ("trailing.png", PNG + b"x"),
                              ("no-image.png", no_image), ("long-end.png", long_end)):
            path = "docs/design/reference/a/" + name
            (self.root/path).write_bytes(content)
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "not a PNG"):
                copy_assets(self.root, self.root/"build", [path], {path})
            self.assertFalse((self.root/"build/assets"/path).exists())

    def test_a_tracked_picture_that_is_gone_is_refused_not_copied(self):
        with self.assertRaisesRegex(ValueError, "not a file in the repository"):
            copy_assets(self.root, self.root/"build", ["docs/design/reference/a/gone.png"], {"docs/design/reference/a/gone.png"})

    def test_browser_code_does_not_iterate_query_selector_single_element(self):
        src = (Path(__file__).resolve().parents[2] /
               "docs/architecture/explorer/site.js").read_text(encoding="utf-8")
        self.assertNotRegex(src, r"(?<!\$)\$\([^)]*\)\.forEach\s*\(")


if __name__=="__main__":
    unittest.main()
