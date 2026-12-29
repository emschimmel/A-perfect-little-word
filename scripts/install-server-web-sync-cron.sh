#!/usr/bin/env bash
set -euo pipefail

# One-time helper for Linux server: installs daily web-frontend sync cron job.
# Does not touch App/. Server-only.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CRON_LINE="30 23 * * * $ROOT/scripts/server-sync-web-frontend-daily.sh >> \"$HOME/.local/state/aplw-web-sync/cron.log\" 2>&1"
TMP="$(mktemp)"

crontab -l 2>/dev/null | grep -v 'server-sync-web-frontend-daily.sh' > "$TMP" || true
echo "$CRON_LINE" >> "$TMP"
crontab "$TMP"
rm -f "$TMP"

echo "Installed cron job:"
echo "$CRON_LINE"
