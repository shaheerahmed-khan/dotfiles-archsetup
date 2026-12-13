---
name: py-best-practices
description: "Use for Python code review, refactoring, or best practices. Trigger on 'Python', 'py', 'type hints', 'asyncio', 'FastAPI', 'Django'."
---

# Python Best Practices

Modern Python idioms for clean, performant code.

## Project Configuration

```toml
# pyproject.toml - single source of truth
[project]
name = "myproject"
requires-python = ">=3.11"

[tool.ruff]
target-version = "py311"
line-length = 88
select = ["E", "F", "I", "N", "UP", "B", "A", "SIM"]

[tool.ruff.isort]
known-first-party = ["myproject"]

[tool.mypy]
strict = true
python_version = "3.11"
```

## Type Hints (Always Use)

```python
# Bad: no types
def process_user(user):
    return user["name"].upper()

# Good: full type hints
def process_user(user: User) -> str:
    return user.name.upper()

# Good: complex types
from typing import Sequence

def get_users(ids: Sequence[str], active: bool = True) -> list[User]:
    ...

# Good: type aliases
UserMap = dict[str, User]
AsyncHandler = Callable[[Request], Awaitable[Response]]
```

## Modern Python (3.11+)

```python
# Use built-in generics (no typing.List)
def get_items() -> list[str]: ...    # not List[str]
def get_map() -> dict[str, int]: ... # not Dict[str, int]

# Use | for union types
def process(value: str | int) -> str: ...  # not Union[str, int]

# Use match statements
match command:
    case "start":
        start_process()
    case "stop" | "quit":
        stop_process()
    case _:
        raise ValueError(f"Unknown command: {command}")

# Exception groups (3.11+)
try:
    await asyncio.gather(*tasks)
except* TimeoutError as eg:
    handle_timeouts(eg.exceptions)
except* ValueError as eg:
    handle_validation(eg.exceptions)
```

## Dataclasses & Pydantic

```python
from dataclasses import dataclass, field
from pydantic import BaseModel, Field

# Dataclasses for internal structs
@dataclass(frozen=True)
class User:
    id: str
    name: str
    email: str
    tags: list[str] = field(default_factory=list)

# Pydantic for validation/boundaries
class CreateUserRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    email: str = Field(pattern=r'^[\w.-]+@[\w.-]+\.\w+$')
    age: int = Field(ge=0, le=150)

async def create_user(req: CreateUserRequest) -> User:
    ...
```

## Async Patterns

```python
import asyncio
from contextlib import asynccontextmanager

# Parallel independent operations
async def get_dashboard(user_id: str) -> Dashboard:
    user, posts, notifications = await asyncio.gather(
        get_user(user_id),
        get_posts(user_id),
        get_notifications(user_id),
    )
    return Dashboard(user=user, posts=posts, notifications=notifications)

# Async context managers
@asynccontextmanager
async def get_db():
    conn = await create_connection()
    try:
        yield conn
    finally:
        await conn.close()

async def query():
    async with get_db() as conn:
        return await conn.execute("SELECT ...")
```

## Error Handling

```python
# Be specific with exceptions
class UserNotFoundError(Exception):
    def __init__(self, user_id: str):
        self.user_id = user_id
        super().__init__(f"User {user_id} not found")

# Use context for debugging
try:
    result = await process()
except ValidationError as e:
    logger.error("Validation failed", exc_info=True, extra={"data": data})
    raise
```

## Anti-Patterns

```python
# Bad: mutable default argument
def get_users(ids: list[str] = []):  # shared across calls!
    ...

# Good: use None and create inside
def get_users(ids: list[str] | None = None) -> list[User]:
    if ids is None:
        ids = []
    ...

# Bad: bare except
try:
    ...
except:
    pass  # swallows ALL errors including KeyboardInterrupt

# Good: specific exceptions
try:
    ...
except (ValueError, KeyError) as e:
    logger.warning(f"Expected error: {e}")
```

## Import Organization

```python
# Standard library
import os
from pathlib import Path

# Third-party
import httpx
from fastapi import APIRouter

# Local
from .models import User
from .services import UserService

# Use ruff/fix for automatic sorting
```
