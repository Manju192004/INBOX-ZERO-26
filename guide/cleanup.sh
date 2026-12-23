#!/usr/bin/env bash
set -euo pipefail

# Inbox Zero local cleanup helper
# Cleans local dev artifacts created by pnpm local:start / general development.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

YES=false
DO_LOCAL_STATE=false
DO_DOCKER_LOCAL=false
DO_DOCKER_COMPOSE_LOCAL=false
DO_BUILD_CACHE=false
DO_NODE_MODULES=false
DO_ALL=false

usage() {
  cat <<'USAGE'
Inbox Zero - Local Cleanup Script

Usage:
  ./guide/cleanup.sh [options]

Options:
  --local-state           Remove .context/local-dev (local emulated DB/state/secrets)
  --docker-local          Stop/remove Docker resources for this checkout's pnpm local:start Docker backend
  --docker-compose-local  Run `docker compose -f docker/docker-compose.local.yml down` (local docker stack)
  --build-cache           Remove build caches (.next, .turbo)
  --node-modules          Remove node_modules (root/apps/web/packages) - requires reinstall
  --all                   Select all cleanup actions above
  --yes                   Do not prompt for confirmation (use with care)
  -h, --help              Show this help

Default behavior (no action flags):
  Runs in interactive mode and asks what to clean.

Safety notes:
  - This script does NOT touch your source code.
  - It may delete local DB data/state depending on selected options.
  - Docker volume removal only targets the checkout-specific local:start project unless you choose otherwise.
USAGE
}

log() { printf "\n[cleanup] %s\n" "$*"; }
warn() { printf "\n[cleanup][warn] %s\n" "$*" >&2; }
err() { printf "\n[cleanup][error] %s\n" "$*" >&2; }
have_cmd() { command -v "$1" >/dev/null 2>&1; }

confirm() {
  local prompt="$1"
  if [[ "$YES" == true ]]; then
    return 0
  fi
  local reply
  read -r -p "$prompt [y/N]: " reply
  [[ "$reply" =~ ^[Yy]$ ]]
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --local-state) DO_LOCAL_STATE=true; shift ;;
    --docker-local) DO_DOCKER_LOCAL=true; shift ;;
    --docker-compose-local) DO_DOCKER_COMPOSE_LOCAL=true; shift ;;
    --build-cache) DO_BUILD_CACHE=true; shift ;;
    --node-modules) DO_NODE_MODULES=true; shift ;;
    --all) DO_ALL=true; shift ;;
    --yes) YES=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *)
      err "Unknown option: $1"
      usage
      exit 1
      ;;
  esac
done

if [[ "$DO_ALL" == true ]]; then
  DO_LOCAL_STATE=true
  DO_DOCKER_LOCAL=true
  DO_DOCKER_COMPOSE_LOCAL=true
  DO_BUILD_CACHE=true
  DO_NODE_MODULES=true
fi

cd "$REPO_ROOT"

if [[ ! -f "package.json" || ! -f "README.md" ]]; then
  err "This script must be inside the Inbox Zero repository (missing package.json/README.md at repo root)."
  exit 1
fi

log "Repository root: ${REPO_ROOT}"

# Interactive mode when no actions selected
if [[ "$DO_LOCAL_STATE" == false && "$DO_DOCKER_LOCAL" == false && "$DO_DOCKER_COMPOSE_LOCAL" == false && "$DO_BUILD_CACHE" == false && "$DO_NODE_MODULES" == false ]]; then
  log "No cleanup options selected. Entering interactive mode."
  if confirm "Remove local emulated state (.context/local-dev)?"; then DO_LOCAL_STATE=true; fi
  if confirm "Stop/remove Docker resources for this checkout's local:start project?"; then DO_DOCKER_LOCAL=true; fi
  if confirm "Run docker compose down for docker/docker-compose.local.yml (if used)?"; then DO_DOCKER_COMPOSE_LOCAL=true; fi
  if confirm "Remove build caches (apps/web/.next, .turbo)?"; then DO_BUILD_CACHE=true; fi
  if confirm "Remove node_modules folders (requires pnpm install afterwards)?"; then DO_NODE_MODULES=true; fi
fi

if [[ "$DO_LOCAL_STATE" == false && "$DO_DOCKER_LOCAL" == false && "$DO_DOCKER_COMPOSE_LOCAL" == false && "$DO_BUILD_CACHE" == false && "$DO_NODE_MODULES" == false ]]; then
  log "Nothing selected. Exiting."
  exit 0
fi

