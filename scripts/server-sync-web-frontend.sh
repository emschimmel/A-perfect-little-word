#!/usr/bin/env bash
set -euo pipefail

# Server-only sync: pull Mac-frontend changes and update the web frontend.
#
# INTENDED USE
#   Run this on the Linux/LAN server host (the machine that serves the web
#   frontend). It can be invoked by OpenCode on that server.
#
# HARD RULE (do not break this)
#   - This laptop is the source of truth for the macOS frontend: App/.
#   - The server/web sync must NEVER modify App/.
#   - The server only updates the web frontend (WebClient/, and WebServer/
#     only when strictly required for the same web/frontend contract).
#
# What this script does
#   1. Verifies server-role guardrails.
#   2. Runs git pull --ff-only.
#   3. Collects the App/ (Mac frontend) changes from the pulled commits.
#   4. Asks the local OpenCode CLI on the server to update the web frontend to
#      match those Mac-frontend changes, without touching App/.
#   5. Optionally auto-commits the resulting web-frontend changes (default: on).
#
# It does NOT push, force-pull, rewrite history, or modify App/.

usage() {
  cat <<'USAGE'
Usage: scripts/server-sync-web-frontend.sh [options] [-- opencode-run-args...]

Options:
  --base <rev>         Git revision before the sync (default: HEAD before pull)
  --head <rev>         Git revision after the sync (default: HEAD after pull)
  --no-pull            Skip git pull (use when you already pulled)
  --current            Sync WebClient/WebServer to current App/frontend status now.
                       Skips pull and uses a full current-state audit prompt (no range needed).
  --print-prompt       Print the generated OpenCode prompt and exit
  --run                Run OpenCode with the generated prompt (default)
  --dry-run            Show what would happen; do not pull or run OpenCode
  --allow-dirty        Allow a dirty worktree (not recommended)
  --auto-commit        Commit web-frontend changes after a successful sync (default)
  --no-auto-commit     Do not commit automatically
  --commit-message <m> Commit message to use with --auto-commit
  --repeat             Repeat sync passes until no web changes are committed (or max runs)
  --max-runs <n>       Max repeat runs (default: ${APLW_WEB_SYNC_MAX_RUNS:-20})
  -h, --help           Show this help

Environment:
  APLW_FRONTEND_ROLE   Must be "server" to run. This is the safety guard.
  OPENCODE_BIN         OpenCode CLI binary (default: opencode)
  OPENCODE_RUN_ARGS    Extra args passed to the default `opencode run` command.
                       Example: OPENCODE_RUN_ARGS="--model <provider/model>"
  OPENCODE_RUN_CMD     Full command template for running a prompt.
                       Use {prompt_file} as placeholder.
                       Default: "$OPENCODE_BIN run ${OPENCODE_RUN_ARGS} --file {prompt_file}"
                       If that does not match your OpenCode CLI, set this.

Examples:
  APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh --print-prompt
  APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh
  APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh --no-pull --base <old> --head <new>
  APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh --no-pull --current
  APLW_FRONTEND_ROLE=server OPENCODE_BIN=opencode ./scripts/server-sync-web-frontend.sh
  APLW_FRONTEND_ROLE=server OPENCODE_RUN_CMD='opencode run --agent build --file {prompt_file}' ./scripts/server-sync-web-frontend.sh
USAGE
}

die() { echo "Error: $*" >&2; exit 1; }
info() { echo "==> $*" >&2; }

