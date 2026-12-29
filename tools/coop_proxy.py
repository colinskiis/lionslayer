"""Local TCP latency, jitter and connection-cut fixture for verify_coop.py."""
from collections import deque
from contextlib import contextmanager
import random
import select
import socket
import socketserver
import threading
import time
from urllib.parse import urlsplit


@contextmanager
def relay_proxy(url, lag_ms, jitter_ms, cut_after):
    if not (lag_ms or jitter_ms or cut_after):
        yield url
        return
    upstream = urlsplit(url)
    if upstream.scheme != "ws" or upstream.hostname != "127.0.0.1" or upstream.path != "/v1":
        raise ValueError("Impairment tests require a local ws://127.0.0.1:PORT/v1 relay")
    cut = threading.Event()

    class Handler(socketserver.BaseRequestHandler):
        def handle(self):
            try:
                with socket.create_connection(("127.0.0.1", upstream.port or 80), 3) as relay:
                    self.forward(relay)
            except OSError:
                # Either game or relay may legitimately disconnect mid-stream.
                pass

        def forward(self, relay):
            ends = {self.request: relay, relay: self.request}
            queues = {sock: deque() for sock in ends}
            # Queue byte chunks by delivery time. Preserve TCP order even when
            # a later chunk draws less jitter. Never delay reading the next one.
            rng = random.Random(1729)
            deadline = time.monotonic() + cut_after
            while True:
                now = time.monotonic()
                timeout = 0.25
                if cut_after and not cut.is_set():
                    if now >= deadline:
                        cut.set()
                        print("PROXY CUT", flush=True)
                        return
                    timeout = min(timeout, deadline - now)
                for dest, queue in queues.items():
                    while queue and queue[0][0] <= now:
                        dest.sendall(queue.popleft()[1])
                    if queue:
                        timeout = min(timeout, queue[0][0] - now)
                for source in select.select(list(ends), [], [], timeout)[0]:
                    data = source.recv(65536)
                    if not data:
                        return
                    delay = max(0, lag_ms + rng.uniform(-jitter_ms, jitter_ms)) / 1000
                    queues[ends[source]].append((time.monotonic() + delay, data))

    with socketserver.ThreadingTCPServer(("127.0.0.1", 0), Handler) as server:
        server.daemon_threads = True
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"ws://127.0.0.1:{server.server_address[1]}/v1"
            if cut_after and not cut.is_set():
                raise RuntimeError("No connection lasted until the scheduled cut")
        finally:
            server.shutdown()
            thread.join()
