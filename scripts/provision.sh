#!/usr/bin/env bash
# Provision Keycloak realm extras after the container is up.
# - Waits for OIDC discovery (no container healthcheck required)
# - Logs in with kcadm.sh (Windows Git Bash safe)
# - Maps ROLE_ADMIN to ledgerflow-api service account
# - Prints client secret for ledgerflow-api
set -euo pipefail

# -------- Config (env overrides) --------
: "${REALM_NAME:=ledgerflow}"
: "${KEYCLOAK_ADMIN:=admin}"
: "${KEYCLOAK_ADMIN_PASSWORD:=admin123}"
: "${KC_HTTP_PORT:=8080}"
KC_URL="http://localhost:${KC_HTTP_PORT}"

# Prevent Git Bash from rewriting /opt/... to C:\Program Files\Git\opt\...
export MSYS_NO_PATHCONV=1
export MSYS2_ARG_CONV_EXCL="*"

# -------- Wait until Keycloak is ready --------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "[1/5] Waiting for Keycloak OIDC discovery at ${KC_URL} ..."
bash "${SCRIPT_DIR}/wait-for-keycloak.sh" 600

# -------- Helpers --------
kcadm() {
  # Try direct
  if docker exec -i keycloak /opt/keycloak/bin/kcadm.sh "$@" 2>/dev/null; then
    return 0
  fi
  # Fallback via shell (helps in some shells)
  docker exec -i keycloak bash -lc "/opt/keycloak/bin/kcadm.sh $*"
}

trim_cr() { tr -d '\r'; }

# -------- Login --------
echo "[2/5] Logging in as bootstrap admin ..."
kcadm config credentials \
  --server "${KC_URL}" \
  --realm master \
  --user "${KEYCLOAK_ADMIN}" \
  --password "${KEYCLOAK_ADMIN_PASSWORD}"

# -------- Realm sanity --------
echo "[3/5] Verifying realm '${REALM_NAME}' exists ..."
kcadm get "realms/${REALM_NAME}" >/dev/null

# -------- Map ROLE_ADMIN to ledgerflow-api service account --------
echo "[4/5] Ensuring ROLE_ADMIN is mapped to service account of 'ledgerflow-api' ..."
CLIENT_ID="$(kcadm get clients -r "${REALM_NAME}" -q clientId=ledgerflow-api --fields id --format csv --noquotes | tail -n1 | trim_cr || true)"

if [[ -n "${CLIENT_ID}" ]]; then
  SA_USER_ID="$(kcadm get "clients/${CLIENT_ID}/service-account-user" -r "${REALM_NAME}" --fields id --format csv --noquotes | tail -n1 | trim_cr)"

  # Fetch ROLE_ADMIN as JSON and wrap in an array (API expects an array of RoleRepresentation)
  ROLE_JSON="$(kcadm get "realms/${REALM_NAME}/roles/ROLE_ADMIN")"

  # Use -f - (stdin) instead of -s to pass raw JSON; wrap in [ ... ]
  printf '[%s]\n' "${ROLE_JSON}" | kcadm create "users/${SA_USER_ID}/role-mappings/realm" -r "${REALM_NAME}" -f - || true

  echo "  ✔ ROLE_ADMIN mapped to service account user: ${SA_USER_ID}"
else
  echo "  ⚠ 'ledgerflow-api' client not found in realm '${REALM_NAME}'. Skipping role mapping."
fi

# -------- Print client secret --------
echo "[5/5] Retrieving client secret for 'ledgerflow-api' ..."
if [[ -n "${CLIENT_ID:-}" ]]; then
  kcadm get "clients/${CLIENT_ID}/client-secret" -r "${REALM_NAME}"
  echo "Done."
else
  echo "  ⚠ Cannot print client secret: client id not found."
fi

# -------- Tips --------
cat <<EOF

Next:
  1) Run tests:   bash tests/run.sh
  2) Manual token:
     SECRET="<paste secret>"
     curl -s -X POST "${KC_URL}/realms/${REALM_NAME}/protocol/openid-connect/token" \\
       -H "Content-Type: application/x-www-form-urlencoded" \\
       -d "grant_type=client_credentials&client_id=ledgerflow-api&client_secret=\$SECRET" | jq .

EOF

