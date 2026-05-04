#!/usr/bin/env bash
set -Eeuo pipefail

# Veridian cloud bootstrap
# - Installs dependencies deterministically
# - Retries transient network failures
# - Skips install when lockfile hash hasn't changed

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

STATE_DIR="${ROOT_DIR}/.cache/bootstrap"
LOCK_HASH_FILE="${STATE_DIR}/package-lock.sha256"
mkdir -p "$STATE_DIR"

log() { printf '[setup] %s\n' "$*"; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    log "Missing required command: $1"
    exit 1
  }
}

retry() {
  local attempts="$1"; shift
  local n=1
  until "$@"; do
    if (( n >= attempts )); then
      return 1
    fi
    log "Command failed (attempt $n/$attempts). Retrying in $((n*2))s..."
    sleep $((n * 2))
    n=$((n + 1))
  done
}

require_cmd node
require_cmd npm

if [[ ! -f package.json ]]; then
  log "package.json not found in ${ROOT_DIR}"
  exit 1
fi

if [[ -f package-lock.json ]]; then
  CURRENT_HASH="$(sha256sum package-lock.json | awk '{print $1}')"
  PREV_HASH="$(cat "$LOCK_HASH_FILE" 2>/dev/null || true)"
  if [[ -d node_modules && "$CURRENT_HASH" == "$PREV_HASH" ]]; then
    log "Dependencies already current (lockfile unchanged). Skipping install."
  else
    log "Installing dependencies from lockfile with npm ci..."
    retry 3 npm ci --no-audit --no-fund
    printf '%s' "$CURRENT_HASH" > "$LOCK_HASH_FILE"
  fi
else
  log "No package-lock.json found; running npm install..."
  retry 3 npm install --no-audit --no-fund
fi

log "Bootstrap complete."
