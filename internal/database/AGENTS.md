# Database Module Instructions

- Preserve existing model semantics and use the current schema and data migration entry points.
- Keep migrations idempotent. Test a fresh database and an isolated copy of an existing database.
- Account for SQLite and PostgreSQL when touching raw SQL, and document schema or data changes.
- Review rollback compatibility and obtain approval before destructive migrations.
