#!/usr/bin/env bash
set -euo pipefail

# Inbox Zero local setup helper
# Based on README.md local development flow (pnpm local:start)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

START_APP=true
APP_PORT="3000"
BACKEND="auto" # auto|docker|native

usage() {
  cat <<'USAGE'
Inbox Zero - Local Setup Script

Usage:
  ./guide/local-setup.sh [options]

Options:
  --no-start            Install/check prerequisites only; do not start local dev
  --port <port>         App port for pnpm local:start (default: 3000)
  --backend <mode>      Backend for local:start: auto|docker|native (default: auto)
  -h, --help            Show this help message

What this script does:
  1. Verifies prerequisites (Node 24, pnpm, git, backend tools)
  2. Runs `pnpm install` in the repository root
  3. Starts local emulated dev via `pnpm local:start` (unless --no-start)

Notes:
  - This uses the README-recommended local emulated environment.
  - No OAuth/AI provider keys are required for local:start mode.
  - Press Ctrl+C to stop the local dev server when running.
USAGE
}

log() { printf "\n[setup] %s\n" "$*"; }
warn() { printf "\n[setup][warn] %s\n" "$*" >&2; }
err() { printf "\n[setup][error] %s\n" "$*" >&2; }

have_cmd() { command -v "$1" >/dev/null 2>&1; }

require_arg() {
  local opt="$1"
  local val="${2:-}"
  if [[ -z "$val" || "$val" == --* ]]; then
    err "Missing value for ${opt}"
    usage
    exit 1
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-start)
      START_APP=false
      shift
      ;;
    --port)
      require_arg "$1" "${2:-}"
      APP_PORT="$2"
      shift 2
      ;;
    --backend)
      require_arg "$1" "${2:-}"
      BACKEND="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      err "Unknown option: $1"
      usage
      exit 1
      ;;
  esac
done

if [[ ! "$APP_PORT" =~ ^[0-9]+$ ]] || (( APP_PORT < 1 || APP_PORT > 65535 )); then
  err "--port must be an integer between 1 and 65535"
  exit 1
fi

if [[ "$BACKEND" != "auto" && "$BACKEND" != "docker" && "$BACKEND" != "native" ]]; then
  err "--backend must be one of: auto, docker, native"
  exit 1
fi

log "Repository root: ${REPO_ROOT}"
cd "$REPO_ROOT"

if [[ ! -f "package.json" || ! -f "README.md" ]]; then
  err "This script must be inside the Inbox Zero repository (missing package.json/README.md at repo root)."
  exit 1
fi

# OS check
OS_NAME="$(uname -s || echo unknown)"
case "$OS_NAME" in
  Linux|Darwin) ;;
  *)
    warn "Detected OS '${OS_NAME}'. README recommends macOS or Linux (Windows via WSL)."
    ;;
esac

# Node check
if ! have_cmd node; then
  err "Node.js is not installed. Install Node.js 24.x (see README prerequisites)."
  exit 1
fi

NODE_VERSION_RAW="$(node -v)"
NODE_MAJOR="$(node -p "process.versions.node.split('.')[0]")"
if [[ "$NODE_MAJOR" != "24" ]]; then
  err "Node.js 24.x is required (found ${NODE_VERSION_RAW}). Please switch to Node 24."
  exit 1
fi
log "Node.js version OK: ${NODE_VERSION_RAW}"

# pnpm check (try corepack if missing)
if ! have_cmd pnpm; then
  if have_cmd corepack; then
    log "pnpm not found. Attempting to enable Corepack and activate pinned pnpm..."
    corepack enable || true
    corepack prepare pnpm@12.18.0 --activate || true
  fi
fi

if ! have_cmd pnpm; then
  err "pnpm is not available. Install/activate pnpm (recommended: corepack enable && corepack prepare pnpm@12.18.0 --activate)."
  exit 1
fi

PNPM_VERSION="$(pnpm -v || true)"
log "pnpm version: ${PNPM_VERSION}"

# git check (helpful for repo operations)
if ! have_cmd git; then
  warn "git is not installed. It is recommended for development workflows."
fi

# Backend preflight checks (local:start also validates, but this gives earlier feedback)
check_docker() {
  if ! have_cmd docker; then
    return 1
  fi
  if ! docker compose version >/dev/null 2>&1; then
    return 1
  fi
  if ! docker info >/dev/null 2>&1; then
    return 1
  fi
  return 0
}

check_native() {
  have_cmd initdb && have_cmd postgres && have_cmd redis-server
}

case "$BACKEND" in
  docker)
    log "Checking Docker backend prerequisites..."
    if ! have_cmd docker; then
      err "Docker is required for --backend docker but was not found."
      exit 1
    fi
    if ! docker compose version >/dev/null 2>&1; then
      err "Docker Compose is required (docker compose version failed)."
      exit 1
    fi
    if ! docker info >/dev/null 2>&1; then
      err "Docker daemon is not running or not accessible. Start Docker Desktop and retry."
      exit 1
    fi
    log "Docker backend looks ready."
    ;;
  native)
    log "Checking native backend prerequisites (initdb, postgres, redis-server)..."
    if ! check_native; then
      err "Native backend requires initdb, postgres, and redis-server on PATH."
      err "On macOS: brew install postgresql@16 redis"
      exit 1
    fi
    log "Native backend tools found."
    ;;
  auto)
    log "Checking local dev backend availability (auto mode)..."
    if check_native; then
      log "Native PostgreSQL/Redis tools detected (local:start may choose native)."
    elif check_docker; then
      log "Docker backend detected."
    else
      warn "Neither native PostgreSQL/Redis tools nor a ready Docker backend were detected."
      warn "Install Docker Desktop (with Compose) OR native PostgreSQL+Redis before starting local dev."
      warn "On macOS (native): brew install postgresql@16 redis"
    fi
    ;;
esac

# Install dependencies
log "Installing dependencies (pnpm install)..."
pnpm install

log "Setup completed successfully."

if [[ "$START_APP" == false ]]; then
  log "--no-start selected. Skipping app startup."
  log "To start local dev later: pnpm local:start --port ${APP_PORT} --backend ${BACKEND}"
  exit 0
fi

log "Starting Inbox Zero local emulated environment..."
log "Command: pnpm local:start --port ${APP_PORT} --backend ${BACKEND}"
log "Open http://localhost:${APP_PORT}/mail when ready."
log "Demo logins: developer@example.com (Google) / developer@outlook.test (Microsoft)"
log "Press Ctrl+C to stop."

exec pnpm local:start --port "$APP_PORT" --backend "$BACKEND"
