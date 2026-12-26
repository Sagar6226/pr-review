# Python, FastAPI and Pydantic

Check the installed versions first (`pyproject.toml`, `requirements*.txt`). Pydantic v1 and v2 differ on most points below.

## Async

- Blocking calls inside `async def`: `requests`, synchronous database drivers, file I/O, `time.sleep`, CPU-heavy work. Plain `def` endpoints run in a thread pool, so blocking there is fine.
- Coroutines never awaited. `create_task` results not kept, so the task can be garbage-collected or its exception lost.
- `asyncio.gather` where one failure leaves the others running or loses their results, where tasks share one `AsyncSession`, or where the number of tasks is unbounded.
- Independent awaits run in sequence on a request path. Not a finding if they share a session or depend on each other.
- HTTP clients and connections opened per request, or never closed.

## FastAPI

- No `response_model` or return type where the returned object holds fields the client should not see. A return annotation counts as a response model.
- A response model that does not match what the endpoint returns: missing fields, wrong nullability.
- Before reporting missing authentication, check `dependencies=` on the router and on the app.
- Route order: `/items/{id}` declared before `/items/me` captures it.
- Wrong method, status code, or parameter source (`Body`, `Query`, `Path`, `Header`, `Form`). Missing version prefix where the project uses one.
- `BackgroundTasks` runs in the same process after the response and is lost on restart. Fine for best-effort work only.
- Request-scoped sessions or dependencies used after the response has been sent.

## Pydantic

- v2: `x: Optional[int]` with no default is required, not optional.
- v1 methods in a v2 project (`dict`, `parse_obj`, `orm_mode`, `@validator`), or the reverse.
- Constraints missing on fields where bad values reach the database or a downstream call.
- ORM objects returned without `from_attributes`. Aliases that do not match what clients send.
- Business rules inside schema validators.
- Mutable defaults on Pydantic fields are copied per instance, so they are not a bug. In function arguments they are.

## Python

- `Any` or a cast that hides a real type mismatch.
- Settings read, or connections opened, at import time when that breaks tests or start-up.
- Circular imports added by the change.