ORIG_ARGS=("$@")
BASE_REV=""
HEAD_REV=""
PRINT_PROMPT=0
RUN_MODE=1
DRY_RUN=0
NO_PULL=0
CURRENT_MODE=0
ALLOW_DIRTY=0
AUTO_COMMIT=1
COMMIT_MESSAGE=""
REPEAT=0
MAX_RUNS="${APLW_WEB_SYNC_MAX_RUNS:-20}"
EXTRA_OPENCODE_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base) BASE_REV="${2:-}"; shift 2 ;;
    --head) HEAD_REV="${2:-}"; shift 2 ;;
    --print-prompt) PRINT_PROMPT=1; RUN_MODE=0; shift ;;
    --run) RUN_MODE=1; PRINT_PROMPT=0; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --no-pull) NO_PULL=1; shift ;;
    --current) CURRENT_MODE=1; NO_PULL=1; shift ;;
    --allow-dirty) ALLOW_DIRTY=1; shift ;;
    --auto-commit) AUTO_COMMIT=1; shift ;;
    --no-auto-commit) AUTO_COMMIT=0; shift ;;
    --commit-message) COMMIT_MESSAGE="${2:-}"; shift 2 ;;
    --repeat) REPEAT=1; shift ;;
    --max-runs) MAX_RUNS="${2:-20}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    --) shift; EXTRA_OPENCODE_ARGS+=("$@"); break ;;
    *) die "Unknown argument: $1 (use --help)" ;;
  esac
done

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

ROLE="${APLW_FRONTEND_ROLE:-}"
if [[ "$ROLE" != "server" ]]; then
  cat >&2 <<'RULE'
Refusing to run: APLW_FRONTEND_ROLE is not set to "server".

HARD RULE:
  This laptop is the source of truth for the macOS frontend (App/).
  The server/web sync must NEVER modify App/.
  Run this script only on the Linux/LAN server host that maintains the web frontend.

To proceed on the server host:
  APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh
RULE
  exit 2
fi

if [[ ! -d .git ]]; then
  die "not a git repository: $ROOT"
fi

if [[ "${REPEAT:-0}" -eq 1 ]]; then
  run=1
  child_args=()
  skip_next=0
  for arg in "${ORIG_ARGS[@]}"; do
    if [[ "$skip_next" -eq 1 ]]; then skip_next=0; continue; fi
    case "$arg" in
      --repeat) ;;
      --max-runs) skip_next=1 ;;
      *) child_args+=("$arg") ;;
    esac
  done
  # Repeat mode: first do one normal pass (may pull), then repeat current-state syncs.
  first_args=("${child_args[@]}")
  repeat_args=("${child_args[@]}" --no-pull --current --allow-dirty)
  while [[ "$run" -le "$MAX_RUNS" ]]; do
    echo "==> Repeat sync run $run/$MAX_RUNS" >&2
    LOG="$(mktemp "${TMPDIR:-/tmp}/aplw-web-sync-run.XXXXXX")"
    set +e
    if [[ "$run" -eq 1 ]]; then
      APLW_FRONTEND_ROLE=server "$0" "${first_args[@]}" 2>&1 | tee "$LOG"
    else
      APLW_FRONTEND_ROLE=server "$0" "${repeat_args[@]}" 2>&1 | tee "$LOG"
    fi
    status=${PIPESTATUS[0]}
    set -e
    if grep -Eq "No web frontend changes to commit\.|No new commits|Web frontend sync prompt not needed\." "$LOG"; then
      rm -f "$LOG"
      echo "==> Sync is up to date (nothing left to do)." >&2
      exit 0
    fi
    rm -f "$LOG"
    if [[ "$status" -ne 0 ]]; then
      echo "==> Sync run failed with status $status; stopping." >&2
      exit "$status"
    fi
    run=$((run + 1))
    sleep "${APLW_WEB_SYNC_SLEEP_SECONDS:-5}"
  done
  echo "==> Reached max runs ($MAX_RUNS) without clean state." >&2
  exit 1
fi

if [[ "$ALLOW_DIRTY" -ne 1 ]]; then
  if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
    die "worktree has tracked changes. Commit/stash them first, or pass --allow-dirty if you intentionally want to continue."
  fi
fi

