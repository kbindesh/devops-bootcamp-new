import pytest
from app import app

@pytest.fixture
def client():
    app.config["TESTING"] = True
    with app.test_client() as client:
        yield client

def test_home_endpoint(client):
    response = client.get("/")
    assert response.status_code == 200
    data = response.get_json()
    assert data["status"] == "healthy"
    assert data["service"] == "python-flask-eks-demo"

def test_add_endpoint(client):
    response = client.get("/add/10/25")
    assert response.status_code == 200
    assert response.get_json()["result"] == 35
