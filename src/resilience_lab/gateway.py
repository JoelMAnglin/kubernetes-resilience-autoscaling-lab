from __future__ import annotations

import os
import socket
import time
from collections import Counter
from pathlib import Path
from threading import Lock

import httpx
from fastapi import FastAPI, Query, Response
from fastapi.responses import FileResponse

BACKEND_URL = os.getenv("BACKEND_URL", "http://resilient-backend/work")
TIMEOUT_SECONDS = float(os.getenv("BACKEND_TIMEOUT_SECONDS", "3"))
MAX_ATTEMPTS = int(os.getenv("BACKEND_MAX_ATTEMPTS", "3"))
STATIC_DIR = Path(__file__).parent / "static"
STARTED = time.monotonic()
LOCK = Lock()
TOTAL = 0
FALLBACKS = 0
BACKENDS: Counter[str] = Counter()

app = FastAPI(title="Kubernetes Resilience Gateway", version=os.getenv("APP_VERSION", "1.0.0"))


@app.get("/", include_in_schema=False)
def dashboard() -> FileResponse:
    return FileResponse(STATIC_DIR / "index.html")


@app.get("/healthz")
def health() -> dict[str, str]:
    return {"status": "healthy"}


@app.get("/readyz")
def ready() -> dict[str, str]:
    return {"status": "ready"}


@app.get("/api/request")
def request_work(
    iterations: int = Query(default=180_000, ge=1_000, le=2_000_000),
) -> dict[str, object]:
    global TOTAL, FALLBACKS
    errors: list[str] = []
    started = time.monotonic()
    for attempt in range(1, MAX_ATTEMPTS + 1):
        try:
            with httpx.Client(timeout=TIMEOUT_SECONDS) as client:
                response = client.get(BACKEND_URL, params={"iterations": iterations})
                response.raise_for_status()
                result = response.json()
            backend = str(result["backend_pod"])
            with LOCK:
                TOTAL += 1
                BACKENDS[backend] += 1
            return {
                "outcome": "success",
                "gateway_pod": socket.gethostname(),
                "attempt": attempt,
                "elapsed_ms": round((time.monotonic() - started) * 1000, 2),
                **result,
            }
        except (httpx.HTTPError, KeyError, ValueError) as exc:
            errors.append(type(exc).__name__)
            time.sleep(0.05 * attempt)

    with LOCK:
        TOTAL += 1
        FALLBACKS += 1
    return {
        "outcome": "degraded",
        "gateway_pod": socket.gethostname(),
        "message": "Backends are temporarily unavailable; the gateway remained responsive.",
        "attempts": MAX_ATTEMPTS,
        "errors": errors,
        "elapsed_ms": round((time.monotonic() - started) * 1000, 2),
    }


@app.get("/api/stats")
def stats() -> dict[str, object]:
    with LOCK:
        return {
            "gateway_pod": socket.gethostname(),
            "total_requests": TOTAL,
            "fallback_responses": FALLBACKS,
            "backend_distribution": dict(BACKENDS),
            "uptime_seconds": round(time.monotonic() - STARTED, 2),
        }


@app.get("/metrics", response_class=Response)
def metrics() -> Response:
    with LOCK:
        total = TOTAL
        fallbacks = FALLBACKS
    body = (
        "# HELP resilience_gateway_requests_total Work requests handled by this gateway pod.\n"
        "# TYPE resilience_gateway_requests_total counter\n"
        f"resilience_gateway_requests_total {total}\n"
        "# HELP resilience_gateway_fallback_total Degraded responses after backend retries.\n"
        "# TYPE resilience_gateway_fallback_total counter\n"
        f"resilience_gateway_fallback_total {fallbacks}\n"
    )
    return Response(content=body, media_type="text/plain; version=0.0.4")
