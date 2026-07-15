from fastapi.testclient import TestClient

from resilience_lab.backend import app as backend_app
from resilience_lab.gateway import app as gateway_app


def test_backend_health_readiness_work_and_metrics() -> None:
    client = TestClient(backend_app)
    assert client.get("/healthz").json()["status"] == "healthy"
    assert client.get("/readyz").json()["status"] == "ready"
    result = client.get("/work?iterations=1000")
    assert result.status_code == 200
    assert result.json()["backend_pod"]
    assert "resilience_backend_requests_total" in client.get("/metrics").text


def test_backend_rejects_unbounded_work() -> None:
    client = TestClient(backend_app)
    assert client.get("/work?iterations=2000001").status_code == 422


def test_gateway_health_dashboard_stats_and_metrics() -> None:
    client = TestClient(gateway_app)
    assert client.get("/healthz").json()["status"] == "healthy"
    assert client.get("/readyz").json()["status"] == "ready"
    assert "Resilience under load" in client.get("/").text
    assert "backend_distribution" in client.get("/api/stats").json()
    assert "resilience_gateway_requests_total" in client.get("/metrics").text


def test_gateway_returns_degraded_fallback_when_backend_is_unavailable(monkeypatch) -> None:
    monkeypatch.setattr("resilience_lab.gateway.BACKEND_URL", "http://127.0.0.1:1/work")
    monkeypatch.setattr("resilience_lab.gateway.TIMEOUT_SECONDS", 0.05)
    client = TestClient(gateway_app)
    result = client.get("/api/request?iterations=1000")
    assert result.status_code == 200
    assert result.json()["outcome"] == "degraded"
