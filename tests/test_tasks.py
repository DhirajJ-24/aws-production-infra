import pytest


def add(client, title="Buy milk", **fields):
    response = client.post("/tasks", json={"title": title, **fields})
    assert response.status_code == 201
    return response.json()


def test_create_and_get(client):
    task = add(client, description="Two litres")
    assert task["status"] == "todo"
    assert client.get(f"/tasks/{task['id']}").json() == task


@pytest.mark.parametrize(
    "body", [{}, {"title": ""}, {"title": "   "}, {"title": "x", "status": "maybe"}]
)
def test_create_rejects_bad_input(client, body):
    assert client.post("/tasks", json=body).status_code == 422


def test_list_and_filter(client):
    add(client, "One")
    add(client, "Two", status="done")
    assert [t["title"] for t in client.get("/tasks").json()] == ["One", "Two"]
    done = client.get("/tasks", params={"status": "done"}).json()
    assert [t["title"] for t in done] == ["Two"]


def test_update_changes_only_sent_fields(client):
    task = add(client, description="Keep me")
    response = client.patch(f"/tasks/{task['id']}", json={"status": "done"})
    assert response.status_code == 200
    updated = response.json()
    assert updated["status"] == "done"
    assert updated["title"] == "Buy milk"
    assert updated["description"] == "Keep me"


@pytest.mark.parametrize("field", ["title", "status"])
def test_update_rejects_null(client, field):
    task = add(client)
    response = client.patch(f"/tasks/{task['id']}", json={field: None})
    assert response.status_code == 422


def test_delete(client):
    task = add(client)
    assert client.delete(f"/tasks/{task['id']}").status_code == 204
    assert client.get(f"/tasks/{task['id']}").status_code == 404


def test_missing_task(client):
    assert client.get("/tasks/999").status_code == 404
    assert client.patch("/tasks/999", json={"title": "x"}).status_code == 404
    assert client.delete("/tasks/999").status_code == 404


def test_health_and_version(client):
    assert client.get("/health").json() == {"status": "ok"}
    assert client.get("/version").json()["version"] == "dev"


def test_frontend(client):
    response = client.get("/")
    assert response.status_code == 200
    assert "To-do list" in response.text
