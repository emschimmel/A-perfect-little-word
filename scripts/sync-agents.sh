#!/bin/sh
# Generates OpenCode agents (.opencode/agents) from the Copilot agents (.github/agents).
# Edit only the .github/agents files, then run this script on either Mac.
set -e
cd "$(dirname "$0")/.."
mkdir -p .opencode/agents
for f in .github/agents/*.agent.md; do
  name="$(basename "$f" .agent.md)"
  out=".opencode/agents/$name.md"
  {
    echo "---"
    sed -n '2,/^---$/p' "$f" | sed '$d' | grep -v '^name:'
    echo "mode: subagent"
    if [ "$name" = "code-reviewer" ]; then
      echo "permissions:"
      echo "  - action: edit"
      echo "    resource: \"*\""
      echo "    effect: deny"
    fi
    echo "---"
    sed "1,/^---$/d" "$f"
  } > "$out"
done
echo "Synced $(ls .opencode/agents | wc -l | tr -d ' ') agents to .opencode/agents"
