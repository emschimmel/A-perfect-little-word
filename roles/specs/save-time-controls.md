# Save / time controls

Status: v1 save, game selection and time controls decided (D-210–D-217).
This is a specification, not an implemented feature.

## Clock and controls

- In walk mode, Space leaves a bench when the visitor is seated; otherwise it
  requests a jump (D-555).
- One in-game day is 24 clock hours and takes 15 real minutes at 1×. Clock
  progression is linear: 1.6 in-game minutes per real second at 1×. Day 1 of
  a new game starts at 00:00; at each next 00:00 the day number increases
  (D-215/D-774).
- Pause freezes game time. Integer speeds from 1× through 60× multiply clock progression
  without skipping game events or changing their outcomes. No time passes while
  the app is not running or a game is inactive (D-82/D-215/D-503). Presets are
  1×, 2×, 5×, 20× and 60×.
- A new game starts running at 1×. Restore an existing game's last saved
  pause/running state and speed when it is opened; loading itself does not
  advance time. Freeze the active game clock during selection, confirmation and
  switching; if cancelled or failed, restore the prior running/paused state
  (D-214).

## Starting, selecting and deleting games

- Settings contains **New Game** and **Saved Games**. Starting a new game
  requires confirmation and creates a separate fresh game. The existing game
  remains available for later resumption; it is not overwritten (D-210).
- The new-game popup presents an editable suggested village name and the
  difficulty together, with Start and Cancel actions. The default difficulty
  comes from the shared game configuration.
- On successful creation, reset all settings and transient UI state to defaults
  **except the selected language**. This includes friendly queen strictness,
  1× speed, event filters, event popup subscriptions and per-type severity
  overrides. The reset occurs only after successful creation, and does not
  change other saved worlds or their saved in-game settings (D-213).
- The saved-games menu lists each game with creation and last-played real
  date/time and a short summary: game-over status, living villager count
  (adults plus children, excluding the queen), and current in-game day. Show
  day 1 as day 1, not zero completed days; take all summary values from the
  latest successfully saved state, including game over (D-217). Sort by last
  played descending.
  Last played updates at successful autosaves and when successfully saving on
  leaving or quitting; browsing the list does not update it. Display times in
  the chosen language and local time zone (D-212).
- Select a game to resume it. A game-over save opens its final game-over state
  for viewing and cannot resume simulation. Game over still offers a new game
  or village view; starting anew retains both the old selectable game and its
  local backup (D-149/D-150/D-210). If the required backup cannot be created,
  do not start the new game; show an error and retain the current game.
- There is no win condition in v1; the village continues until game over or
  the player stops it (D-332).
- Delete is an explicit action with confirmation identifying the selected game.
  On confirmation delete that game and only its own backups. Stop an active
  game before deleting it, then return to the saved-games menu. Cancelling
  changes nothing (D-212).
- On launch, reopen the last active game; if none exists, show the saved-games
  menu. Preferences stay local to the Mac. Creating a new game resets the
  preferences described above; merely selecting an existing game does not.
- The visitor's name and appearance are per-game settings: restore them when
  that game is selected and reset them to defaults only for a newly created
  game. Language remains the exception to the new-game reset (D-576).
- Saving an in-progress visitor gathering action preserves its remaining
  real-time duration. Saving an in-progress craft action preserves its selected
  product, accrued work and start-time production levels. Loading keeps Walk
  mode closed; the action resumes when the player enters Walk mode again at its
  saved context (D-574/D-577).

## Saving and recovery

- Auto-save each completed day. On a normal quit or before switching to a new
  or existing game, save the exact current state, including game time,
  in-progress work and movement, counters, RNG, events, speed and pause state.
  No game is advanced merely to save it (D-211/D-214).
- Game over is also saved immediately after the final villager's death, even
  mid-day, preserving the game-over screen and final village (D-152). After a
  crash, reopen the latest successful save, which can be a completed-day
  autosave, an exact save or game-over save. Uncommitted progress after it may
  be lost. Switching/reopening never replays old notifications (D-206).
- A failed save, create or load displays an error, preserves previous saves and
  leaves the current game available without resetting settings. Never claim a
  successful switch or quit after a failed required save (D-211/D-212).
- Keep up to five completed-day recovery backups per game, replacing the oldest
  first, plus the game-over backup required by D-150 until that game is
  explicitly deleted. Recovery restores a selected backup as a new independent
  saved game, without overwriting the original; require confirmation and report
  errors (D-216). Saves, backups and settings are local and never committed or
  synced.

## Dependencies for implementation

- Game selection, metadata and exact-save operations belong to the controller
  and persistence interface, not direct UI access to SQLite. Snapshot clock
  fields are described in the current data contract. Track implementation and
  verification separately in the build plan.
- Exact task transitions, interactions at 00:00 and same-time gameplay event
  ordering remain in the relevant gameplay specs; D-215 defines the clock, not
  those underlying rules.
