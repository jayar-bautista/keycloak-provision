# Keycloak-Provision

A minimal, test-driven setup for **Keycloak** with a custom `ledgerflow` realm,
clients, and role mappings — designed to be provisioned automatically and
verified by automated tests.

---

## 📦 Features
- **Docker-Compose-based stack**: Keycloak + Postgres
- **Realm import on startup**: `ledgerflow` realm, client `ledgerflow-api`
- **Provisioning script** (`scripts/provision.sh`)
  - Logs in with `kcadm.sh`
  - Ensures `ROLE_ADMIN` is mapped to the `ledgerflow-api` service account
- **TDD-style tests** (`tests/run.sh`)
  - Verifies KC readiness (OIDC discovery)
  - Confirms valid token retrieval with correct audience & role
  - Confirms invalid token is rejected with 401
- **Windows-friendly**: scripts avoid Git-Bash path-mangling

---

## 🛠 Prerequisites
- [Docker Desktop](https://www.docker.com/) 20.x+
- [docker-compose v2](https://docs.docker.com/compose/)
- Bash (works on Linux, macOS, Windows Git Bash)
- [jq](https://stedolan.github.io/jq/) CLI JSON processor
- (Optional) `dos2unix` for fixing line endings on Windows

---

## 🚀 Quick-Start

### 1. Prepare environment
Copy `.env.example` to `.env` and adjust as needed:

```bash
KEYCLOAK_ADMIN=
KEYCLOAK_ADMIN_PASSWORD=
KC_HTTP_PORT=8080
KC_DB_HOST=postgres
KC_DB_PORT=5432
KC_DB=postgres
KC_DB_USERNAME=
KC_DB_PASSWORD=
KC_HOSTNAME=localhost

Start the stack
docker compose up -d

Provision realm & role mapping
bash scripts/provision.sh

Run tests
bash tests/run.sh

Expected output:

✅ Health check passes

✅ Valid token test passes (audience = ledgerflow-api, role = ROLE_ADMIN)

✅ Invalid token test fails as expected with HTTP 401

🔑 Manual token check

After provisioning, you can obtain a token manually:

SECRET=$(docker exec -i keycloak \
  /opt/keycloak/bin/kcadm.sh get clients \
  -r ledgerflow -q clientId=ledgerflow-api \
  --fields secret --format csv --noquotes | tail -n1 | tr -d '\r')

curl -s -X POST "http://localhost:8080/realms/ledgerflow/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=client_credentials&client_id=ledgerflow-api&client_secret=$SECRET" | jq .


Decode the token payload:

TOKEN=<paste access_token>
echo "$TOKEN" | cut -d. -f2 | base64 -d | jq .


You should see "aud": "ledgerflow-api" and "ROLE_ADMIN" in the roles.

🧪 Test Philosophy

The project follows a TDD style:

Write failing tests for token retrieval (valid/invalid).

Apply realm config & provisioning until tests pass.

Keep tests as a guardrail for future KC config changes.

⚠️ Notes

The stack runs Keycloak in start-dev mode (HTTP only) for local dev.
For production, configure HTTPS (--https-certificate-*) and secure secrets.

The startup import warns about default scopes (roles, profile, etc.);
either include them in realm-ledgerflow.json or remove their references.

CI/CD can run the same steps:

docker compose up -d

bash scripts/provision.sh

bash tests/run.sh
