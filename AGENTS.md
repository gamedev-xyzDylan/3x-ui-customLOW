# 3x-ui-custom Agent Instructions

## Project boundaries

- Maintain the project as a low-intrusion fork of MHSanaei/3x-ui. Preserve upstream behavior, the Go module path, and original copyright and license notices.
- Read [the architecture overview](docs/architecture/overview.md) and [the pinned upstream baseline](docs/upstream/upstream.md) before making changes.
- Inspect Git status, the current branch, the live execution path, and nearby tests. Identify ownership and the files in scope before editing.
- Reuse the upstream implementation. Place an independent business feature in a custom module when it needs one. Extend the existing service when changing an existing workflow.
- Review all consumers before changing a public contract. Keep unrelated refactors out of the task. Record intentional upstream core changes in [the change log](docs/upstream/core-modifications.md).

## Backend and data

- Keep HTTP binding, validation and responses in controllers. Keep business logic and explicit transaction boundaries in services.
- Use the existing router, authentication, authorization, CSRF, and input validation patterns. Keep admin routes in `internal/web` and end-user subscriptions in `internal/sub`.
- Route state-changing inbound and client operations through `runtime.Runtime`, use `XrayService` for Xray configuration, and preserve Local and Remote behavior, hot apply, and restart fallback.
- Use the existing EventBus for cross-cutting notifications. Verify both share links and subscription output when changing link generation.
- Register schema changes through the current migration mechanisms. Prefer independent tables for independent features, keep data migrations idempotent, and test both fresh and existing databases.
- Use isolated test data and back up data before upgrade tests. Keep credentials, private keys and real databases out of source control and logs.

## Frontend

- Follow the existing React, Ant Design, routing, API and TanStack Query conventions.
- Regenerate Go-to-frontend contracts with `make gen` after DTO changes. Use the upstream generators for `frontend/src/generated/`, the OpenAPI specs, and the frontend build for `internal/web/dist/`.

## Git and verification

- Keep `main` buildable. Give independent implementation tasks separate branches and parallel writing sessions separate worktrees with disjoint scopes.
- Preserve other changes and wait for explicit authorization before committing, pushing, merging, or deploying. Use normal Git operations that preserve shared history.
- On this Windows workstation, run routine tests and `make verify` in Ubuntu WSL 2 using [the project test runner](docs/development/testing.md#在-wsl-2-中运行). Use native Windows for checks that cover Windows-specific behavior. Add regression coverage for fixes.
- Report files changed, design decisions, commands and observed results, remaining limitations, integration readiness, and the commit hash when a commit was requested.
