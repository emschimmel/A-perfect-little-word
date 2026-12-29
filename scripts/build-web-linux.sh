#!/usr/bin/env bash
set -euo pipefail

# Build/run script for the LAN web host on a Linux box.
# Builds the Swift WebServer and (optionally) the WebClient.
# Does NOT build the macOS .app.
#
# Examples (on Linux host):
#   ./scripts/build-web-linux.sh
#   ./scripts/build-web-linux.sh --run
#   ./scripts/build-web-linux.sh --server-only --run
#   APLW_WEB_PORT=8700 ./scripts/build-web-linux.sh --run
#
# After start, open:
#   http://127.0.0.1:8700/
#   http://<LAN-IP>:8700/

usage() {
  cat <<'USAGE'
Usage: scripts/build-web-linux.sh [--server-only|--client-only] [--run]

Options:
  --server-only   Build only the Swift WebServer
  --client-only   Build only the WebClient (npm)
  --run           After a successful server build, start the server on APLW_WEB_PORT (default 8700)
  -h, --help      Show this help

Environment:
  APLW_WEB_PORT   Port for the web server (default: 8700)
  APLW_GAMES_ROOT Optional games root folder (default: GameStore default root)
  APLW_API_TARGET API target for Vite dev/preview proxy (default: http://127.0.0.1:8700)

Examples:
  ./scripts/build-web-linux.sh
  ./scripts/build-web-linux.sh --run
  ./scripts/build-web-linux.sh --server-only --run
USAGE
}

BUILD_SERVER=1
BUILD_CLIENT=1
RUN_AFTER=0

for arg in "$@"; do
  case "$arg" in
    --server-only) BUILD_CLIENT=0 ;;
    --client-only) BUILD_SERVER=0 ;;
    --run) RUN_AFTER=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $arg" >&2; usage; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${APLW_WEB_PORT:-8700}"

if [[ "$BUILD_SERVER" -eq 1 ]]; then
  if ! command -v swift >/dev/null 2>&1; then
    echo "Error: swift not found. Install Swift on this Linux host first." >&2
    exit 1
  fi
  echo "==> Building WebServer (release)"
  swift build -c release --package-path "$ROOT/WebServer"
  echo "==> WebServer build complete"
  echo "    Binary: $ROOT/WebServer/.build/release/APerfectLittleWorldWebServer"
fi

if [[ "$BUILD_CLIENT" -eq 1 ]]; then
  if [[ -f "$ROOT/WebClient/package.json" ]]; then
    if ! command -v npm >/dev/null 2>&1; then
      echo "Warning: npm not found; skipping WebClient build." >&2
      echo "         Install Node.js/npm to build the WebClient." >&2
    else
      if ! command -v python3 >/dev/null 2>&1; then
        echo "Error: python3 not found; needed to export shared Localizable.strings for WebClient." >&2
        exit 1
      fi
      echo "==> Exporting shared localizations/config for WebClient"
      python3 "$ROOT/scripts/export-localizations-web.py"
      echo "==> Building WebClient"
      cd "$ROOT/WebClient"
      if [[ -f package-lock.json ]]; then
        npm ci
      else
        npm install
      fi
      npm run build
      echo "==> WebClient build complete"
      echo "    Output: $ROOT/WebClient/dist"
    fi
  else
    echo "Warning: WebClient/package.json not found; skipping WebClient build." >&2
  fi
fi

if [[ "$RUN_AFTER" -eq 1 ]]; then
  if [[ "$BUILD_SERVER" -ne 1 ]]; then
    echo "Error: --run requires the server build (do not use --client-only)." >&2
    exit 2
  fi
  BIN="$ROOT/WebServer/.build/release/APerfectLittleWorldWebServer"
  if [[ ! -x "$BIN" ]]; then
    echo "Error: server binary not found at $BIN" >&2
    exit 1
  fi
  LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
  if [[ -z "$LAN_IP" ]]; then
    LAN_IP="<LAN-IP>"
  fi
  echo "==> Starting WebServer on port $PORT"
  echo "    Local: http://127.0.0.1:$PORT/"
  echo "    LAN:   http://$LAN_IP:$PORT/"
  cd "$ROOT"
  exec env APLW_WEB_PORT="$PORT" APLW_WEB_DIST="$ROOT/WebClient/dist" "$BIN"
fi

LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
if [[ -z "$LAN_IP" ]]; then
  LAN_IP="<LAN-IP>"
fi
echo ""
echo "Done."
echo "Run server:"
echo "  APLW_WEB_PORT=$PORT $ROOT/WebServer/.build/release/APerfectLittleWorldWebServer"
echo "Then open:"
echo "  http://$LAN_IP:$PORT/"

echo "Nginx example: $ROOT/scripts/nginx-aplw.conf.example"
