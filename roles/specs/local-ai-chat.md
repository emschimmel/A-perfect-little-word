# Local AI chat (Walk Around)

Status: `Design direction` (implementation partial).

## Goal

Make walk-around AI conversation usable for a 9-year-old: no technical setup,
local-only, and safe fallback when the device cannot run the model.

## Decided/implemented direction

- Local-only. No internet services, no external AI API.
- AI chat is optional and can be turned off.
- If AI is unavailable, too heavy, or fails, the game falls back to fixed
  example conversations.
- Memory pressure / insufficient-memory failures disable AI automatically and
  return to example conversations.
- Settings should be simple: AI on/off and model selection; runtime is
  auto-detected when possible and technical fields are hidden by default.
- Status copy must be understandable for a 9-year-old and always explain
  fallback to normal chat.

## Open implementation steps

- Provide a fully integrated local engine in-app (no external runtime install).
- Provide a recommended small model via in-app download or bundled packaging.
- Add one-tap "Download recommended model" + clear status/progress.
- Add explicit device-capability check before enabling (RAM/CPU/storage).
- Add child-friendly error/status copy and a visible "Use examples" fallback.
- Verify on low-memory Macs and document supported minimum.
