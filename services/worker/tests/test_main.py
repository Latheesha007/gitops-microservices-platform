from fastapi.testclient import TestClient

from app.main import app

# Not used as a context manager, so the background polling loop is not started.
client = TestClient(app)


def test_healthz():
    assert client.get("/healthz").json() == {"status": "ok"}


def test_readyz():
    assert client.get("/readyz").status_code == 200


def test_metrics_exposed():
    r = client.get("/metrics")
    assert r.status_code == 200
    assert "worker_jobs_total" in r.text
