# Databases, migrations and caching

## Queries

- A query, or a lazy relationship, inside a loop (N+1).
- A missing filter for tenant, owner, soft delete or status.
- Wrong join type or join key that drops or duplicates rows.
- `LIMIT`/`OFFSET` with no stable `ORDER BY`.
- SQL built from strings instead of bound parameters.
- Unbounded reads, or whole rows loaded to use one column.
- A missing index only when the diff adds a frequent lookup on a table that is clearly large.

## Sessions and transactions (SQLAlchemy and similar)

- Synchronous sessions or drivers on an async path.
- Lazy loading on an `AsyncSession`, or attributes read after commit with `expire_on_commit` on: both raise at runtime. Expect eager loading.
- `commit()` inside a helper that breaks up the caller's transaction.
- No rollback after a failed flush or commit when the session is reused.
- One session shared across concurrent tasks, or used by a background task after the request closes it.
- An external call or message sent before the commit it depends on.

## Integrity

- Uniqueness or other invariants enforced only in application code. Ask for a database constraint.
- Check-then-insert, or read-modify-write with no lock, version column or atomic update.
- Upserts with the wrong conflict target.
- Several writes that must succeed together but are not in one transaction.

## Migrations

- `NOT NULL` added without a default or backfill. A unique constraint on data that may hold duplicates.
- Table rewrites or index builds that lock a large table (`CONCURRENTLY` in PostgreSQL, `ONLINE = ON` in SQL Server where the edition allows it).
- A column dropped or renamed while the previous release still reads it. Add first, remove in a later release.
- Missing foreign keys, wrong order, or more than one head. A broken downgrade where the project maintains them.

## Caching

- Keys that leave out tenant, user or permissions, so one caller sees another's data.
- No TTL, or no invalidation when the source changes.
- Requests that fail when the cache is down.
- Sensitive values cached, or `pickle` used on shared cache data.
- Many callers recomputing the same expired hot key at once.
