#!/usr/bin/env bash
# Blocks a small set of genuinely destructive commands.
# Deliberately narrow: a guard that fires on safe commands gets disabled within a week.
set -uo pipefail

payload="$(cat)"
cmd="$(printf '%s' "$payload" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("command",""))' 2>/dev/null || true)"

deny() {
  printf '{"hookSpecificOutput":{"permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$1"
  exit 0
}

case "$cmd" in
  *"rm -rf /"*|*"rm -rf ~"*|*"rm -rf ."*)
    deny "Refusing recursive delete of a root, home, or cwd path. Delete a specific named path instead." ;;
  *"git push --force"*|*"git push -f"*)
    case "$cmd" in
      *"--force-with-lease"*) ;;
      *) deny "Use --force-with-lease instead of --force, so a push cannot clobber commits you have not seen." ;;
    esac ;;
  *"git reset --hard"*)
    deny "git reset --hard discards uncommitted work irreversibly. Stash first, or say explicitly that the changes are disposable." ;;
  *"DROP TABLE"*|*"DROP DATABASE"*|*"TRUNCATE "*)
    deny "Destructive schema or data command. Confirm the target environment out loud before running this." ;;
esac
exit 0
