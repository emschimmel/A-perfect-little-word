#!/usr/bin/env bash
set -euo pipefail

# Repeated server web-frontend sync for large catch-ups.
# Runs the sync script multiple times until no web changes are produced.
#
# Use on Linux server only. App/ remains Mac-owned and must never be touched.
#
# Example:
#   APLW_FRONTEND_ROLE=server OPENCODE_RUN_ARGS="--auto" \
#     ./scripts/server-sync-web-frontend-repeat.sh --no-pull --current --allow-dirty

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAX_RUNS="${APLW_WEB_SYNC_MAX_RUNS:-20}"
SLEEP_SECONDS="${APLW_WEB_SYNC_SLEEP_SECONDS:-5}"
RUN=1

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  cat <<'USAGE'
Usage: APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend-repeat.sh [sync-script args...]

Repeats scripts/server-sync-web-frontend.sh until it reports no web frontend
changes to commit, or until APLW_WEB_SYNC_MAX_RUNS is reached (default: 20).

Environment:
  APLW_WEB_SYNC_MAX_RUNS      Max runs (default: 20)
  APLW_WEB_SYNC_SLEEP_SECONDS Pause between runs (default: 5)
  OPENCODE_RUN_ARGS           Passed through to sync script (e.g. --auto for V1)

Recommended for large catch-up:
  APLW_FRONTEND_ROLE=server OPENCODE_RUN_ARGS="--auto" \
    ./scripts/server-sync-web-frontend-repeat.sh --no-pull --current --allow-dirty
USAGE
  exit 0
fi

while [[ "$RUN" -le "$MAX_RUNS" ]]; do
  echo "==> Repeat sync run $RUN/$MAX_RUNS"
  LOG="$(mktemp "${TMPDIR:-/tmp}/aplw-web-sync-run.XXXXXX")"
  set +e
  "$ROOT/scripts/server-sync-web-frontend.sh" "$@" 2>&1 | tee "$LOG"
  STATUS=${PIPESTATUS[0]}
  set -e

  if grep -q "No web frontend changes to commit\." "$LOG"; then
    rm -f "$LOG"
    echo "==> No web frontend changes produced; sync is up to date."
    exit 0
  fi
  rm -f "$LOG"

  if [[ "$STATUS" -ne 0 ]]; then
    echo "==> Sync run failed with status $STATUS; stopping." >&2
    exit "$STATUS"
  fi

  # After first run, dirty web changes may exist; caller should pass --allow-dirty.
  RUN=$((RUN + 1))
  echo "==> Sleeping ${SLEEP_SECONDS}s before next run..."
  sleep "$SLEEP_SECONDS"
done

echo "==> Reached max runs ($MAX_RUNS) without reaching 'no web frontend changes' state." >&2
exit 1
