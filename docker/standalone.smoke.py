"""Exercise the local Compose stack on a fresh CI runner."""
import json
import re
from urllib.request import urlopen


def get(path):
    with urlopen("http://127.0.0.1:3080" + path, timeout=15) as response:
        if response.status != 200:
            raise RuntimeError(f"{path}: HTTP {response.status}")
        return response.read()


get("/up")
html = get("/").decode()
for name in ("application.js", "application.css", "parts_vue.js"):
    stem, suffix = name.split(".")
    match = re.search(rf'["\'](/assets/{stem}[-.][^"\']*\.{suffix})["\']', html)
    if not match or not get(match[1]):
        raise RuntimeError(f"Missing asset: {name}")
data = json.loads(get("/parts.json?size=5&page=1"))
if [row["current_number"] for row in data["content"]] != ["DEMO-1"]:
    raise RuntimeError("Expected exactly one demo article")
print("OK: Rails, frontend assets, PostgreSQL and demo article")
