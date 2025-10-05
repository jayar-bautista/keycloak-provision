#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/helpers.sh"

wait_oidc_ready 600 || fail "Keycloak not ready"

info "Requesting client_credentials token (invalid secret) ..."
RESP="$(request_client_credentials_token_invalid)"
HTTP_CODE="${RESP##* HTTP_STATUS:}"
BODY="${RESP% HTTP_STATUS:*}"

[[ "$HTTP_CODE" == "401" ]] || { echo "Unexpected HTTP: $HTTP_CODE"; echo "$BODY"; fail "Expected 401 for invalid credentials"; }

pass "Invalid flow: correctly rejected with 401."

