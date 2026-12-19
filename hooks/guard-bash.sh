#!/usr/bin/env bash
# Blocks a small set of genuinely destructive commands.
# Deliberately narrow: a guard that fires on safe commands gets disabled within a week.
set -uo pipefail

hard_error() {
  # Exit 2 is the only exit code that blocks.
  printf 'guard-bash.sh could not run: %s\n' "$1" >&2
  printf 'A command that cannot be checked is treated as a block.\n' >&2
  exit 2
}

payload="$(cat)"
[ -n "$payload" ] || exit 0
. "${BASH_SOURCE[0]%/*}/find-python.sh" || hard_error "find-python.sh is missing from the hooks directory"
find_python || hard_error "no working Python 3 was found, so the command cannot be read"
cmd="$(printf '%s' "$payload" | hook_python -c 'import json,sys; print((json.load(sys.stdin).get("tool_input") or {}).get("command","") or "")' 2>/dev/null)" \
  || hard_error "the hook payload was not valid JSON"

deny() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$1"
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
