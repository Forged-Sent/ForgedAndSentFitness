from http.server import ThreadingHTTPServer
from pathlib import Path
import sys
import tempfile
from threading import Thread
import unittest
from unittest.mock import Mock, patch
from urllib.error import HTTPError
from urllib.request import urlopen

sys.path.insert(0, str(Path(__file__).resolve().parent))
import serve


class ServeTests(unittest.TestCase):
    def test_external_path_syntax_is_rejected_before_any_filesystem_probe(self):
        # No network filesystem is contacted, even if the regression returns.
        with patch.object(Path, "stat", side_effect=AssertionError("unexpected stat")), \
                patch.object(Path, "resolve", side_effect=AssertionError("unexpected resolve")):
            for path in ("//host/share/x", "%2F%2Fhost%2Fshare/x", "/absolute", "C:/secret", "C:secret",
                         "page:stream", "page%3Astream", "a//b", "a//", "a%5Cb", "../secret", "./page"):
                with self.subTest(path=path):
                    handler = Mock(path=serve.PREFIX + path)
                    serve.Handler.do_GET(handler)
                    handler.send_error.assert_called_once_with(404)

    def test_real_server_only_serves_generated_files(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(serve, "ROOT", Path(folder) / "site"):
            root = Path(folder) / "site"
            root.mkdir()
            # These files must exist: otherwise traversal returning 404 proves
            # nothing about confinement to the generated site.
            for name in ("secret", "secret.html"):
                (Path(folder) / name).write_text("outside secret", encoding="utf-8")
            for parent in (Path(folder), root):
                (parent / ".git").mkdir()
                (parent / ".git/config").write_text("private config", encoding="utf-8")
            (root / "index.html").write_text("home", encoding="utf-8")
            (root / "page.html").write_text("page", encoding="utf-8")
            (root / ".secret").write_text("secret", encoding="utf-8")
            server = ThreadingHTTPServer(("127.0.0.1", 0), serve.Handler)
            thread = Thread(target=server.serve_forever, daemon=True)
            thread.start()
            base = f"http://127.0.0.1:{server.server_port}"
            try:
                with urlopen(base + serve.PREFIX, timeout=5) as response:
                    self.assertEqual(response.read(), b"home")
                with urlopen(base + serve.PREFIX + "page", timeout=5) as response:
                    self.assertEqual(response.read(), b"page")
                denied = ("%2e%2e/secret", "../secret.html", "%2e%2e%2fsecret", "%2e%2e%5csecret",
                          ".git/config", "%2egit%2fconfig", "../.git/config", ".secret", "missing/")
                # Native absolute paths are rejected before filesystem access.
                absolute_escape = serve.PREFIX + (Path(folder) / "secret").as_posix()
                for path in ("/.git/config", absolute_escape, *(serve.PREFIX + p for p in denied)):
                    with self.subTest(path=path):
                        with self.assertRaises(HTTPError) as error:
                            with urlopen(base + path, timeout=5):
                                pass
                        self.assertEqual(error.exception.code, 404)
            finally:
                server.shutdown()
                server.server_close()
                thread.join(timeout=5)


if __name__ == "__main__":
    unittest.main()
