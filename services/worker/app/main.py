import asyncio
import os
import time
from contextlib import asynccontextmanager

import httpx
from fastapi import FastAPI, Request, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

API_URL = os.getenv("API_URL", "http://api.apps.svc.cluster.local/api")
INTERVAL = float(os.getenv("POLL_INTERVAL_SECONDS", "5"))
KNOWN_PATHS = {"/healthz", "/readyz"}

REQUESTS = Counter("http_requests_total", "Total HTTP requests", ["method", "path", "status"])
LATENCY = Histogram("http_request_duration_seconds", "HTTP request latency", ["path"])
JOBS = Counter("worker_jobs_total", "Calls from the worker to the api service", ["result"])


async def poll_api():
    async with httpx.AsyncClient(timeout=5) as client:
        while True:
            try:
                r = await client.get(API_URL)
                r.raise_for_status()
                JOBS.labels("success").inc()
            except Exception:
                JOBS.labels("failure").inc()
            await asyncio.sleep(INTERVAL)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    task = asyncio.create_task(poll_api())
    yield
    task.cancel()


app = FastAPI(title="worker", lifespan=lifespan)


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
