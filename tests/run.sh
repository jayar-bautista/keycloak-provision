#!/usr/bin/env bash
# TDD runner for keycloak-provision
# - Verifies dependencies
# - Waits for Keycloak via OIDC discovery (no container healthcheck needed)
# - Runs tests with clear PASS/FAIL and proper exit code
set -euo pipefail

# -------- Windows Git Bash safety (prevents /opt... path mangling) --------
export MSYS_NO_PATHCONV=1
export MSYS2_ARG_CONV_EXCL="*"

# -------- Defaults (can be overridden via .env.test or environment) --------
: "${KC_HTTP_PORT:=8080}"
: "${REALM_NAME:=ledgerflow}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="${ROOT_DIR}/tests"
LIB_DIR="${TEST_DIR}/lib"

# Load optional test overrides from tests/.env.test
if [[ -f "${TEST_DIR}/.env.test" ]]; then
  # shellcheck disable=SC1091
  set -o allexport; source "${TEST_DIR}/.env.test"; set +o allexport
fi

# -------- Tiny helpers --------
green() { printf "\033[32m%s\033[0m\n" "$*"; }
red()   { printf "\033[31m%s\033[0m\n" "$*"; }
blue()  { printf "\033[34m%s\033[0m\n" "$*"; }

require_cmd() {
  for c in "$@"; do
    command -v "$c" >/dev/null 2>&1 || { red "Missing command: $c"; exit 1; }
  done
}

# -------- Pre-flight checks --------
require_cmd docker curl jq

# Is the compose stack up?
if ! docker ps --format '{{.Names}}' | grep -q '^keycloak$'; then
  blue "Note: 'keycloak' container not detected in 'docker ps'."
  blue "Make sure the stack is running:"
  blue "  docker compose up -d"
fi

# -------- Wait for Keycloak (OIDC discovery) --------
blue "Waiting for Keycloak (OIDC discovery on port ${KC_HTTP_PORT}) ..."
bash "${ROOT_DIR}/scripts/wait-for-keycloak.sh" 600

# -------- Run tests --------
RC=0

run_test() {
  local file="$1"
  blue "== $(basename "$file") =="
  if bash "$file"; then
    green "PASS: $(basename "$file")"
  else
    red "FAIL: $(basename "$file")"
    RC=1
  fi
  echo
}

run_test "${TEST_DIR}/test_01_health.sh"
run_test "${TEST_DIR}/test_02_valid_token.sh"
run_test "${TEST_DIR}/test_03_invalid_token.sh"

# -------- Summary --------
if [[ $RC -eq 0 ]]; then
  green "All tests passed."
else
  red "One or more tests failed. See output above."
fi

exit $RC

