#!/usr/bin/env bash
set -euo pipefail

# Ensure vars exist even if not exported
: "${KC_HTTP_PORT:=8080}"
: "${REALM_NAME:=ledgerflow}"

APP_PORT="$KC_HTTP_PORT"
REALM="$REALM_NAME"
TIMEOUT="${1:-600}"
INTERVAL=2
ELAPSED=0

echo "Waiting for Keycloak OIDC discovery on port ${APP_PORT} (timeout ${TIMEOUT}s)..."

probe() {
  # $1 = realm name
  curl -fsS "http://localhost:${APP_PORT}/realms/$1/.well-known/openid-configuration" >/dev/null 2>&1
}

while (( ELAPSED < TIMEOUT )); do
  if probe "$REALM"; then
    echo "Ready via: http://localhost:${APP_PORT}/realms/${REALM}/.well-known/openid-configuration"
    exit 0
  fi
  if probe "master"; then
    echo "Ready via: http://localhost:${APP_PORT}/realms/master/.well-known/openid-configuration"
    exit 0
  fi
  sleep "$INTERVAL"
  ELAPSED=$((ELAPSED+INTERVAL))
done

echo "ERROR: OIDC discovery not reachable after ${TIMEOUT}s"
docker compose logs --tail=200 keycloak || true
exit 1

