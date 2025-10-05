#!/usr/bin/env bash
set -euo pipefail

# Windows Git Bash safety (prevents /opt path mangling if used elsewhere)
export MSYS_NO_PATHCONV=1
export MSYS2_ARG_CONV_EXCL="*"

# Defaults (overridable via tests/.env.test or environment)
: "${KC_HTTP_PORT:=8080}"
: "${REALM_NAME:=ledgerflow}"
: "${INVALID_SECRET:=this-is-wrong}"

require_cmd() {
  for c in "$@"; do
    command -v "$c" >/dev/null 2>&1 || { echo "✘ FAIL Missing command: $c"; exit 1; }
  done
}
pass(){ echo -e "\033[32m✔ PASS\033[0m $*"; }
fail(){ echo -e "\033[31m✘ FAIL\033[0m $*"; exit 1; }
info(){ echo -e "\033[34mℹ\033[0m $*"; }

require_cmd docker curl jq

# OIDC-based readiness (works without Keycloak health feature)
wait_oidc_ready() {
  local timeout="${1:-600}"
  local app_port="${KC_HTTP_PORT}"
  local realm="${REALM_NAME}"
  local elapsed=0
  local interval=2

  info "Waiting for OIDC discovery at http://localhost:${app_port}/realms/${realm}/.well-known/openid-configuration (timeout ${timeout}s)..."

  while (( elapsed < timeout )); do
    if curl -fsS "http://localhost:${app_port}/realms/${realm}/.well-known/openid-configuration" >/dev/null 2>&1; then
      return 0
    fi
    # Fallback to master just in case realm creation lags
    if curl -fsS "http://localhost:${app_port}/realms/master/.well-known/openid-configuration" >/dev/null 2>&1; then
      return 0
    fi
    sleep "$interval"
    elapsed=$((elapsed+interval))
  done
  return 1
}

# Fetch client secret using kcadm inside the container (Windows-safe)
get_client_secret() {
  local realm="${REALM_NAME}"
  # Try direct; fallback via bash -lc for some shells
  if docker exec -i keycloak /opt/keycloak/bin/kcadm.sh get clients -r "$realm" \
       -q clientId=ledgerflow-api --fields secret --format csv --noquotes 2>/dev/null \
       | tail -n1 | tr -d '\r' ; then
    return 0
  fi
  docker exec -i keycloak bash -lc "/opt/keycloak/bin/kcadm.sh get clients -r '$realm' -q clientId=ledgerflow-api --fields secret --format csv --noquotes" \
    | tail -n1 | tr -d '\r'
}

# Request a client-credentials token (returns BODY + HTTP_STATUS suffix)
request_client_credentials_token() {
  local secret="$1"
  curl -s -w " HTTP_STATUS:%{http_code}" \
    -X POST "http://localhost:${KC_HTTP_PORT}/realms/${REALM_NAME}/protocol/openid-connect/token" \
    -H "Content-Type: application/x-www-form-urlencoded" \
    -d "grant_type=client_credentials&client_id=ledgerflow-api&client_secret=${secret}"
}

# Same but intentionally wrong secret
request_client_credentials_token_invalid() {
  request_client_credentials_token "${INVALID_SECRET}"
}

# Decode a JWT payload to JSON
decode_jwt() {
  local jwt="$1"
  IFS='.' read -r _ payload _ <<< "$jwt"
  echo "$payload" | tr '_-' '/+' | base64 -d 2>/dev/null | jq .
}



