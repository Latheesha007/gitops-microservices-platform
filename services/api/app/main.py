import math
import os
import time

from fastapi import FastAPI, HTTPException, Request, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

VERSION = os.getenv("APP_VERSION", "dev")
KNOWN_PATHS = {"/api", "/api/error", "/healthz", "/readyz"}

app = FastAPI(title="api")

REQUESTS = Counter("http_requests_total", "Total HTTP requests", ["method", "path", "status"])
LATENCY = Histogram("http_request_duration_seconds", "HTTP request latency", ["path"])


@app.middleware("http")
async def metrics_middleware(request: Request, call_next):
    path = request.url.path
    if path == "/metrics":
        return await call_next(request)
    label = path if path in KNOWN_PATHS else "other"
    start = time.perf_counter()
    response = await call_next(request)
    LATENCY.labels(label).observe(time.perf_counter() - start)
    REQUESTS.labels(request.method, label, str(response.status_code)).inc()
    return response


@app.get("/healthz")
def healthz():
    return {"status": "ok"}


@app.get("/readyz")
def readyz():
    return {"status": "ready"}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/api")
def work():
    # Deliberately CPU-bound so the HPA has something to react to under load.
    total = 0.0
    for i in range(1, 150_000):
        total += math.sqrt(i) * math.sin(i)
    return {"service": "api", "version": VERSION, "result": round(total, 3)}


@app.get("/api/error")
def error():
    # Handy for triggering the HighErrorRate alert on demand.
    raise HTTPException(status_code=500, detail="intentional error")
