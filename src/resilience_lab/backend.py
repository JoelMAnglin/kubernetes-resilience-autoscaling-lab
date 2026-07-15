from __future__ import annotations

import hashlib
import os
import socket
import time
from threading import Lock

from fastapi import FastAPI, Query, Response

app = FastAPI(title="Resilient Work Backend", version=os.getenv("APP_VERSION", "1.0.0"))
STARTED = time.monotonic()
REQUESTS = 0
LOCK = Lock()


@app.middleware("http")
async def request_counter(request, call_next):
    global REQUESTS
    with LOCK:
        REQUESTS += 1
    response = await call_next(request)
    response.headers["X-Backend-Pod"] = socket.gethostname()
    return response


@app.get("/healthz")
def health() -> dict[str, str]:
    return {"status": "healthy"}


@app.get("/readyz")
def ready() -> dict[str, str]:
    return {"status": "ready"}


@app.get("/work")
def work(iterations: int = Query(default=180_000, ge=1_000, le=2_000_000)) -> dict[str, object]:
    digest = b"resilient-backend"
    started = time.monotonic()
    for _ in range(iterations):
        digest = hashlib.sha256(digest).digest()
    return {
        "status": "complete",
        "backend_pod": socket.gethostname(),
        "zone": os.getenv("POD_ZONE", "unknown"),
        "node": os.getenv("NODE_NAME", "unknown"),
        "iterations": iterations,
        "duration_ms": round((time.monotonic() - started) * 1000, 2),
        "checksum": digest.hex()[:16],
    }


@app.get("/metrics", response_class=Response)
def metrics() -> Response:
    with LOCK:
        count = REQUESTS
    body = (
        "# HELP resilience_backend_requests_total Requests received by this backend pod.\n"
        "# TYPE resilience_backend_requests_total counter\n"
        f"resilience_backend_requests_total {count}\n"
        "# HELP resilience_backend_uptime_seconds Backend process uptime.\n"
        "# TYPE resilience_backend_uptime_seconds gauge\n"
        f"resilience_backend_uptime_seconds {time.monotonic() - STARTED:.3f}\n"
    )
    return Response(content=body, media_type="text/plain; version=0.0.4")
