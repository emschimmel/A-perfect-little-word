#!/usr/bin/env bash
set -euo pipefail

# Daily/cron wrapper for server web-frontend sync.
# Intended for the Linux/LAN server host only.
#
# HARD RULE:
# - This laptop owns the macOS frontend (App/). This server sync must NEVER touch App/.
# - Server only updates WebClient/ (and WebServer/ only when strictly required).
#
# Suggested cron (end of day, 23:30):
#   30 23 * * * /path/to/A-perfect-little-word/scripts/server-sync-web-frontend-daily.sh >> "$HOME/.local/state/aplw-web-sync/cron.log" 2>&1

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="${APLW_WEB_SYNC_LOG_DIR:-$HOME/.local/state/aplw-web-sync}"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/sync-$(date +%Y-%m-%d).log"
LOCK_FILE="$LOG_DIR/sync.lock"

# Ensure common local bin locations are visible in cron's minimal environment.
export PATH="$HOME/.local/bin:$HOME/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

{
  echo "==== $(date -Iseconds) APLW web frontend sync start ===="
  echo "repo: $ROOT"
  echo "host: $(hostname)"
} >> "$LOG_FILE"

run_sync() {
  cd "$ROOT"
  export APLW_FRONTEND_ROLE=server
  # Automated guardrails: enforce repo hooks and non-interactive defaults.
  git config core.hooksPath scripts/git-hooks >/dev/null 2>&1 || true
  export OPENCODE_RUN_ARGS="${OPENCODE_RUN_ARGS:---auto}"
  git pull --ff-only >> "$LOG_FILE" 2>&1 || true
  ./scripts/server-sync-web-frontend.sh --repeat --current --no-pull --allow-dirty --max-runs "${APLW_WEB_SYNC_MAX_RUNS:-20}" >> "$LOG_FILE" 2>&1
  echo "==== $(date -Iseconds) APLW web frontend sync done ====" >> "$LOG_FILE"
}

if command -v flock >/dev/null 2>&1; then
  exec 9>"$LOCK_FILE"
  if ! flock -n 9; then
    echo "==== $(date -Iseconds) APLW web frontend sync skipped (already running) ====" >> "$LOG_FILE"
    exit 0
  fi
  run_sync
else
  # Fallback without flock: best-effort lock dir.
  if ! mkdir "$LOCK_FILE.dir" 2>/dev/null; then
    echo "==== $(date -Iseconds) APLW web frontend sync skipped (already running) ====" >> "$LOG_FILE"
    exit 0
  fi
  trap 'rmdir "$LOCK_FILE.dir" 2>/dev/null || true' EXIT
  run_sync
fi