if [[ "$CURRENT_MODE" -eq 1 ]]; then
  NO_PULL=1
  BASE_REV="${BASE_REV:-$(git rev-parse HEAD)}"
  HEAD_REV="${HEAD_REV:-$(git rev-parse HEAD)}"
  info "Current-state sync mode (--current): skipping pull and syncing web frontend to current App/frontend status."
else
  if [[ -z "$BASE_REV" ]]; then
    BASE_REV="$(git rev-parse HEAD)"
  fi

  if [[ "$DRY_RUN" -eq 1 ]]; then
    info "Dry run: would run 'git pull --ff-only' in $ROOT"
  elif [[ "$NO_PULL" -eq 1 || "$PRINT_PROMPT" -eq 1 ]]; then
    info "Skipping git pull (--no-pull/--print-prompt)"
  else
    info "Pulling latest changes (ff-only)"
    git pull --ff-only
  fi

  if [[ -z "$HEAD_REV" ]]; then
    HEAD_REV="$(git rev-parse HEAD)"
  fi

  if [[ "$BASE_REV" == "$HEAD_REV" ]]; then
    info "No new commits ($BASE_REV..$HEAD_REV). Nothing to sync."
    info "Tip: if you already pulled earlier, rerun with --no-pull --base <old> --head <new>, or use --no-pull --current to sync against current App status."
    exit 0
  fi
fi

if [[ "$CURRENT_MODE" -eq 1 ]]; then
  CHANGED_FILES="$(git ls-files App Shared GameCore Persistence WebClient WebServer roles/shared/data-contract.md roles/shared/ui-parity-manifest.md roles/specs/lan-web-frontend.md 2>/dev/null || true)"
  APP_CHANGED_FILES="$(git ls-files App 2>/dev/null || true)"
  WEB_CHANGED_FILES="$(git ls-files WebClient WebServer 2>/dev/null || true)"
  SHARED_CHANGED_FILES="$(git ls-files Shared GameCore Persistence roles/shared/data-contract.md roles/shared/ui-parity-manifest.md roles/specs/lan-web-frontend.md 2>/dev/null || true)"
  info "Current-state mode: will ask OpenCode to audit current App/Web state and sync web frontend."
else
  info "Change range: $BASE_REV..$HEAD_REV"
  CHANGED_FILES="$(git diff --name-only "$BASE_REV" "$HEAD_REV")"
  APP_CHANGED_FILES="$(printf '%s\n' "$CHANGED_FILES" | grep '^App/' || true)"
  WEB_CHANGED_FILES="$(printf '%s\n' "$CHANGED_FILES" | grep -E '^(WebClient/|WebServer/)' || true)"
  SHARED_CHANGED_FILES="$(printf '%s\n' "$CHANGED_FILES" | grep -E '^(Shared/|GameCore/|Persistence/|roles/shared/data-contract.md|roles/shared/ui-parity-manifest.md|roles/specs/lan-web-frontend.md)' || true)"

  if [[ -z "$APP_CHANGED_FILES" && -z "$SHARED_CHANGED_FILES" ]]; then
    info "No App/ or shared contract/core changes detected in this range."
    info "Web frontend sync prompt not needed."
    info "Tip: use --no-pull --current to force a full current-state web sync audit."
    printf '%s\n' "$CHANGED_FILES" >&2
    exit 0
  fi
fi

PROMPT_FILE="$(mktemp "${TMPDIR:-/tmp}/aplw-web-sync-prompt.XXXXXX")"
cleanup() { rm -f "$PROMPT_FILE"; }
trap cleanup EXIT

