---
name: Server Web Frontend Sync
description: Use on the Linux LAN server when syncing the web frontend (WebClient/WebServer) to current Mac app/frontend changes. Enforces server-only boundaries, autonomous execution, and no App/ edits.
---

# Server web frontend sync

## Use for
- Linux/LAN server runs that must bring `WebClient/` (and only when strictly required `WebServer/`) in sync with Mac frontend/app changes.
- Daily/manual catch-up after Mac-side commits were pulled to the server.
- Cases where pull already happened and the web frontend must be synced to current repo status.

## Hard rules
- **Mac owns `App/`.** Never modify, delete, rename, or refactor files under `App/`.
- **Server scope only:** edit `WebClient/` and, only when strictly required for the same web contract/API/session behavior, `WebServer/`.
- Do not touch `GameCore/` or `Persistence/` unless the user explicitly asked for a concrete web-contract bug and it cannot be solved in web scope.
- Do not invent game rules or balance numbers. If a rule is missing/undecided, keep behavior neutral/compatible and report it.
- Do not commit/push/rewrite history yourself unless the explicit server sync script workflow is being used; prefer the script's auto-commit behavior.
- Work autonomously end-to-end: do not ask the user for validation, do not pause for confirmation. Make the smallest safe assumption when ambiguous, record it briefly, and continue.

## Preferred workflow
Use the server scripts (on Linux server only):

```sh
# After pull / normal sync
APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh

# If pull already happened: sync web frontend to current App/frontend status
APLW_FRONTEND_ROLE=server ./scripts/server-sync-web-frontend.sh --no-pull --current
```

Useful flags:
- `--print-prompt` inspect prompt only
- `--no-auto-commit` skip auto-commit
- `--allow-dirty` only when intentionally needed

If OpenCode CLI flags differ on the server, use `OPENCODE_RUN_ARGS` or `OPENCODE_RUN_CMD` (see `--help`).

## Manual sync (when not using script)
- Read `roles/shared/ui-parity-manifest.md` first; treat it as the parity checklist.
- Inspect current `App/` UI/flow changes and relevant shared contract/localization.
- Inspect current `WebClient/`/`WebServer/` implementation.
- Apply minimal web-side changes for parity where applicable.
- Keep GameCore rules in GameCore; no duplicated rules in WebClient.
- Keep LAN/local-only/session-lock/save behavior intact.
- **Translation/i18n/config files are forbidden on this server:** NEVER create, edit, rename, delete, or reformat any translation/localization/i18n/config catalog file (`WebClient/src/i18n/*`, `WebClient/src/i18n.js`, `WebClient/src/config/*`, `Shared/**/i18n*`, `*.lproj/*`, `*Localizable*`, locale/translation catalogs). Do NOT convert config formats (no YAML/other -> JSON).
- Use existing localization keys/patterns already in the repo only. If a key is missing, do not add/modify catalogs; make the smallest safe web-side fallback and report the missing key.
- **Test IDs required:** add `data-testid="<manifest test_id>"` to the real WebClient UI elements for manifest rows you touch/implement. Do not rely on hidden placeholder anchors.
- Update affected `roles/shared/ui-parity-manifest.md` rows (`web_status`/notes/`test_id`) when web UI changes; do not mark `done` without verification evidence.

## Verification
- Run smallest relevant checks that exist (WebClient build/lint/tests; WebServer build only when touched).
- Fix issues until checks are green before finishing.
- If a check cannot run, report it explicitly.
- Confirm `App/` is unchanged (`git status --short -- App/` should be empty for this sync).

## Server autonomy prerequisites
- Use server-only OpenCode config on Linux host (not this Mac): copy `scripts/opencode-server-config.example.jsonc` to `~/.config/opencode/opencode.jsonc`.
- OpenCode V1: `"permission": "allow"` (or run with `--auto`).
- OpenCode V2: use `permissions` array allow rule (see example file comment).
