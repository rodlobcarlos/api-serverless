from fastapi.testclient import TestClient

from app.src.main import app

client=TestClient(app)

# Test for check health
def test_healthz():
    response=client.get("/healthz")
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "healthy"
    assert "version" in data

# Test for check prometheus
def test_metrics():
    response=client.get("/metrics")
    assert response.status_code == 200
    assert "http_requests_total" in response.text

# Test for check secret when missing
def test_secret_check_missing(monkeypatch):
    monkeypatch.delenv("API_SECRET_KEY", raising=False)
    response = client.get("/secret-check")
    assert response.status_code == 503
    data = response.json()
    assert data["secret_loaded"] is False


# Test for check secret when loaded
def test_secret_check_loaded(monkeypatch):
    monkeypatch.setenv("API_SECRET_KEY", "my-secret-value")
    response = client.get("/secret-check")
    assert response.status_code == 200
    data = response.json()
    assert data["secret_loaded"] is True
    assert data["prefix"] == "my-s***"