#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/helpers.sh"

info "Waiting for Keycloak readiness..."
if wait_oidc_ready 600; then
  pass "Keycloak OIDC discovery is reachable."
else
  docker compose logs --tail=200 keycloak || true
  fail "Keycloak did not become ready (OIDC) in time."
fi
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/helpers.sh"

info "Waiting for Keycloak readiness..."
if wait_oidc_ready 600; then
  pass "Keycloak OIDC discovery is reachable."
else
  docker compose logs --tail=200 keycloak || true
  fail "Keycloak did not become ready (OIDC) in time."
fi

