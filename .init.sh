set -euo pipefail

# ============================================
# AIPM FULL INIT (Windows Git Bash + Linux)
# - Windows: npm uses winpty + npm.cmd (or PowerShell fallback)
# - Linux/mac: npm uses native npm
# - Idempotent for code skeleton: does NOT overwrite existing files (write_if_absent)
# - Installs deps + runs smoke gates (pytest + web build + /health + export openapi)
# ============================================

say(){ printf "%s\n" "$*"; }
have(){ command -v "$1" >/dev/null 2>&1; }
need_dir(){ mkdir -p "$1"; }
write_if_absent(){
  local path="$1"
  if [ -f "$path" ]; then
    say "[skip] exists: $path"
    return 0
  fi
  need_dir "$(dirname "$path")"
  cat >"$path"
  say "[ok] wrote: $path"
}
chmod_maybe(){ chmod +x "$1" >/dev/null 2>&1 || true; }

UNAME_S="$(uname -s 2>/dev/null || echo unknown)"
IS_WINDOWS=0
case "$UNAME_S" in *MINGW*|*MSYS*|*CYGWIN*) IS_WINDOWS=1;; esac

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)"
cd "$ROOT"
say "== AIPM FULL INIT @ $ROOT =="
say "[info] OS=$UNAME_S (IS_WINDOWS=$IS_WINDOWS)"

# -------------------------
# Win Git Bash npm wrapper
# -------------------------
if [ "$IS_WINDOWS" -eq 1 ]; then
  # Improves MSYS/pty behavior in many VS Code Git Bash cases
  export MSYS=enable_pcon
fi

run_npm() {
  if [ "$IS_WINDOWS" -eq 1 ]; then
    # Prefer winpty to provide a usable pseudo-tty for npm scripts under mintty/MSYS
    if command -v winpty >/dev/null 2>&1; then
      winpty npm.cmd "$@"
      return $?
    fi
    # Fallback: execute via PowerShell (bypasses Git Bash tty/stdi quirks)
    if command -v powershell.exe >/dev/null 2>&1; then
      local winpwd
      winpwd="$(pwd -W 2>/dev/null || cygpath -w "$PWD")"
      powershell.exe -NoProfile -ExecutionPolicy Bypass -Command \
        "Set-Location '$winpwd'; & npm.cmd @args" -- "$@"
      return $?
    fi
    # Last resort
    npm "$@"
  else
    npm "$@"
  fi
}

# -------------------------
# Step 0: toolchain checks
# -------------------------
PY=()
if have python3; then PY=(python3)
elif have python; then PY=(python)
elif have py; then PY=(py -3.11)
else
  say "[err] python not found. Install Python 3.11.x first."
  exit 1
fi

"${PY[@]}" - <<'PY'
import sys
maj, min_, mic = sys.version_info[:3]
if (maj, min_) != (3, 11):
    raise SystemExit(f"[err] Python {maj}.{min_}.{mic} detected; required 3.11.x (target 3.11.9).")
print(f"[ok] Python {maj}.{min_}.{mic}")
PY

if ! have node; then
  say "[err] node not found. Install Node 20.11.1 first."
  exit 1
fi
if [ "$IS_WINDOWS" -eq 1 ]; then
  if ! have npm.cmd; then
    say "[err] npm.cmd not found on PATH (Windows). Fix Node install/NVM symlink then re-run."
    exit 1
  fi
else
  if ! have npm; then
    say "[err] npm not found."
    exit 1
  fi
fi

want_node="20.11.1"

# Version checks (avoid Git Bash alias like: node='winpty node.exe' breaking $(...) captures)
NODE_V=""
if [ "$IS_WINDOWS" -eq 1 ] && command -v node.exe >/dev/null 2>&1; then
  NODE_V="$(node.exe -v 2>/dev/null | tr -d '\r' | tr -d 'v' || true)"
else
  NODE_V="$(node -v 2>/dev/null | tr -d '\r' | tr -d 'v' || true)"
fi

say "[info] node=v${NODE_V:-unknown}"
say "[info] npm version:"
run_npm -v | tr -d '\r' || true

