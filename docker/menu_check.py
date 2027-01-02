"""Exercise the navbar and inventory comment autocomplete using built assets."""
import json
import subprocess
from urllib.parse import urlsplit
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.request import urlopen

CHECK = b"""
document.addEventListener('securitypolicyviolation', event => {
  if (event.blockedURI === 'inline' && event.effectiveDirective.startsWith('script-src'))
    document.body.dataset.violation = event.disposition;
});
window.addEventListener('load', () => {
  if (location.pathname === '/login') {
    if (!document.querySelector('form input[type=password]')) return;
    const probe = document.createElement('script');
    probe.textContent = "document.body.dataset.probe = 'executed'";
    document.body.appendChild(probe);
    return;
  }
  if (location.pathname === '/catalog') {
    const field = document.querySelector('#app input[placeholder][autofocus], #app input[title*="Baustein"]');
    if (!field) return;
    const fetch = window.fetch.bind(window);
    window.fetch = async (url, options) => {
      const response = await fetch(url, options);
      if (new URL(url, location.href).searchParams.get('searchtext') === 'TEST-1' && response.ok)
        document.body.dataset.search = 'passed';
      return response;
    };
    field.value = 'TEST-1';
    field.dispatchEvent(new Event('input', { bubbles: true }));
  }
  if (location.pathname === '/article') {
    const field = document.querySelector('#mycomment');
    const result = document.body.dataset;
    result.suggestion = 'initialization';
    if (!field || !window.jQuery?.fn.autocomplete) return;
    const input = window.jQuery(field);
    if (!input.autocomplete('instance')) return;
    result.suggestion = 'search';
    field.focus();
    field.value = 'private';
    field.dispatchEvent(new Event('input', { bubbles: true }));
    setTimeout(() => {
      const menu = input.autocomplete('widget')[0];
      const items = menu.querySelectorAll('.ui-menu-item');
      if (!menu.getClientRects().length || items.length !== 1 ||
          items[0].textContent.trim() !== 'owner-private') return;
      result.suggestion = 'selection';
      items[0].click();
      if (field.value === 'owner-private' && !menu.getClientRects().length)
        result.suggestion = 'passed';
    }, 750);
    return;
  }
  if (location.pathname === '/list') {
    const result = document.body.dataset;
    if (sessionStorage.getItem('reset')) {
      if (localStorage.getItem('dt-probe') === null) result.reset = 'passed';
      const back = document.querySelector('[data-history-back]');
      Object.defineProperty(history, 'length', { value: 3 });
      history.back = () => { result.back = 'passed'; };
      back?.click();
    } else {
      sessionStorage.setItem('reset', 'clicked');
      localStorage.setItem('dt-probe', 'stored');
      document.querySelector('[data-reset-tables]')?.click();
      return;
    }
  }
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
"""
pages = {"/" + name: Path("storage/menu-" + name + ".html").read_bytes()
         for name in ("new", "list", "catalog", "article", "login")}
policies = {path: json.loads(Path("storage/menu-" + path[1:] + ".json").read_text()) for path in pages}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path in pages:
            body = pages[self.path].replace(b"</body>", b'<script src="/check.js"></script></body>')
            mime = "text/html; charset=utf-8"
        elif self.path == "/check.js":
            body, mime = CHECK, "application/javascript"
        elif urlsplit(self.path).path in ("/", "/parts", "/categories"):
            target = "/categories.json" if urlsplit(self.path).path == "/categories" else "/parts.json"
            with urlopen("http://127.0.0.1:3080" + target + "?" + urlsplit(self.path).query, timeout=10) as data:
                body, mime = data.read(), "application/json"
        elif self.path.startswith("/assets/"):
            with urlopen("http://127.0.0.1:3080" + self.path, timeout=10) as asset:
                body, mime = asset.read(), asset.headers["Content-Type"]
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", mime)
        for key, value in policies.get(self.path, {}).items():
            self.send_header(key, value)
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
                "--user-data-dir=" + profile, "--dump-dom", "--virtual-time-budget=1500",
                "http://127.0.0.1:" + str(server.server_port) + path
            ], timeout=45)
            if path == "/login":
                enforce = "content-security-policy" in policies[path]
                disposition = "enforce" if enforce else "report"
                if (f'data-violation="{disposition}"'.encode() not in dom or
                        (b'data-probe="executed"' in dom) == enforce):
                    raise RuntimeError("Login CSP probe failed in " + disposition)
                print("Login CSP probe OK", disposition)
                continue
            if path == "/catalog" and b'data-search="passed"' not in dom:
                raise RuntimeError("Catalog search failed")
            if path == "/list":
                for name in ("reset", "back"):
                    if f'data-{name}="passed"'.encode() not in dom:
                        raise RuntimeError(f"Menu entry failed: {name}")
                print("Table reset and back link OK")
            if path == "/article":
                if b'data-suggestion="passed"' not in dom:
                    stage = next((s for s in ("initialization", "search", "selection")
                                  if f'data-suggestion="{s}"'.encode() in dom), "page load")
                    raise RuntimeError("Inventory autocomplete failed during " + stage)
                print("Inventory autocomplete and private suggestion selection OK")
                continue
            if b'data-menu-check="passed"' not in dom:
                raise RuntimeError("Menu toggle failed on " + path)
            print("Navbar open/close/reopen OK", path)
    server.shutdown()
