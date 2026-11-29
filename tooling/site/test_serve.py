from http.server import ThreadingHTTPServer
from pathlib import Path
import sys
import tempfile
from threading import Thread
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import urlopen

sys.path.insert(0, str(Path(__file__).resolve().parent))
import serve


class ServeTests(unittest.TestCase):
    def test_real_server_only_serves_generated_files(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(serve, "ROOT", Path(folder)):
            root = Path(folder)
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
                for path in ("/.git/config", serve.PREFIX + "%2e%2e/secret", serve.PREFIX + ".secret", serve.PREFIX + "missing/"):
                    with self.subTest(path=path), self.assertRaises(HTTPError) as error:
                        urlopen(base + path, timeout=5)
                    self.assertEqual(error.exception.code, 404)
            finally:
                server.shutdown()
                server.server_close()
                thread.join(timeout=5)


if __name__ == "__main__":
    unittest.main()
