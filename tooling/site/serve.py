#!/usr/bin/env python3
"""Serve only the generated site on loopback, including its GitHub Pages prefix."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import mimetypes
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2] / "build/docs-site/public"
PREFIX = "/ForgedAndSentFitness/"


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = unquote(urlsplit(self.path).path)
        if path in {"/", PREFIX.rstrip("/")}:
            self.send_response(302)
            self.send_header("Location", PREFIX)
            self.end_headers()
            return
        if not path.startswith(PREFIX):
            self.send_error(404)
            return
        relative = path[len(PREFIX):]
        # Reject absolute/UNC, drive and traversal syntax before any filesystem
        # access: even stat/resolve on an external Windows path can use SMB.
        if relative and ("\\" in relative or ":" in relative or relative.startswith("/")
                         or any(not part or part.startswith(".") for part in relative.removesuffix("/").split("/"))):
            self.send_error(404)
            return
        target = ROOT / relative
        choices = [target, Path(str(target) + ".html"), target / "index.html"]
        root = ROOT.resolve()
        file = next((p for p in choices if p.resolve().is_relative_to(root)
                     and p.is_file() and not p.is_symlink()), None)
        if file is None:
            self.send_error(404)
            return
        data = file.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", mimetypes.guess_type(file)[0] or "application/octet-stream")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


if __name__ == "__main__":
    print("Preview: http://127.0.0.1:43118" + PREFIX, flush=True)
    ThreadingHTTPServer(("127.0.0.1", 43118), Handler).serve_forever()