log "Planned actions:"
[[ "$DO_LOCAL_STATE" == true ]] && echo "  - Remove .context/local-dev"
[[ "$DO_DOCKER_LOCAL" == true ]] && echo "  - Stop/remove checkout-specific local:start Docker compose project + volume"
[[ "$DO_DOCKER_COMPOSE_LOCAL" == true ]] && echo "  - docker compose -f docker/docker-compose.local.yml down"
[[ "$DO_BUILD_CACHE" == true ]] && echo "  - Remove apps/web/.next and .turbo"
[[ "$DO_NODE_MODULES" == true ]] && echo "  - Remove node_modules (root/apps/web/packages where present)"

if ! confirm "Proceed with the selected cleanup actions?"; then
  log "Cancelled."
  exit 0
fi

# Compute local:start docker project name (same logic as apps/web/scripts/local-dev.ts)
local_start_project_name() {
  local hash=""
  if have_cmd node; then
    hash="$(node -e "const crypto=require('crypto'); const root=process.argv[1]; process.stdout.write(crypto.createHash('sha256').update(root).digest('hex').slice(0,12));" "$REPO_ROOT" 2>/dev/null || true)"
  elif have_cmd python3; then
    hash="$(python3 - "$REPO_ROOT" <<'PY'
import hashlib, sys
print(hashlib.sha256(sys.argv[1].encode()).hexdigest()[:12], end='')
PY
)" || true
  elif have_cmd shasum; then
    hash="$(printf '%s' "$REPO_ROOT" | shasum -a 256 | awk '{print substr($1,1,12)}')"
  fi
  if [[ -n "$hash" ]]; then
    printf 'inboxzero-local-%s' "$hash"
  fi
}

if [[ "$DO_DOCKER_LOCAL" == true ]]; then
  if have_cmd docker && docker compose version >/dev/null 2>&1; then
    PROJECT_NAME="$(local_start_project_name || true)"
    if [[ -n "$PROJECT_NAME" ]]; then
      log "Stopping local:start Docker project: ${PROJECT_NAME}"
      if docker compose -p "$PROJECT_NAME" -f docker-compose.local.yml ps >/dev/null 2>&1; then
        docker compose -p "$PROJECT_NAME" -f docker-compose.local.yml down -v --remove-orphans || warn "Failed to fully remove ${PROJECT_NAME} (it may not exist)."
      else
        # Still attempt down; project may exist with stopped containers
        docker compose -p "$PROJECT_NAME" -f docker-compose.local.yml down -v --remove-orphans || warn "No removable resources found for ${PROJECT_NAME}."
      fi
    else
      warn "Could not compute local:start Docker project name. Skipping automatic project cleanup."
      warn "You can inspect projects manually with: docker compose ls"
    fi
  else
    warn "Docker/docker compose not available. Skipping local:start Docker cleanup."
  fi
fi

if [[ "$DO_DOCKER_COMPOSE_LOCAL" == true ]]; then
  if have_cmd docker && docker compose version >/dev/null 2>&1; then
    if [[ -f "docker/docker-compose.local.yml" ]]; then
      log "Running: docker compose -f docker/docker-compose.local.yml down"
      docker compose -f docker/docker-compose.local.yml down || warn "docker/docker-compose.local.yml down failed (stack may not be running)."
    else
      warn "docker/docker-compose.local.yml not found. Skipping."
    fi
  else
    warn "Docker/docker compose not available. Skipping docker/docker-compose.local.yml cleanup."
  fi
fi

remove_path() {
  local target="$1"
  if [[ -e "$target" || -L "$target" ]]; then
    log "Removing ${target}"
    rm -rf -- "$target"
  else
    log "Not found (skipping): ${target}"
  fi
}

if [[ "$DO_LOCAL_STATE" == true ]]; then
  remove_path ".context/local-dev"
fi

if [[ "$DO_BUILD_CACHE" == true ]]; then
  remove_path "apps/web/.next"
  remove_path ".turbo"
  # common package-local build caches (safe to remove)
  remove_path "apps/web/.next-dev"
fi

if [[ "$DO_NODE_MODULES" == true ]]; then
  log "Removing node_modules folders (this can take a moment)..."
  # Remove root and workspace node_modules folders. Keep it targeted.
  remove_path "node_modules"
  remove_path "apps/web/node_modules"
  # remove node_modules in packages/apps subfolders where present
  while IFS= read -r -d '' dir; do
    # avoid re-printing the ones already removed
    case "$dir" in
      ./node_modules|./apps/web/node_modules) continue ;;
    esac
    log "Removing ${dir#./}"
    rm -rf -- "$dir"
  done < <(find ./apps ./packages -type d -name node_modules -prune -print0 2>/dev/null || true)
fi

log "Cleanup complete."
if [[ "$DO_NODE_MODULES" == true ]]; then
  log "Dependencies were removed. Reinstall with: pnpm install"
fi
if [[ "$DO_LOCAL_STATE" == true || "$DO_DOCKER_LOCAL" == true ]]; then
  log "To start fresh local dev: pnpm local:start (or ./guide/local-setup.sh)"
fi
