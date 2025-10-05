# Tests (TDD-first)

This suite encodes the acceptance criteria.

- `test_01_health.sh` — Keycloak readiness
- `test_02_valid_token.sh` — Valid client credentials → JWT with expected audience & realm role
- `test_03_invalid_token.sh` — Invalid credentials → HTTP 401

Run all: `bash tests/run.sh` (requires docker, curl, jq).