{
  cat <<'PROMPT'
You are running on the Linux/LAN server host for A Perfect Little World.

HARD RULES (must follow):
- This laptop is the source of truth for the macOS frontend: App/.
- NEVER modify, delete, rename, or refactor files under App/.
- NEVER change macOS app behavior or Mac-specific frontend code.
- Only update the web frontend to match the Mac frontend/app status.
- Allowed edit targets: WebClient/ and, only when strictly required for the same web frontend contract/API/session behavior, WebServer/.
- Do NOT touch Persistence/ or GameCore/ unless the user explicitly asked and it is strictly required for a web-frontend contract bug; prefer no engine/persistence changes.
- Do not commit, do not push, do not force-pull, do not rewrite git history.
- Do not invent game rules or balance numbers. If a rule is missing, report it.

Work mode:
- Work autonomously end-to-end. Do not stop to ask questions.
- If something is ambiguous, make the smallest safe assumption, document it briefly in your final report, and continue.
- Only stop early when blocked by a hard technical failure you cannot safely work around.

Requirements:
- Preserve the existing macOS app as leading/native implementation; web is an additional frontend.
- Keep GameCore rules in GameCore (no duplicated rules in WebClient).
- Keep local-only/LAN behavior and existing save/session/lock behavior intact.
- If something is Mac-only (for example SwiftUI/SceneKit internals with no web equivalent), make no web code change and report why.
- **Translation/i18n/config files are forbidden to change on this server:** NEVER create, edit, rename, delete, or reformat any translation/localization/i18n/config-catalog file. This includes `WebClient/src/i18n/*`, `WebClient/src/i18n.js`, `WebClient/src/config/*`, `Shared/**/i18n*`, `*.lproj/*`, `*Localizable*`, and any locale/translation catalog. Do NOT convert config formats (e.g. do not convert YAML/other config to JSON).
- For WebClient UI text, use existing localization keys/patterns already present in the repo. Do not add or modify translation keys or catalogs. If a needed key is missing, make the smallest safe web-side change using existing keys/fallback behavior and report the missing key; do not touch translation files.
- Read `roles/shared/ui-parity-manifest.md` before changing web UI. Use it as the parity checklist for App -> WebClient/WebServer.
- If you change web UI behavior, update affected rows in `roles/shared/ui-parity-manifest.md` (`web_status`/notes/test_id) to reflect reality; do not mark `done` without verification evidence.
- If App UI changed but the manifest is missing the affected item, add/update the manifest row too.
- **Test IDs required:** when adding/changing WebClient UI, put `data-testid="<manifest test_id>"` on the real UI element for the matching row in `roles/shared/ui-parity-manifest.md`. Do not rely on hidden placeholder anchors; replace them with real element test IDs.
- **Do NOT write/regenerate frontend e2e tests or parity fixture/test artifacts on this server** (`WebClient/e2e/ui-parity.generated.spec.js`, `WebClient/e2e/ui-parity.manifest.json`, Playwright specs, etc.). Mac owns frontend look/tests.
- After changes, run the smallest relevant verification you can actually run (for WebClient build/lint/tests that exist). If you cannot run something, say so.
- Do not create git commits yourself; the sync script handles committing after verification.
PROMPT

  echo
  echo "Repository: $ROOT"
  if [[ "$CURRENT_MODE" -eq 1 ]]; then
    cat <<'TASK'
Task:
The server was already pulled/updated. Bring the web frontend (WebClient/, and WebServer/ only when strictly required) in sync with the CURRENT Mac app/frontend status in this repository.
Do not use git history as the only source. Inspect the current App/ implementation and the current WebClient/WebServer implementation, find missing/mismatched web behavior or UI, and implement the needed web-side updates.
TASK
    echo
    echo "Mode: current-state sync (--current, no pull/range required)"
    echo "Current HEAD: $(git rev-parse HEAD)"
    echo
    echo "Relevant current App/ files:"
    printf '%s\n' "$APP_CHANGED_FILES"
    echo
    echo "Relevant current WebClient/WebServer files:"
    printf '%s\n' "$WEB_CHANGED_FILES"
    echo
    echo "Relevant current shared/core/contract files:"
    printf '%s\n' "$SHARED_CHANGED_FILES"
    echo
    echo "Compare current App/ frontend features/strings/flows with WebClient/WebServer and apply the minimal web changes needed. NEVER modify i18n/translation/config catalog files on this server; use existing keys only and report missing keys."
  else
    cat <<'TASK'
Task:
The Mac frontend (App/) changed on the canonical Mac laptop and those changes were pulled to this server. Update the web frontend so it provides the same playable/visible behavior and UI intent where applicable, while keeping the web implementation separate.

Use the git diff below as the source of truth for what changed.
TASK
    echo
    echo "Pulled range: $BASE_REV..$HEAD_REV"
    echo
    echo "Changed files in range:"
    printf '%s\n' "$CHANGED_FILES"
    echo
    echo "Mac frontend (App/) files changed:"
    if [[ -n "$APP_CHANGED_FILES" ]]; then
      printf '%s\n' "$APP_CHANGED_FILES"
    else
      echo "(none)"
    fi
    echo
    echo "Web files changed in same range (for context; do not revert unless needed):"
    if [[ -n "$WEB_CHANGED_FILES" ]]; then
      printf '%s\n' "$WEB_CHANGED_FILES"
    else
      echo "(none)"
    fi
    echo
    echo "Shared/core/contract files changed in same range:"
    if [[ -n "$SHARED_CHANGED_FILES" ]]; then
      printf '%s\n' "$SHARED_CHANGED_FILES"
    else
      echo "(none)"
    fi
    echo
    echo "=== Git diff (name-status) ==="
    git diff --name-status "$BASE_REV" "$HEAD_REV"
    echo
    echo "=== Git diff (App/ and shared frontend-relevant areas) ==="
    git diff --unified=5 "$BASE_REV" "$HEAD_REV" -- App/ Shared/ GameCore/ Persistence/ WebClient/ WebServer/ roles/shared/data-contract.md roles/shared/ui-parity-manifest.md roles/specs/lan-web-frontend.md || true
    echo
    echo "=== End of diff ==="
    echo
    echo "Now update only the web frontend as needed. Inspect the changed App/ files and the current WebClient/WebServer implementation and make the minimal corresponding web changes. NEVER modify i18n/translation/config catalog files on this server; use existing keys only and report missing keys."
  fi
} > "$PROMPT_FILE"

