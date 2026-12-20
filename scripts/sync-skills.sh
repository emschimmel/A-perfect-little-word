#!/bin/sh
# Syncs project skills between Copilot (.github/skills) and OpenCode (.opencode/skills).
# Edit the canonical .github/skills files, then run this script.
set -e
cd "$(dirname "$0")/.."
mkdir -p .opencode/skills
for d in .github/skills/*; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  mkdir -p ".opencode/skills/$name"
  cp "$d/SKILL.md" ".opencode/skills/$name/SKILL.md"
done
echo "Synced $(ls .github/skills | wc -l | tr -d ' ') skills to .opencode/skills"