# -------------------------
# Step 1: lock Node to 20.11.1
# -------------------------
if [ "${NODE_V:-}" != "$want_node" ]; then
  say "[warn] Node v${NODE_V:-unknown} != locked v$want_node"

  if have nvm; then
    say "[info] nvm found -> switching to $want_node"
    nvm install "$want_node"
    nvm use "$want_node"
  else
    if [ "$IS_WINDOWS" -eq 1 ]; then
      say "[err] nvm not found on Windows (nvm-windows missing). Install it, then reopen terminals:"
      say "      PowerShell: winget install -e --id CoreyButler.NVMforWindows"
      exit 2
    else
      if have curl; then
        say "[info] installing nvm (linux/mac) ..."
        export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
        mkdir -p "$NVM_DIR"
        curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
        # shellcheck disable=SC1090
        . "$NVM_DIR/nvm.sh"
        nvm install "$want_node"
        nvm use "$want_node"
      else
        say "[err] nvm not found and curl missing. Install Node v$want_node manually, then re-run."
        exit 2
      fi
    fi
  fi

  if [ "$IS_WINDOWS" -eq 1 ] && command -v node.exe >/dev/null 2>&1; then
    NODE_V="$(node.exe -v 2>/dev/null | tr -d '\r' | tr -d 'v' || true)"
  else
    NODE_V="$(node -v 2>/dev/null | tr -d '\r' | tr -d 'v' || true)"
  fi

  say "[info] node(after)=v${NODE_V:-unknown}"
  if [ "${NODE_V:-}" != "$want_node" ]; then
    say "[err] Failed to switch Node to v$want_node. Fix PATH/nvm then re-run."
    exit 2
  fi
else
  say "[ok] Node locked version satisfied: v$NODE_V"
fi

# -------------------------
# Step 2: create directories
# -------------------------
say "== step2: directories =="

need_dir "apps/api/src/app/core"
need_dir "apps/api/src/app/db"
need_dir "apps/api/src/app/modules/projects"
need_dir "apps/api/src/app/modules/series"
need_dir "apps/api/src/app/modules/shots"
need_dir "apps/api/src/app/modules/assets"
need_dir "apps/api/src/app/modules/characters"
need_dir "apps/api/src/app/modules/styles"
need_dir "apps/api/src/app/modules/promptpacks"
need_dir "apps/api/src/app/modules/runs"
need_dir "apps/api/src/app/modules/reviews"
need_dir "apps/api/src/app/modules/providers"
need_dir "apps/api/src/app/modules/exports"
need_dir "apps/api/src/app/modules/links"
need_dir "apps/api/src/app/workers"
need_dir "apps/api/src/tests"

need_dir "apps/web/src/app"
need_dir "apps/web/src/pages"
need_dir "apps/web/src/components"
need_dir "apps/web/src/api"
need_dir "apps/web/src/styles"

need_dir "contracts"
need_dir "scripts"
need_dir "docs"
need_dir "data/storage/assets"
need_dir "data/storage/thumbs"
need_dir "data/storage/exports"
need_dir "data/logs"
need_dir "tmp"

# -------------------------
# Step 3: root env + ignore
# -------------------------
say "== step3: root files =="

write_if_absent ".env.example" <<'EOT'
AIPM_ENV=local
AIPM_API_HOST=0.0.0.0
AIPM_API_PORT=7000
AIPM_WEB_PORT=2000

AIPM_DATABASE_URL=sqlite:///./data/app.db
AIPM_STORAGE_ROOT=./data/storage
AIPM_EXPORT_ROOT=./data/storage/exports
AIPM_THUMBS_ROOT=./data/storage/thumbs

AIPM_REQUEST_ID_HEADER=X-Request-Id
AIPM_PROVIDER_POLL_INTERVAL_SEC=2
AIPM_REVIEW_SAMPLING_RATE=0.05
AIPM_FFMPEG_PATH=ffmpeg

VITE_API_BASE_URL=http://localhost:7000
EOT

write_if_absent ".gitignore" <<'EOT'
**/__pycache__/
**/*.pyc
**/*.pyo
**/*.pyd
**/.mypy_cache/
**/.pytest_cache/
**/.ruff_cache/
**/.venv/

**/node_modules/
**/dist/
**/.vite/

data/
tmp/

.env
EOT

# -------------------------
# Step 4: API skeleton
# -------------------------
say "== step4: api skeleton =="

write_if_absent "apps/api/pyproject.toml" <<'EOT'
[build-system]
requires = ["setuptools==75.6.0", "wheel==0.45.1"]
build-backend = "setuptools.build_meta"

