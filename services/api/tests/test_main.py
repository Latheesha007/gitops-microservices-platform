from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_healthz():
    assert client.get("/healthz").json() == {"status": "ok"}


def test_readyz():
    assert client.get("/readyz").status_code == 200


def test_api_work():
    r = client.get("/api")
    assert r.status_code == 200
    assert r.json()["service"] == "api"


def test_error_endpoint():
    assert client.get("/api/error").status_code == 500


def test_metrics_exposed():
    client.get("/api")
    r = client.get("/metrics")
    assert r.status_code == 200
    assert "http_requests_total" in r.text