info "Prompt prepared: $PROMPT_FILE"
info "Changed files: $(printf '%s\n' "$CHANGED_FILES" | wc -l | tr -d ' ')"
info "App/ changed files: $(printf '%s\n' "$APP_CHANGED_FILES" | sed '/^$/d' | wc -l | tr -d ' ')"

if [[ "$PRINT_PROMPT" -eq 1 ]]; then
  cat "$PROMPT_FILE"
  exit 0
fi

OPENCODE_BIN="${OPENCODE_BIN:-opencode}"
if ! command -v "$OPENCODE_BIN" >/dev/null 2>&1; then
  die "OpenCode CLI not found: $OPENCODE_BIN. Install opencode on the server or set OPENCODE_BIN. Use --print-prompt to inspect the prompt."
fi

# Safety check after OpenCode runs: App/ must remain untouched by this sync.
APP_BEFORE_HASH="$(git diff --name-only -- App/; git ls-files --others --exclude-standard -- App/)"

if [[ -n "${OPENCODE_RUN_CMD:-}" ]]; then
  RUN_CMD="${OPENCODE_RUN_CMD//\{prompt_file\}/$PROMPT_FILE}"
  info "Running OpenCode with OPENCODE_RUN_CMD"
  # shellcheck disable=SC2086
  eval "$RUN_CMD"
