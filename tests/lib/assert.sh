#!/usr/bin/env bash
set -uo pipefail
pass(){ echo -e "\033[32m✔ PASS\033[0m $*"; }
fail(){ echo -e "\033[31m✘ FAIL\033[0m $*"; exit 1; }
info(){ echo -e "\033[34mℹ\033[0m $*"; }
require_cmd(){ for c in "$@"; do command -v "$c" >/dev/null 2>&1 || fail "Missing command: $c"; done; }
