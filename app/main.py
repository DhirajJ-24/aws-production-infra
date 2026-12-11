import os
import socket
from pathlib import Path
from typing import Annotated

from fastapi import Depends, FastAPI, HTTPException
from fastapi import Path as PathParam
from fastapi.staticfiles import StaticFiles
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Task
from app.schemas import Status, TaskCreate, TaskOut, TaskUpdate

app = FastAPI(title="Task Manager")

Db = Annotated[Session, Depends(get_db)]
# The upper limit is the largest number PostgreSQL's integer column can hold.
TaskId = Annotated[int, PathParam(ge=1, le=2_147_483_647)]


def find_task(task_id: int, db: Session) -> Task:
    task = db.get(Task, task_id)
    if task is None:
        raise HTTPException(status_code=404, detail="Task not found")
    return task


# The load balancer calls this. It doesn't check the database on purpose: a
# database outage shouldn't make Auto Scaling replace healthy servers.
@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/version")
def version():
    return {
        "version": os.getenv("APP_VERSION", "dev"),
        "server": socket.gethostname(),
    }


@app.post("/tasks", response_model=TaskOut, status_code=201)
def create_task(data: TaskCreate, db: Db):
    task = Task(**data.model_dump())
    db.add(task)
    db.commit()
    return task


@app.get("/tasks", response_model=list[TaskOut])
def list_tasks(db: Db, status: Status | None = None):
    query = select(Task).order_by(Task.id)
    if status:
        query = query.where(Task.status == status)
    return db.scalars(query).all()


@app.get("/tasks/{task_id}", response_model=TaskOut)
def get_task(task_id: TaskId, db: Db):
    return find_task(task_id, db)


@app.patch("/tasks/{task_id}", response_model=TaskOut)
def update_task(task_id: TaskId, data: TaskUpdate, db: Db):
    task = find_task(task_id, db)
    # exclude_unset keeps fields the caller didn't send unchanged.
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(task, field, value)
    db.commit()
    return task


@app.delete("/tasks/{task_id}", status_code=204)
def delete_task(task_id: TaskId, db: Db):
    db.delete(find_task(task_id, db))
    db.commit()


# The to-do page. Keep this last, because "/" matches every path.
app.mount("/", StaticFiles(directory=Path(__file__).parent / "static", html=True))
