from datetime import datetime
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, StringConstraints

Status = Literal["todo", "in_progress", "done"]
Title = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=200)
]


class TaskCreate(BaseModel):
    title: Title
    description: str | None = None
    status: Status = "todo"


class TaskUpdate(BaseModel):
    # Every field can be left out, but title and status can't be set to null.
    title: Title = None
    description: str | None = None
    status: Status = None


class TaskOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    description: str | None
    status: Status
    created_at: datetime
    updated_at: datetime
