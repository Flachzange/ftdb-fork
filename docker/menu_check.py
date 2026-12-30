"""Click the navbar in the rendered CI pages using the published build assets."""
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.request import urlopen

CHECK = b"""
<script>
window.addEventListener('load', () => {
  const button = document.querySelector('#header .dropdown-toggle');
  const menu = button.parentElement.querySelector('.dropdown-menu');
  for (const open of [true, false, true]) {
    button.click();
    if (button.getAttribute('aria-expanded') !== String(open) ||
        menu.classList.contains('show') !== open ||
        (menu.getClientRects().length > 0) !== open) return;
  }
  document.body.dataset.menuCheck = 'passed';
});
</script>
"""
pages = {"/" + name: Path("storage/menu-" + name + ".html").read_bytes()
         for name in ("new", "list", "catalog")}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path in pages:
            body = pages[self.path].replace(b"</body>", CHECK + b"</body>")
            mime = "text/html; charset=utf-8"
        elif self.path.startswith("/assets/"):
            with urlopen("http://127.0.0.1:3080" + self.path, timeout=10) as asset:
                body, mime = asset.read(), asset.headers["Content-Type"]
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    for path in pages:
        with TemporaryDirectory() as profile:
            dom = subprocess.check_output([
                "google-chrome", "--headless", "--disable-gpu", "--window-size=1600,1000",
                "--user-data-dir=" + profile, "--dump-dom",
                "http://127.0.0.1:" + str(server.server_port) + path
            ], timeout=45)
            if b'data-menu-check="passed"' not in dom:
                raise RuntimeError("Menu toggle failed on " + path)
            print("Navbar open/close/reopen OK", path)
    server.shutdown()