[project]
name = "aipm-api"
version = "0.0.0"
description = "AI Video & Image Production Manager API"
readme = "README.md"
requires-python = "==3.11.*"
dependencies = [
  "fastapi==0.115.6",
  "uvicorn==0.30.6",
  "sqlmodel==0.0.22",
  "alembic==1.13.3",
  "httpx==0.27.2",
  "cryptography==43.0.3",
  "pillow==10.4.0",
]

[project.optional-dependencies]
dev = [
  "pytest==8.3.3",
  "mypy==1.13.0",
  "ruff==0.7.3",
]

[tool.setuptools]
package-dir = {"" = "src"}

[tool.setuptools.packages.find]
where = ["src"]

[tool.ruff]
line-length = 100
target-version = "py311"

[tool.pytest.ini_options]
testpaths = ["src/tests"]
EOT

write_if_absent "apps/api/README.md" <<'EOT'
# AIPM API

Run:
- venv: python -m venv .venv
- install: pip install -e ".[dev]"
- dev: python -m uvicorn app.main:app --host 0.0.0.0 --port 7000 --reload
EOT

write_if_absent "apps/api/src/app/__init__.py" <<'EOT'
EOT
write_if_absent "apps/api/src/app/core/__init__.py" <<'EOT'
EOT

write_if_absent "apps/api/src/app/core/config.py" <<'EOT'
import os

def env(name: str, default: str | None = None) -> str | None:
    v = os.getenv(name)
    return v if v is not None else default

AIPM_ENV = env("AIPM_ENV", "local")
AIPM_DATABASE_URL = env("AIPM_DATABASE_URL", "sqlite:///./data/app.db")
AIPM_STORAGE_ROOT = env("AIPM_STORAGE_ROOT", "./data/storage")
AIPM_EXPORT_ROOT = env("AIPM_EXPORT_ROOT", "./data/storage/exports")
AIPM_THUMBS_ROOT = env("AIPM_THUMBS_ROOT", "./data/storage/thumbs")
REQUEST_ID_HEADER = env("AIPM_REQUEST_ID_HEADER", "X-Request-Id") or "X-Request-Id"
EOT

write_if_absent "apps/api/src/app/core/request_id.py" <<'EOT'
import secrets
from fastapi import Request
from .config import REQUEST_ID_HEADER

_ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

def new_request_id() -> str:
    return "".join(secrets.choice(_ALPHABET) for _ in range(26))

def get_or_create_request_id(request: Request) -> str:
    rid = getattr(request.state, "request_id", None)
    if rid:
        return rid
    incoming = request.headers.get(REQUEST_ID_HEADER)
    rid = incoming.strip() if incoming else new_request_id()
    request.state.request_id = rid
    return rid
EOT

write_if_absent "apps/api/src/app/core/logging.py" <<'EOT'
import logging
import os

def configure_logging() -> None:
    level = os.getenv("AIPM_LOG_LEVEL", "INFO").upper()
    logging.basicConfig(level=level, format="%(asctime)s %(levelname)s %(name)s %(message)s")

def get_logger(name: str) -> logging.Logger:
    return logging.getLogger(name)
EOT

write_if_absent "apps/api/src/app/main.py" <<'EOT'
from fastapi import FastAPI, Request, HTTPException
from fastapi.responses import JSONResponse
from fastapi.exceptions import RequestValidationError

from .core.request_id import get_or_create_request_id
from .core.config import REQUEST_ID_HEADER
from .core.logging import configure_logging, get_logger

configure_logging()
log = get_logger("aipm")

app = FastAPI(title="AIPM API", version="0.1.0")

@app.middleware("http")
async def request_id_middleware(request: Request, call_next):
    rid = get_or_create_request_id(request)
    response = await call_next(request)
    response.headers[REQUEST_ID_HEADER] = rid
    return response

def _err(code: str, message: str, request_id: str, details):
    return {"error": {"code": code, "message": message, "request_id": request_id, "details": details}}

@app.exception_handler(HTTPException)
async def http_exc(request: Request, exc: HTTPException):
    rid = get_or_create_request_id(request)
    code = "unauthorized" if exc.status_code == 401 else \
           "not_found" if exc.status_code == 404 else \
           "conflict" if exc.status_code == 409 else "server_error"
    return JSONResponse(status_code=exc.status_code, content=_err(code, str(exc.detail), rid, None))

@app.exception_handler(RequestValidationError)
async def validation_exc(request: Request, exc: RequestValidationError):
    rid = get_or_create_request_id(request)
    return JSONResponse(status_code=422, content=_err("validation", "Validation Error", rid, exc.errors()))

