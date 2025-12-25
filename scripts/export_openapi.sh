#!/usr/bin/env bash
set -euo pipefail
API_URL="${API_URL:-http://localhost:7000}"
OUT="${OUT:-contracts/openapi.lock.yaml}"
command -v curl >/dev/null 2>&1 || { echo "[err] curl not found"; exit 1; }
mkdir -p "$(dirname "$OUT")"
echo "[info] fetching: ${API_URL}/openapi.json"
curl -fsS "${API_URL}/openapi.json" > "${OUT}"
echo "[ok] wrote: ${OUT}"
