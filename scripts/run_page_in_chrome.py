"""Opens one page in headless Chrome in real time and prints what it reports.

Usage: python3 -I scripts/run_page_in_chrome.py CHROME URL TIMEOUT_SECONDS [reduced]

With "reduced", Chrome reports prefers-reduced-motion: reduce.

The page writes its result into <pre id="result"> and ends it with a line
DONE. Unlike --dump-dom with a virtual time budget, the page runs on the real
clock, so the browser renders frames and delivers intersection, resize and
scroll events by itself. Chrome is driven over --remote-debugging-pipe
(newline-free JSON messages ending in NUL on file descriptors 3 and 4), so no
library is needed. Exits 1 when the result has a FAIL line or no DONE.
"""
import json
import os
import subprocess
import sys
import tempfile
import time

chrome, url, timeout = sys.argv[1], sys.argv[2], float(sys.argv[3])
reduced = sys.argv[4:5] == ["reduced"]
to_chrome_read, to_chrome_write = os.pipe()
from_chrome_read, from_chrome_write = os.pipe()


def wire_pipes():
    os.dup2(to_chrome_read, 3)
    os.dup2(from_chrome_write, 4)


profile = tempfile.mkdtemp()
process = subprocess.Popen(
    [chrome, "--headless", "--no-sandbox", "--disable-gpu", "--no-first-run",
     "--user-data-dir=" + profile, "--disable-web-security", "--disable-site-isolation-trials",
     "--window-size=1600,1000", "--remote-debugging-pipe"]
    + (["--force-prefers-reduced-motion"] if reduced else []) + ["about:blank"],
    pass_fds=(3, 4), preexec_fn=wire_pipes,
    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
os.close(to_chrome_read)
os.close(from_chrome_write)
reader = os.fdopen(from_chrome_read, "rb", buffering=0)
pending = b""
next_id = 0


def call(method, params=None, session=None):
    global next_id, pending
    next_id += 1
    message = {"id": next_id, "method": method, "params": params or {}}
    if session:
        message["sessionId"] = session
    os.write(to_chrome_write, json.dumps(message).encode() + b"\0")
    while True:
        while b"\0" not in pending:
            chunk = reader.read(65536)
            if not chunk:
                raise SystemExit("Chrome closed the debugging pipe")
            pending += chunk
        raw, pending = pending.split(b"\0", 1)
        reply = json.loads(raw)
        if reply.get("id") == next_id:
            if "error" in reply:
                raise SystemExit(f"{method} failed: {reply['error']}")
            return reply.get("result", {})


status = 1
try:
    target = call("Target.createTarget", {"url": "about:blank"})["targetId"]
    session = call("Target.attachToTarget", {"targetId": target, "flatten": True})["sessionId"]
    call("Page.navigate", {"url": url}, session)
    deadline = time.monotonic() + timeout
    result = ""
    while time.monotonic() < deadline:
        time.sleep(1)
        value = call("Runtime.evaluate", {
            "expression": "(document.getElementById('result') || {}).textContent || ''",
            "returnByValue": True}, session)["result"].get("value", "")
        result = value
        if result.splitlines()[-1:] == ["DONE"]:
            break
    print(result)
    lines = result.splitlines()
    status = 0 if lines[-1:] == ["DONE"] and not any(line.startswith("FAIL") for line in lines) else 1
finally:
    process.kill()
    process.wait()
sys.exit(status)