else
  # Default command. If your local OpenCode CLI uses a different interface,
  # rerun with OPENCODE_RUN_CMD or --print-prompt.
  if "$OPENCODE_BIN" run --help >/dev/null 2>&1; then
    # shellcheck disable=SC2206
    EXTRA_RUN_ARGS=(${OPENCODE_RUN_ARGS:-})
    PROMPT_INSTRUCTION="Read and execute the server web-frontend sync instructions in this file: $PROMPT_FILE. Follow every hard rule in that file. Work autonomously end-to-end: do not ask questions, do not wait for validation, make the smallest safe assumption when ambiguous and continue."
    info "Running: $OPENCODE_BIN run ${OPENCODE_RUN_ARGS:-} (instruction points to $PROMPT_FILE)"
    "$OPENCODE_BIN" run "${EXTRA_RUN_ARGS[@]}" "$PROMPT_INSTRUCTION" "${EXTRA_OPENCODE_ARGS[@]}"
  else
    die "Could not confirm '$OPENCODE_BIN run'. Set OPENCODE_RUN_CMD (use {prompt_file}) or use --print-prompt."
  fi
fi

APP_AFTER_HASH="$(git diff --name-only -- App/; git ls-files --others --exclude-standard -- App/)"
if [[ "$APP_BEFORE_HASH" != "$APP_AFTER_HASH" ]]; then
  echo "WARNING: App/ changed during server web sync. This violates the server/web-sync rule." >&2
  echo "Review and restore App/ changes before continuing. The Mac laptop owns App/." >&2
  git status --short -- App/ >&2 || true
  exit 3
fi

info "App/ was not modified by this sync."

# Do NOT regenerate/write frontend e2e tests or fixtures on this server.
# Mac owns frontend look/tests and e2e test authoring. Only run read-only checks below.
if [[ -f "$ROOT/scripts/web-ui-parity.py" ]]; then
  info "Checking manifest test-id coverage (report-only during conversion; set APLW_REQUIRE_TESTIDS=1 to enforce)"
  TESTID_LOG="$(mktemp "${TMPDIR:-/tmp}/aplw-web-testid.XXXXXX")"
  if python3 "$ROOT/scripts/web-ui-parity.py" check >"$TESTID_LOG" 2>&1; then
    rm -f "$TESTID_LOG"
  else
    cat "$TESTID_LOG" >&2 || true
    rm -f "$TESTID_LOG"
    if [[ "${APLW_REQUIRE_TESTIDS:-0}" == "1" ]]; then
      echo "Error: manifest test-id coverage check failed (APLW_REQUIRE_TESTIDS=1)." >&2
      exit 4
    fi
    echo "Warning: manifest test-id coverage incomplete; continuing (conversion mode)." >&2
  fi
fi

