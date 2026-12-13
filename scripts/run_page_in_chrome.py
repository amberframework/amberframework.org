"""Opens one page in headless Chrome in real time and prints what it reports.

Usage: python3 -I scripts/run_page_in_chrome.py CHROME URL TIMEOUT_SECONDS [reduced]

With "reduced", Chrome reports prefers-reduced-motion: reduce.

The page writes its result into <pre id="result"> and ends it with a line
DONE. When the page sets window.wheelRequest = {x, y, deltaY}, this runner
sends a mouse wheel at that point through Chrome's input pipeline
(Input.dispatchMouseEvent), clears the request and sets window.wheelDone, so
the page can check scrolling a reader does, not only scrolling a script does.
Unlike --dump-dom with a virtual time budget, the page runs on the real
clock, so the browser renders frames and delivers intersection, resize and
scroll events by itself. Chrome is driven over --remote-debugging-pipe
(JSON messages ending in NUL on file descriptors 3 and 4), so no library is
needed. One deadline, set before the first request, bounds every read from
Chrome: a browser that stops answering ends the run with the method it was
waiting on. Exits 1 when the result has a FAIL line, has no DONE, or the
deadline passes; scripts/run_page_in_chrome_test.sh covers the last case.
"""
import json
import os
import select
import subprocess
import sys
import tempfile
import time

chrome, url, timeout = sys.argv[1], sys.argv[2], float(sys.argv[3])
reduced = sys.argv[4:5] == ["reduced"]
deadline = time.monotonic() + timeout


class Timeout(Exception):
    pass


def run(profile):
    to_chrome_read, to_chrome_write = os.pipe()
    from_chrome_read, from_chrome_write = os.pipe()

    def wire_pipes():
        os.dup2(to_chrome_read, 3)
        os.dup2(from_chrome_write, 4)

    process = subprocess.Popen(
        [chrome, "--headless", "--no-sandbox", "--disable-gpu", "--no-first-run",
         "--user-data-dir=" + profile, "--disable-web-security", "--disable-site-isolation-trials",
         "--window-size=1600,1000", "--remote-debugging-pipe"]
        + (["--force-prefers-reduced-motion"] if reduced else []) + ["about:blank"],
        pass_fds=(3, 4), preexec_fn=wire_pipes,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    os.close(to_chrome_read)
    os.close(from_chrome_write)
    state = {"pending": b"", "next_id": 0}

    def read_reply(method):
        while b"\0" not in state["pending"]:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                raise Timeout(f"no reply to {method} before the {timeout:g}s deadline")
            ready, _, _ = select.select([from_chrome_read], [], [], remaining)
            if not ready:
                raise Timeout(f"no reply to {method} before the {timeout:g}s deadline")
            chunk = os.read(from_chrome_read, 65536)
            if not chunk:
                raise Timeout(f"Chrome closed the debugging pipe while waiting on {method}")
            state["pending"] += chunk
        raw, state["pending"] = state["pending"].split(b"\0", 1)
        return json.loads(raw)

    def call(method, params=None, session=None):
        state["next_id"] += 1
        message = {"id": state["next_id"], "method": method, "params": params or {}}
        if session:
            message["sessionId"] = session
        _, writable, _ = select.select([], [to_chrome_write], [], max(0.0, deadline - time.monotonic()))
        if not writable:
            raise Timeout(f"could not send {method} before the {timeout:g}s deadline")
        os.write(to_chrome_write, json.dumps(message).encode() + b"\0")
        while True:
            reply = read_reply(method)
            if reply.get("id") == state["next_id"]:
                if "error" in reply:
                    raise Timeout(f"{method} failed: {reply['error']}")
                return reply.get("result", {})

    try:
        target = call("Target.createTarget", {"url": "about:blank"})["targetId"]
        session = call("Target.attachToTarget", {"targetId": target, "flatten": True})["sessionId"]
        call("Page.navigate", {"url": url}, session)
        result = ""
        while time.monotonic() < deadline:
            time.sleep(min(0.25, max(0.0, deadline - time.monotonic())))
            request = call("Runtime.evaluate", {
                "expression": "JSON.stringify(window.wheelRequest || null)",
                "returnByValue": True}, session)["result"].get("value", "null")
            wheel = json.loads(request or "null")
            if wheel:
                call("Runtime.evaluate", {"expression": "window.wheelRequest = null"}, session)
                call("Input.dispatchMouseEvent", {"type": "mouseMoved", "x": wheel["x"], "y": wheel["y"]}, session)
                call("Input.dispatchMouseEvent", {"type": "mouseWheel", "x": wheel["x"], "y": wheel["y"],
                                                  "deltaX": 0, "deltaY": wheel["deltaY"]}, session)
                call("Runtime.evaluate", {"expression": "window.wheelDone = true"}, session)
            result = call("Runtime.evaluate", {
                "expression": "(document.getElementById('result') || {}).textContent || ''",
                "returnByValue": True}, session)["result"].get("value", "")
            if result.splitlines()[-1:] == ["DONE"]:
                break
        return result
    finally:
        process.kill()
        process.wait()
        os.close(to_chrome_write)
        os.close(from_chrome_read)


try:
    with tempfile.TemporaryDirectory() as profile:
        result = run(profile)
except Timeout as problem:
    print(f"FAIL {problem}")
    sys.exit(1)
print(result)
lines = result.splitlines()
sys.exit(0 if lines[-1:] == ["DONE"] and not any(line.startswith("FAIL") for line in lines) else 1)
