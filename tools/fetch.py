"""Downloads the pinned data-pipeline inputs into .cache/inputs and checks their hashes.

Usage: python3 -I tools/fetch.py [--refresh]

Every input is listed in tools/inputs.json (DB2 tables per build, files per pinned GitHub
commit). tools/inputs.lock.json records each file's sha256; a download whose hash differs
from the lock fails, unless --refresh is given, which re-pins the lock. Files already in the
cache with the right hash are not downloaded again.
"""

import hashlib
import json
import sys
import time
import urllib.request
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
CACHE = ROOT / ".cache" / "inputs"
INPUTS = TOOLS / "inputs.json"
LOCK = TOOLS / "inputs.lock.json"
USER_AGENT = "TimmyUI-data-pipeline (+https://github.com/)"


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def planned_files(inputs):
    """Yields (key, url, cache path) for every pinned input."""
    wago = inputs["wago"]
    for flavor, spec in sorted(wago["builds"].items()):
        for table in spec["tables"]:
            url = wago["url"].format(table=table, build=spec["build"])
            key = f"wago/{flavor}/{table}.csv"
            yield key, url, CACHE / "wago" / flavor / f"{table}.csv"
    for name, spec in sorted(inputs["github"].items()):
        for path in spec["files"]:
            url = f"https://raw.githubusercontent.com/{spec['repo']}/{spec['commit']}/{path}"
            key = f"github/{name}/{path}"
            yield key, url, CACHE / "github" / name / path


def download(url, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    last_error = None
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                data = response.read()
            temporary = destination.with_suffix(destination.suffix + ".part")
            temporary.write_bytes(data)
            temporary.replace(destination)
            return
        except OSError as error:  # urllib.error.URLError is an OSError
            last_error = error
            time.sleep(2 * (attempt + 1))
    raise RuntimeError(f"download failed: {url}: {last_error}")


def fetch(refresh=False, log=print):
    inputs = json.loads(INPUTS.read_text(encoding="utf-8"))
    lock = json.loads(LOCK.read_text(encoding="utf-8")) if LOCK.exists() else {}
    new_lock = {}
    failures = []
    for key, url, path in planned_files(inputs):
        expected = lock.get(key, {}).get("sha256")
        if path.exists() and expected and sha256(path) == expected and lock[key].get("url") == url:
            new_lock[key] = lock[key]
            continue
        log(f"downloading {key}")
        download(url, path)
        actual = sha256(path)
        if expected and actual != expected and lock[key].get("url") == url and not refresh:
            failures.append(f"{key}: sha256 {actual} differs from the lock {expected}")
        new_lock[key] = {"url": url, "sha256": actual, "bytes": path.stat().st_size}
    if failures:
        for failure in failures:
            log("error: " + failure)
        raise SystemExit("inputs changed upstream; rerun with --refresh to re-pin them")
    if new_lock != lock:
        LOCK.write_text(json.dumps(new_lock, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        log(f"wrote {LOCK.name}")
    return new_lock


def cache_path(key):
    """The cache path of an input key such as "wago/forever/ItemSparse.csv"."""
    return CACHE / key


if __name__ == "__main__":
    fetch(refresh="--refresh" in sys.argv[1:])
