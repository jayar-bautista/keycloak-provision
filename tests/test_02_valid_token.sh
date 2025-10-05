#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/helpers.sh"

# Safety default so set -u never trips if env isn’t set
: "${EXPECT_ROLE:=ROLE_ADMIN}"

wait_oidc_ready 600 || fail "Keycloak not ready"

info "Fetching client secret..."
SECRET="$(get_client_secret)"
[[ -n "$SECRET" ]] || fail "Could not obtain client secret"

info "Requesting client_credentials token (valid)..."
RESP="$(request_client_credentials_token "$SECRET")"
HTTP_CODE="${RESP##* HTTP_STATUS:}"
BODY="${RESP% HTTP_STATUS:*}"

if [[ "$HTTP_CODE" != "200" ]]; then
  echo "$BODY"
  fail "Expected 200"
fi

ACCESS_TOKEN="$(echo "$BODY" | jq -r '.access_token // empty')"
[[ -n "$ACCESS_TOKEN" ]] || { echo "$BODY"; fail "No access_token in response"; }

info "Decoding JWT and asserting aud & realm role..."
PAYLOAD="$(decode_jwt "$ACCESS_TOKEN")" || { echo "$ACCESS_TOKEN"; fail "Decode failed"; }

# Audience may be a string or an array
AUD="$(echo "$PAYLOAD" | jq -r '.aud // empty')"
if [[ "$AUD" != "ledgerflow-api" ]] && ! echo "$PAYLOAD" | jq -e '.aud|type=="array" and index("ledgerflow-api")!=null' >/dev/null 2>&1; then
  echo "$PAYLOAD"
  fail "aud missing 'ledgerflow-api' (got: $AUD)"
fi

# Inline role assertion (supports .roles or .realm_access.roles)
if ! echo "$PAYLOAD" | jq -e --arg r "$EXPECT_ROLE" '
     ((.roles // []) | index($r) != null)
     or
     ((.realm_access.roles // []) | index($r) != null)
   ' >/dev/null 2>&1; then
  echo "$PAYLOAD"
  fail "role $EXPECT_ROLE not present"
fi

pass "Valid flow: 200 + correct audience & role."

