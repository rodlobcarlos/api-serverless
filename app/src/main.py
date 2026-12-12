import os
import time

from fastapi import FastAPI, Request, Response, status
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

app = FastAPI(
    title="Serverless API",
    version=os.getenv("APP_VERSION", "1.0.0"),
)

REQUEST_COUNTER = Counter(
    "http_requests_total",
    "Total number of HTTP requests processed",
    ["method", "endpoint", "status"],
)

REQUEST_LATENCY = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency in seconds",
    ["method", "endpoint"],
)


@app.middleware("http")
async def monitor_requests(request: Request, call_next):
    start_time = time.perf_counter()
    response = await call_next(request)
    duration = time.perf_counter() - start_time

    if request.url.path != "/metrics":
        REQUEST_COUNTER.labels(
            method=request.method,
            endpoint=request.url.path,
            status=str(response.status_code),
        ).inc()
        REQUEST_LATENCY.labels(
            method=request.method,
            endpoint=request.url.path,
        ).observe(duration)

    return response


@app.get("/healthz", status_code=status.HTTP_200_OK)
async def get_healthz():
    return {"status": "healthy", "version": app.version}


@app.get("/metrics")
async def metrics():
    return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/secret-check", status_code=status.HTTP_200_OK)
async def secret_check(response: Response):
    secret_value = os.getenv("API_SECRET_KEY", "")

    if not secret_value:
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
        return {
            "secret_loaded": False,
            "env_var": "API_SECRET_KEY",
            "detail": "Secret environment variable is missing or empty",
        }

    prefix = secret_value[:4] if len(secret_value) >= 4 else secret_value
    return {
        "secret_loaded": True,
        "env_var": "API_SECRET_KEY",
        "prefix": f"{prefix}***",
        "length": len(secret_value),
    }