run_opencode_fix() {
  local reason="$1"
  local log_file="$2"
  local fix_prompt_file
  fix_prompt_file="$(mktemp "${TMPDIR:-/tmp}/aplw-web-fix-prompt.XXXXXX")"
  {
    cat <<'PROMPT'
You are running on the Linux/LAN server host for A Perfect Little World.

HARD RULES (must follow):
- NEVER modify, delete, rename, or refactor files under App/.
- Allowed edit targets: WebClient/ and, only when strictly required for the same web frontend contract/API/session behavior, WebServer/.
- Also allowed: roles/shared/ui-parity-manifest.md only when needed to reflect web_status/test_id notes for the fix.
- Do not touch GameCore/ or Persistence/ unless explicitly requested.
- Do not invent game rules or balance numbers.
- Do not commit/push/rewrite history.
- NEVER modify i18n/translation/config catalog files on this server (WebClient/src/i18n/*, WebClient/src/i18n.js, WebClient/src/config/*, Shared i18n, *.lproj, *Localizable*). Do not convert config formats.
- Use existing i18n keys/patterns only. If a key is missing, do not add it to catalogs; make smallest safe fallback and report missing key.
- Do NOT write/regenerate frontend e2e tests or parity fixture/test artifacts (Mac owns frontend tests).
- Work autonomously end-to-end. Do not ask questions.

Task: Fix the failing web verification so code becomes green. Make minimal safe changes.
PROMPT
    echo
    echo "Failure reason: $reason"
    echo "Repository: $ROOT"
    echo
    echo "=== Failure output ==="
    sed -n '1,400p' "$log_file" 2>/dev/null || true
    echo "=== End failure output ==="
  } > "$fix_prompt_file"

  if [[ -n "${OPENCODE_RUN_CMD:-}" ]]; then
    local fix_cmd="${OPENCODE_RUN_CMD//\{prompt_file\}/$fix_prompt_file}"
    info "Running OpenCode fix pass ($reason)"
    # shellcheck disable=SC2086
    eval "$fix_cmd"
  else
    # shellcheck disable=SC2206
    local extra_run_args=(${OPENCODE_RUN_ARGS:-})
    local fix_instruction="Read and execute the server web-frontend fix instructions in this file: $fix_prompt_file. Follow every hard rule in that file. Work autonomously end-to-end: do not ask questions, do not wait for validation."
    info "Running OpenCode fix pass ($reason)"
    "$OPENCODE_BIN" run "${extra_run_args[@]}" "$fix_instruction" "${EXTRA_OPENCODE_ARGS[@]}"
  fi
  rm -f "$fix_prompt_file"
}

# Verification gate before commit: only commit green code.
MAX_FIX_PASSES="${APLW_WEB_FIX_PASSES:-2}"
# WebClient build is the default gate when npm is available.
RUN_WEB_BUILD="${APLW_RUN_WEB_BUILD:-1}"
if [[ "$RUN_WEB_BUILD" == "1" && -f "$ROOT/WebClient/package.json" ]]; then
  if command -v npm >/dev/null 2>&1; then
    attempt=0
    while true; do
      info "Running WebClient build (pre-commit gate)"
      BUILD_LOG="$(mktemp "${TMPDIR:-/tmp}/aplw-web-build.XXXXXX")"
      if (cd "$ROOT/WebClient" && npm run build) >"$BUILD_LOG" 2>&1; then
        rm -f "$BUILD_LOG"
        break
      fi
      cat "$BUILD_LOG" >&2 || true
      if [[ "$attempt" -ge "$MAX_FIX_PASSES" ]]; then
        rm -f "$BUILD_LOG"
        echo "Error: WebClient build failed after $MAX_FIX_PASSES fix pass(es); not committing." >&2
        exit 4
      fi
      attempt=$((attempt + 1))
      run_opencode_fix "WebClient build failed (attempt $attempt/$MAX_FIX_PASSES)" "$BUILD_LOG"
      rm -f "$BUILD_LOG"
    done
  else
    echo "Warning: npm not found; skipping WebClient build gate." >&2
  fi
fi

# Optional web E2E run (Playwright). Regenerates fixture above; runs tests when enabled.
# Set APLW_RUN_WEB_E2E=1 to run, APLW_RUN_WEB_E2E=0 to skip. Default: 0 (skip) because it needs a running web server.
# Use APLW_WEB_BASE_URL to point to the running web frontend (default in playwright config: http://127.0.0.1:8700).
RUN_WEB_E2E="${APLW_RUN_WEB_E2E:-0}"
if [[ "$RUN_WEB_E2E" == "1" && -f "$ROOT/WebClient/package.json" ]]; then
  if [[ -d "$ROOT/WebClient/node_modules/@playwright/test" ]]; then
    if command -v npm >/dev/null 2>&1; then
      attempt=0
      while true; do
        info "Running WebClient Playwright smoke tests (pre-commit gate)"
        E2E_LOG="$(mktemp "${TMPDIR:-/tmp}/aplw-web-e2e.XXXXXX")"
        if (cd "$ROOT/WebClient" && APLW_WEB_BASE_URL="${APLW_WEB_BASE_URL:-http://127.0.0.1:8700}" npm run test:e2e:smoke) >"$E2E_LOG" 2>&1; then
          rm -f "$E2E_LOG"
          break
        fi
        cat "$E2E_LOG" >&2 || true
        if [[ "$attempt" -ge "$MAX_FIX_PASSES" ]]; then
          rm -f "$E2E_LOG"
          echo "Error: WebClient Playwright tests failed after $MAX_FIX_PASSES fix pass(es); not committing." >&2
          exit 4
        fi
        attempt=$((attempt + 1))
        run_opencode_fix "WebClient Playwright tests failed (attempt $attempt/$MAX_FIX_PASSES)" "$E2E_LOG"
        rm -f "$E2E_LOG"
      done
    else
      echo "Warning: npm not found; skipping WebClient Playwright tests." >&2
    fi
  else
    echo "Warning: Playwright not installed in WebClient; skipping WebClient E2E tests." >&2
  fi
fi

# Auto-commit only web-frontend changes (never App/, never unrelated files).
WEB_STATUS="$(git status --porcelain -- WebClient WebServer roles/shared/ui-parity-manifest.md)"
if [[ -z "$WEB_STATUS" ]]; then
  info "No web frontend changes to commit."
  exit 0
fi

if [[ "$AUTO_COMMIT" -ne 1 ]]; then
  info "Web frontend changes are ready (auto-commit disabled). Review and commit manually."
  git status --short -- WebClient WebServer roles/shared/ui-parity-manifest.md
  exit 0
fi

if [[ -z "$COMMIT_MESSAGE" ]]; then
  if [[ "$CURRENT_MODE" -eq 1 ]]; then
    SHORT_HEAD="${HEAD_REV:0:7}"
    COMMIT_MESSAGE="Sync web frontend with current Mac app status (${SHORT_HEAD})"
  else
    SHORT_RANGE="${BASE_REV:0:7}..${HEAD_REV:0:7}"
    COMMIT_MESSAGE="Sync web frontend with Mac frontend changes (${SHORT_RANGE})"
  fi
fi

info "Auto-committing web frontend changes"
git add -- WebClient WebServer roles/shared/ui-parity-manifest.md
# Mac owns frontend e2e/tests/fixtures and server must not stage i18n/config catalogs.
git reset -q --   WebClient/e2e/ui-parity.generated.spec.js   WebClient/e2e/ui-parity.manifest.json   'WebClient/e2e/*.spec.js'   'WebClient/e2e/*.spec.ts'   WebClient/src/i18n WebClient/src/i18n.js WebClient/src/config   'WebClient/src/**/i18n*' 'WebClient/src/**/locales*' 2>/dev/null || true

STAGED="$(git diff --cached --name-only -- WebClient WebServer roles/shared/ui-parity-manifest.md)"
if [[ -z "$STAGED" ]]; then
  info "Nothing staged for WebClient/WebServer/manifest after add."
  exit 0
fi

# Final safety check: never commit App/ as part of this workflow.
if git diff --cached --name-only -- App/ | grep -q .; then
  die "Refusing to commit: App/ is staged, which violates the server/web-sync rule."
fi

# Safety check: server must not touch i18n/translation/config catalogs or e2e parity artifacts.
FORBIDDEN_CHANGED="$(git diff --cached --name-only --   'WebClient/src/i18n/*' 'WebClient/src/i18n.js' 'WebClient/src/config/*'   'Shared/**/i18n*' 'Shared/**/Localizable*' '*/**/*.lproj/*' '*Localizable*'   'WebClient/e2e/ui-parity.generated.spec.js' 'WebClient/e2e/ui-parity.manifest.json'   'WebClient/e2e/*.spec.js' 'WebClient/e2e/*.spec.ts' || true)"
if [[ -n "$FORBIDDEN_CHANGED" ]]; then
  echo "Error: refusing to commit forbidden server-side changes (i18n/config/e2e tests are Mac-owned):" >&2
  printf '%s
' "$FORBIDDEN_CHANGED" >&2
  exit 4
fi

git commit -m "$COMMIT_MESSAGE"
info "Committed web frontend changes: $COMMIT_MESSAGE"
git status --short -- WebClient WebServer roles/shared/ui-parity-manifest.md || true