@app.exception_handler(Exception)
async def unhandled_exc(request: Request, exc: Exception):
    rid = get_or_create_request_id(request)
    log.exception("unhandled_error request_id=%s path=%s", rid, request.url.path)
    return JSONResponse(status_code=500, content=_err("server_error", "Internal Server Error", rid, None))

@app.get("/health")
def health():
    return {"ok": True}
EOT

write_if_absent "apps/api/src/tests/test_health.py" <<'EOT'
from fastapi.testclient import TestClient
from app.main import app

def test_health():
    c = TestClient(app)
    r = c.get("/health")
    assert r.status_code == 200
    assert r.json().get("ok") is True
EOT

# -------------------------
# Step 5: WEB skeleton
# -------------------------
say "== step5: web skeleton =="

write_if_absent "apps/web/package.json" <<'EOT'
{
  "name": "aipm-web",
  "private": true,
  "version": "0.0.0",
  "type": "module",
  "scripts": {
    "dev": "vite",
    "build": "vite build",
    "preview": "vite preview",
    "gen:api": "node ./src/api/gen-openapi-types.mjs"
  },
  "dependencies": {
    "react": "18.2.0",
    "react-dom": "18.2.0",
    "react-router-dom": "6.26.2",
    "swr": "2.2.5",
    "zod": "3.23.8"
  },
  "devDependencies": {
    "@types/react": "18.3.12",
    "@types/react-dom": "18.3.1",
    "@vitejs/plugin-react": "4.3.4",
    "autoprefixer": "10.4.20",
    "openapi-typescript": "7.5.2",
    "postcss": "8.4.49",
    "tailwindcss": "3.4.15",
    "typescript": "5.6.3",
    "vite": "5.4.10"
  }
}
EOT

write_if_absent "apps/web/index.html" <<'EOT'
<!doctype html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>AIPM</title>
  </head>
  <body>
    <div id="root"></div>
    <script type="module" src="/src/main.tsx"></script>
  </body>
</html>
EOT

write_if_absent "apps/web/vite.config.ts" <<'EOT'
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig({
  plugins: [react()],
  server: { host: "0.0.0.0", port: 2000 }
});
EOT

write_if_absent "apps/web/tsconfig.json" <<'EOT'
{
  "compilerOptions": {
    "target": "ES2022",
    "useDefineForClassFields": true,
    "lib": ["ES2022", "DOM", "DOM.Iterable"],
    "module": "ESNext",
    "skipLibCheck": true,
    "moduleResolution": "Bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "noEmit": true,
    "jsx": "react-jsx",
    "strict": true,
    "types": ["vite/client"]
  },
  "include": ["src"]
}
EOT

write_if_absent "apps/web/tailwind.config.js" <<'EOT'
/** @type {import('tailwindcss').Config} */
export default {
  content: ["./index.html", "./src/**/*.{ts,tsx}"],
  theme: { extend: {} },
  plugins: []
};
EOT

write_if_absent "apps/web/postcss.config.js" <<'EOT'
export default { plugins: { tailwindcss: {}, autoprefixer: {} } };
EOT

write_if_absent "apps/web/src/styles/index.css" <<'EOT'
@tailwind base;
@tailwind components;
@tailwind utilities;

:root { color-scheme: light; }
body { margin: 0; font-family: ui-sans-serif, system-ui, -apple-system, Segoe UI, Roboto, Helvetica, Arial; }
EOT

write_if_absent "apps/web/src/main.tsx" <<'EOT'
import React from "react";
import ReactDOM from "react-dom/client";
import { BrowserRouter } from "react-router-dom";
import App from "./app/App";
import "./styles/index.css";

ReactDOM.createRoot(document.getElementById("root")!).render(
  <React.StrictMode>
    <BrowserRouter>
      <App />
    </BrowserRouter>
  </React.StrictMode>
);
EOT

write_if_absent "apps/web/src/app/App.tsx" <<'EOT'
import { Link, Route, Routes } from "react-router-dom";
import Home from "../pages/Home";

export default function App() {
  return (
    <div className="min-h-screen">
      <header className="border-b">
        <div className="mx-auto max-w-5xl px-4 py-3 flex items-center gap-4">
          <div className="font-semibold">AIPM</div>
          <nav className="text-sm flex gap-3">
            <Link className="hover:underline" to="/">Home</Link>
          </nav>
          <div className="ml-auto text-xs opacity-70">WEB:2000 · API:7000</div>
        </div>
      </header>
      <main className="mx-auto max-w-5xl px-4 py-6">
        <Routes>
          <Route path="/" element={<Home />} />
        </Routes>
      </main>
    </div>
  );
}
EOT

