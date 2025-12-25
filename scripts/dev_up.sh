#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

UNAME_S="$(uname -s 2>/dev/null || echo unknown)"
IS_WINDOWS=0
case "$UNAME_S" in *MINGW*|*MSYS*|*CYGWIN*) IS_WINDOWS=1;; esac
if [ "$IS_WINDOWS" -eq 1 ]; then export MSYS=enable_pcon; fi

run_npm() {
  if [ "$IS_WINDOWS" -eq 1 ]; then
    if command -v winpty >/dev/null 2>&1; then
      winpty npm.cmd "$@"; return $?
    fi
    if command -v powershell.exe >/dev/null 2>&1; then
      local winpwd
      winpwd="$(pwd -W 2>/dev/null || cygpath -w "$PWD")"
      powershell.exe -NoProfile -ExecutionPolicy Bypass -Command \
        "Set-Location '$winpwd'; & npm.cmd @args" -- "$@"
      return $?
    fi
    npm "$@"
  else
    npm "$@"
  fi
}

PY=()
if command -v python3 >/dev/null 2>&1; then PY=(python3)
elif command -v python >/dev/null 2>&1; then PY=(python)
elif command -v py >/dev/null 2>&1; then PY=(py -3.11)
else echo "[err] python not found"; exit 1; fi

VENV="$ROOT/apps/api/.venv"
[ -d "$VENV" ] || { echo "[err] missing venv apps/api/.venv"; exit 1; }

# shellcheck disable=SC1090
if [ -f "$VENV/Scripts/activate" ]; then source "$VENV/Scripts/activate"; else source "$VENV/bin/activate"; fi

cleanup(){ [ -n "${API_PID:-}" ] && kill "$API_PID" >/dev/null 2>&1 || true; }
trap cleanup EXIT INT TERM

echo "== start api =="
( cd "$ROOT/apps/api" && python -m uvicorn app.main:app --host 0.0.0.0 --port 7000 --reload ) &
API_PID="$!"

if command -v curl >/dev/null 2>&1; then
  for i in $(seq 1 80); do
    curl -fsS "http://localhost:7000/health" >/dev/null 2>&1 && break
    sleep 0.25
  done
fi

echo "== start web =="
cd "$ROOT/apps/web"
run_npm run dev -- --host 0.0.0.0 --port 2000
