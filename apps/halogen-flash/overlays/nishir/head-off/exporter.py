#!/usr/bin/env python3
# halogen-head-off exporter: per-hour mean head-off fraction of serve_api mtp
# tokens. Streams pod logs per pod NAME via the k8s API, never the collapsed
# statefulset filter. Buckets by UTC (day, hour). Seed rows from the mounted
# seed.txt stay authoritative unless live log data covers the full hour.
# Stdlib only.

import json
import os
import re
import ssl
import threading
import time
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError, URLError
from urllib.parse import quote
from urllib.request import Request, urlopen

NS = os.environ.get("POD_NAMESPACE", "shikanime")
PORT = int(os.environ.get("PORT", "9100"))
SELECTOR = "app.kubernetes.io/instance=halogen-flash,app.kubernetes.io/name=halogen-flash"
API = "https://kubernetes.default.svc"
SEED_PATH = "/opt/head-off/seed.txt"
TOKEN_PATH = "/var/run/secrets/kubernetes.io/serviceaccount/token"
CA_PATH = "/var/run/secrets/kubernetes.io/serviceaccount/ca.crt"
PODS_INTERVAL = 300

# App timestamp directly before serve_api; unanchored so the kubelet "ts
# stdout F" prefix is skipped and the app ts wins when both are present.
SERVE = re.compile(
    r"((\d{4}-\d{2}-\d{2})T(\d{2}):\d{2}:\d{2}(?:\.\d+)?Z) serve_api: mtp (\d+) tok "
)
HEAD_OFF = re.compile(r"\|\s*(\d+) tok with the head off")
SEED_ROW = re.compile(r"^(\d{4}-\d{2}-\d{2}T\d{2})\s+([0-9.]+)")

assert SERVE.search("2026-12-25T00:39:12.123Z serve_api: mtp 10204 tok x | 12 tok with the head off")
assert SERVE.search("2026-12-25T00:39:12.123456789Z stdout F 2026-12-25T00:39:12.123Z serve_api: mtp 5 tok x")
assert not SERVE.search("booted idle")
assert HEAD_OFF.search("x | 12 tok with the head off")
assert SEED_ROW.match("2026-12-25T00 0.68")
assert not SEED_ROW.match("# comment")

_lock = threading.Lock()
# (day, hour) -> [sum, count, first_seen "YYYY-MM-DDTHH:MM"]
live = {}

ctx = ssl.create_default_context(cafile=CA_PATH)
token = open(TOKEN_PATH).read().strip()


def api(path, stream=False):
    req = Request(API + path, headers={"Authorization": "Bearer " + token})
    return urlopen(req, context=ctx, timeout=30)


def pod_names():
    data = json.load(api("/api/v1/namespaces/%s/pods?labelSelector=%s" % (NS, quote(SELECTOR))))
    return [p["metadata"]["name"] for p in data.get("items", [])]


def plus1s(t):
    # t like 2026-12-25T00:39:12.123Z -> same instant + 1s, ms dropped.
    base = t.split(".")[0]
    dt = datetime.strptime(base, "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc)
    return (dt + timedelta(seconds=1)).strftime("%Y-%m-%dT%H:%M:%S") + "Z"


def stream_pod(name):
    since = ""
    while True:
        try:
            q = "follow=true&timestamps=true" + ("&sinceTime=" + quote(since) if since else "")
            resp = api("/api/v1/namespaces/%s/pods/%s/log?%s" % (NS, quote(name), q), stream=True)
            for raw in resp:
                line = raw.decode("utf-8", "replace")
                m = SERVE.search(line)
                if not m:
                    continue
                ts, day, hour, mtp = m.group(1), m.group(2), m.group(3), int(m.group(4))
                if mtp == 0:
                    continue
                hm = HEAD_OFF.search(line)
                head = int(hm.group(1)) if hm else 0
                first = ts[:16]
                with _lock:
                    b = live.setdefault((day, hour), [0.0, 0, first])
                    b[0] += head / mtp
                    b[1] += 1
                    if first < b[2]:
                        b[2] = first
                since = plus1s(ts)
        except (HTTPError, URLError, OSError):
            time.sleep(10)


def full_hour(day, hour, first_seen):
    # Full-hour live coverage: the first observed line falls within the
    # hour's first minute, so the retained log was not truncated mid-hour.
    return first_seen == day + "T" + hour + ":00"


def metric_rows(now_utc):
    now_key = now_utc.strftime("%Y-%m-%dT%H")
    elapsed = lambda dh: dh[0] + "T" + dh[1] < now_key
    with _lock:
        snap = dict(live)
    seed = {}
    for line in open(SEED_PATH):
        m = SEED_ROW.match(line)
        if m:
            dh = m.group(1)
            seed[(dh[:10], dh[11:])] = float(m.group(2))
    out = []
    # Seed rows: live supersedes only with full-hour coverage.
    for key, value in sorted(seed.items()):
        b = snap.get(key)
        if b and b[1] > 0 and full_hour(key[0], key[1], b[2]) and elapsed(key):
            value = b[0] / b[1]
        out.append((key[0], key[1], value, b[1] if b else 0))
    # Live rows beyond the seed set: fully elapsed hours with any coverage.
    seen = set(seed)
    for key, b in sorted(snap.items()):
        if key not in seen and elapsed(key) and b[1] > 0:
            out.append((key[0], key[1], b[0] / b[1], b[1]))
    return out


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/metrics":
            self.send_error(404)
            return
        body = (
            "# HELP halogen_serve_head_off_fraction Mean head-off fraction of "
            "serve_api mtp tokens per UTC hour. Seed rows from the published "
            "#4171 table stay authoritative until live log data covers the "
            "whole hour.\n"
            "# TYPE halogen_serve_head_off_fraction gauge\n"
        )
        rows = metric_rows(datetime.now(timezone.utc))
        for day, hour, value, _n in rows:
            body += 'halogen_serve_head_off_fraction{day="%s",hour="%s"} %f\n' % (day, hour, value)
        body += (
            "# HELP halogen_serve_head_off_samples Serve lines observed per UTC hour.\n"
            "# TYPE halogen_serve_head_off_samples gauge\n"
        )
        for day, hour, _v, n in rows:
            body += 'halogen_serve_head_off_samples{day="%s",hour="%s"} %d\n' % (day, hour, n)
        data = body.encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; version=0.0.4")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


def reconcile():
    streamed = set()
    while True:
        try:
            for name in pod_names():
                if name not in streamed:
                    streamed.add(name)
                    threading.Thread(target=stream_pod, args=(name,), daemon=True).start()
        except (HTTPError, URLError, OSError):
            pass
        time.sleep(PODS_INTERVAL)


def main():
    threading.Thread(target=reconcile, daemon=True).start()
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()


if __name__ == "__main__":
    main()