write_if_absent "apps/web/src/pages/Home.tsx" <<'EOT'
export default function Home() {
  return (
    <div className="space-y-3">
      <h1 className="text-xl font-semibold">AIPM – Bootstrap OK</h1>
      <p className="text-sm opacity-80">
        Minimal UI shell. Next steps will add domain pages and typed API client generation.
      </p>
      <div className="rounded-lg border p-4 text-sm">
        <div className="font-medium mb-2">Smoke checklist</div>
        <ul className="list-disc pl-5 space-y-1">
          <li>API: GET /health returns {"{ ok: true }"}</li>
          <li>WEB: loads this page</li>
        </ul>
      </div>
    </div>
  );
}
EOT

write_if_absent "apps/web/src/api/gen-openapi-types.mjs" <<'EOT'
import fs from "node:fs";
import path from "node:path";

const API = process.env.VITE_API_BASE_URL || "http://localhost:7000";
const outFile = path.resolve("src/api/schema.d.ts");

const res = await fetch(`${API}/openapi.json`);
if (!res.ok) {
  console.error(`[err] failed to fetch openapi: ${res.status} ${res.statusText}`);
  process.exit(1);
}
const schema = await res.json();

const { default: openapiTS } = await import("openapi-typescript");
const dts = await openapiTS(schema, { exportType: true });

fs.mkdirSync(path.dirname(outFile), { recursive: true });
fs.writeFileSync(outFile, dts);
console.log(`[ok] wrote: ${outFile}`);
EOT

# -------------------------
# Step 6: scripts + docker
# -------------------------
say "== step6: scripts + docker =="

write_if_absent "contracts/openapi.lock.yaml" <<'EOT'
{}
EOT

write_if_absent "scripts/export_openapi.sh" <<'EOT'
#!/usr/bin/env bash
set -euo pipefail
API_URL="${API_URL:-http://localhost:7000}"
OUT="${OUT:-contracts/openapi.lock.yaml}"
command -v curl >/dev/null 2>&1 || { echo "[err] curl not found"; exit 1; }
mkdir -p "$(dirname "$OUT")"
echo "[info] fetching: ${API_URL}/openapi.json"
curl -fsS "${API_URL}/openapi.json" > "${OUT}"
echo "[ok] wrote: ${OUT}"
EOT
chmod_maybe "scripts/export_openapi.sh"

# dev_up.sh: Windows Git Bash also uses winpty npm.cmd
write_if_absent "scripts/dev_up.sh" <<'EOT'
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
EOT
chmod_maybe "scripts/dev_up.sh"

write_if_absent "scripts/docker_up.sh" <<'EOT'
#!/usr/bin/env bash
set -euo pipefail
docker compose up --build
EOT
chmod_maybe "scripts/docker_up.sh"

write_if_absent "docker-compose.yml" <<'EOT'
services:
  api:
    build:
      context: ./apps/api
    working_dir: /app
    environment:
      - AIPM_ENV=local
      - AIPM_API_HOST=0.0.0.0
      - AIPM_API_PORT=7000
      - AIPM_DATABASE_URL=sqlite:///./data/app.db
      - AIPM_STORAGE_ROOT=./data/storage
      - AIPM_EXPORT_ROOT=./data/storage/exports
      - AIPM_THUMBS_ROOT=./data/storage/thumbs
      - AIPM_REQUEST_ID_HEADER=X-Request-Id
      - AIPM_PROVIDER_POLL_INTERVAL_SEC=2
      - AIPM_REVIEW_SAMPLING_RATE=0.05
      - AIPM_FFMPEG_PATH=ffmpeg
    ports:
      - "7000:7000"
    volumes:
      - ./apps/api:/app
      - ./data:/app/data
      - ./tmp:/app/tmp
    command: ["python","-m","uvicorn","app.main:app","--host","0.0.0.0","--port","7000","--reload"]

  web:
    build:
      context: ./apps/web
    working_dir: /app
    environment:
      - VITE_API_BASE_URL=http://localhost:7000
    ports:
      - "2000:2000"
    volumes:
      - ./apps/web:/app
    command: ["npm","run","dev","--","--host","0.0.0.0","--port","2000"]
    depends_on:
      - api
EOT

write_if_absent "apps/api/Dockerfile" <<'EOT'
FROM python:3.11.9-slim
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PIP_DISABLE_PIP_VERSION_CHECK=1
COPY pyproject.toml /app/pyproject.toml
COPY src /app/src
RUN python -m pip install --upgrade pip && pip install -e ".[dev]"
EXPOSE 7000
CMD ["python","-m","uvicorn","app.main:app","--host","0.0.0.0","--port","7000"]
EOT

write_if_absent "apps/web/Dockerfile" <<'EOT'
FROM node:20.11.1-alpine
WORKDIR /app
COPY package.json package-lock.json* /app/
RUN npm install
COPY . /app
EXPOSE 2000
CMD ["npm","run","dev","--","--host","0.0.0.0","--port","2000"]
EOT

# -------------------------
# Step 7: install deps + smoke gates
# -------------------------
say "== step7: install deps + smoke =="

# API venv
VENV="apps/api/.venv"
if [ ! -d "$VENV" ]; then
  say "[info] creating venv: $VENV"
  "${PY[@]}" -m venv "$VENV"
else
  say "[ok] venv exists: $VENV"
fi

# shellcheck disable=SC1090
if [ -f "$VENV/Scripts/activate" ]; then
  source "$VENV/Scripts/activate"
else
  source "$VENV/bin/activate"
fi

python -m pip install --upgrade pip >/dev/null
( cd apps/api && python -m pip install -e ".[dev]" )

# WEB install (stable across Windows Git Bash + Linux)
# - default: keep package-lock.json if exists, use npm ci
# - optional clean: CLEAN_WEB=1 bash ./.init.sh
(
  cd apps/web

  # isolate npm cache inside repo to avoid global/cache-path oddities
  CACHE_DIR="$ROOT/.npm-cache"
  mkdir -p "$CACHE_DIR"

  if [ "${CLEAN_WEB:-0}" = "1" ]; then
    say "[info] CLEAN_WEB=1 -> removing node_modules (Windows may take time)"
    rm -rf node_modules >/dev/null 2>&1 || true
    if [ -d node_modules ] && [ "$IS_WINDOWS" -eq 1 ] && have cmd.exe; then
      cmd.exe /c "rmdir /s /q node_modules" >/dev/null 2>&1 || true
    fi
  fi

  if [ -f package-lock.json ]; then
    run_npm --cache "$CACHE_DIR" ci --no-audit --no-fund
  else
    run_npm --cache "$CACHE_DIR" install --no-audit --no-fund
  fi
)

# Smoke: API pytest
( cd apps/api && python -m pytest -q )
say "[ok] api pytest passed"

# Smoke: WEB build (Windows Git Bash uses wrapper)
( cd apps/web && run_npm run build )
say "[ok] web build passed"

# Smoke: /health + export openapi lock (prefer curl; PowerShell fallback on Windows)
if [ -x "scripts/export_openapi.sh" ]; then
  API_PID=""
  cleanup(){ [ -n "${API_PID:-}" ] && kill "$API_PID" >/dev/null 2>&1 || true; }
  trap cleanup EXIT INT TERM

  ( cd apps/api && python -m uvicorn app.main:app --host 127.0.0.1 --port 7000 ) &
  API_PID="$!"

  ok=0
  if have curl; then
    for i in $(seq 1 100); do
      curl -fsS "http://localhost:7000/health" >/dev/null 2>&1 && { ok=1; break; }
      sleep 0.25
    done
  elif [ "$IS_WINDOWS" -eq 1 ] && have powershell.exe; then
    for i in $(seq 1 100); do
      powershell.exe -NoProfile -ExecutionPolicy Bypass -Command \
        "try { (Invoke-RestMethod -UseBasicParsing http://localhost:7000/health).ok | Out-Null; exit 0 } catch { exit 1 }" \
        >/dev/null 2>&1 && { ok=1; break; }
      sleep 0.25
    done
  fi

  if [ "$ok" -eq 1 ]; then
    bash ./scripts/export_openapi.sh
    say "[ok] exported: contracts/openapi.lock.yaml"
  else
    say "[warn] API health check not confirmed (port 7000 busy?). Skipping openapi export."
  fi
else
  say "[skip] scripts/export_openapi.sh not executable"
fi

say "== DONE =="
say "Next:"
say "  Local dev (api+web): bash ./scripts/dev_up.sh"
say "  Docker dev:          docker compose up --build"
