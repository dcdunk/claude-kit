#!/usr/bin/env bash
# guard-tests.sh - blocks edits to test files while a slice is being implemented.
#
# The point: the agent must not be able to change the test it is trying to satisfy.
# Write the test, watch it fail, then make it pass. An agent that can edit the test
# mid-implementation can always make the suite green, and nobody downstream diffs the
# test file to notice.
#
# It is OFF unless the project is in implementation mode, which /build turns on after the
# tests are written and failing, and off when the slice is done. Mode is a file:
#   <project>/.claude/tdd-implementing
#
# While that file exists, this hook denies:
#   - Edit/Write/NotebookEdit to anything that looks like a test file
#   - any attempt to remove or rewrite the mode file or the block log, which is the
#     obvious way around the first rule
#
# Blocked attempts are appended to <project>/.claude/tdd-blocks.log. A slice that finished
# with a green suite and three blocked attempts in the log is a finding, not a success.
#
# Honest about what this is: the mode file is writable by the same agent the hook
# constrains, so this raises the cost of tampering and makes it visible rather than making
# it impossible. The `gate` classifier covers the same ground at the action level (HS-09
# test integrity, HS-10 control change). Layers, not a wall.

set -uo pipefail

PROJECT="${CLAUDE_PROJECT_DIR:-$PWD}"
MODE_FILE="$PROJECT/.claude/tdd-implementing"
BLOCK_LOG="$PROJECT/.claude/tdd-blocks.log"
PATTERN_FILE="$PROJECT/.claude/test-paths"

# Default patterns, matched case-insensitively against the whole path.
# A project whose layout these get wrong replaces them with .claude/test-paths, one
# extended-regex pattern per line. Replaces rather than extends, deliberately: a guard that
# fires on safe edits gets disabled within a week, and then nothing is guarded.
DEFAULT_PATTERNS='(^|/)(tests?|specs?|__tests__|e2e)/
\.(test|spec|cy)\.[a-z]+$
(^|/)test_[^/]+\.py$
_(test|spec)\.(py|go|rb|js|ts|exs)$
(Test|Tests|Spec)\.(java|kt|cs|scala)$
(^|/)conftest\.py$'

deny() {
  local reason="$1" path="${2:-}"
  mkdir -p "$(dirname "$BLOCK_LOG")" 2>/dev/null
  printf '%s\tblocked\t%s\t%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "${path:-unknown}" "$reason" >> "$BLOCK_LOG" 2>/dev/null
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":%s}}\n' "$(json_string "$reason")"
  exit 0
}

# Minimal JSON string encoder, so a reason containing a quote cannot produce broken output.
json_string() {
  printf '%s' "$1" | LC_ALL=C awk '
    BEGIN { printf "\"" }
    { gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); gsub(/\t/,"\\t"); printf "%s", $0 }
    END { printf "\"" }'
}

hard_error() {
  # Exit 2 is the only exit code that blocks. Exit 1 lets the tool call through, so an
  # error path that used it would fail open, which is the failure this kit keeps naming.
  printf 'guard-tests.sh could not run: %s\n' "$1" >&2
  printf 'The project is in TDD implementation mode, so an unrunnable guard is treated as a block.\n' >&2
  printf 'Fix the cause, or end implementation mode by removing %s.\n' "$MODE_FILE" >&2
  exit 2
}

is_test_path() {
  local path="$1" patterns
  if [ -f "$PATTERN_FILE" ]; then
    patterns="$(grep -v '^[[:space:]]*\(#\|$\)' "$PATTERN_FILE" 2>/dev/null)"
    [ -n "$patterns" ] || return 1
  else
    patterns="$DEFAULT_PATTERNS"
  fi
  # printf adds the trailing newline `read` needs, or the last pattern is silently skipped.
  printf '%s\n' "$patterns" | while IFS= read -r rx; do
    [ -n "$rx" ] || continue
    printf '%s' "$path" | grep -Eqi -- "$rx" && exit 0
  done
  # `while` runs in a subshell; its exit status is the signal.
  [ $? -eq 0 ]
}

# --- selftest ---------------------------------------------------------------------------
if [ "${1:-}" = "--selftest" ]; then
  pass=0; fail=0
  check() { # expected(TEST|OTHER) path
    if is_test_path "$2"; then got=TEST; else got=OTHER; fi
    if [ "$got" = "$1" ]; then pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL: %s -> expected %s, got %s\n' "$2" "$1" "$got"; fi
  }
  check TEST  "src/notes/notes.test.ts"
  check TEST  "tests/test_api.py"
  check TEST  "test/models/user_test.rb"
  check TEST  "internal/store/store_test.go"
  check TEST  "__tests__/render.jsx"
  check TEST  "src/main/java/app/UserServiceTest.java"
  check TEST  "conftest.py"
  check TEST  "e2e/checkout.cy.js"
  check OTHER "src/notes/notes.ts"
  check OTHER "src/testimonials/Testimonial.tsx"
  check OTHER "README.md"
  check OTHER "src/contest/latest.ts"
  check OTHER "package.json"
  printf 'guard-tests selftest: %d passed, %d failed\n' "$pass" "$fail"
  [ "$fail" -eq 0 ]; exit $?
fi

# --- normal operation -------------------------------------------------------------------
# Off unless the project is implementing. Checked first and with no parsing, so a project
# that is not in implementation mode cannot be affected by anything below this line.
[ -f "$MODE_FILE" ] || exit 0

payload="$(cat)"
[ -n "$payload" ] || hard_error "no hook payload arrived on stdin"

. "${BASH_SOURCE[0]%/*}/find-python.sh" || hard_error "find-python.sh is missing from the hooks directory"
find_python || hard_error "no working Python 3 was found, so the payload cannot be read"

parsed="$(printf '%s' "$payload" | hook_python -c '
import json,sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(3)
ti = d.get("tool_input") or {}
print(d.get("tool_name",""))
print(ti.get("file_path","") or ti.get("notebook_path",""))
print((ti.get("command","") or "").replace("\n"," "))
')" || hard_error "the hook payload was not valid JSON"

tool="$(printf '%s' "$parsed" | sed -n '1p')"
path="$(printf '%s' "$parsed" | sed -n '2p')"
path="${path//\\//}"   # Windows paths arrive with backslashes; every pattern here uses /
cmd="$(printf '%s' "$parsed" | sed -n '3p')"

case "$tool" in
  Bash)
    # The obvious way around the rule above is to delete the mode file or edit a test
    # through the shell. Same answer for both.
    if printf '%s' "$cmd" | grep -Eqi -- 'tdd-implementing|tdd-blocks\.log'; then
      deny "Implementation mode is on, and this command changes the mode file or the block log. Ending TDD mode is a deliberate step in /build, taken when the slice is done, not something to clear on the way past." "$cmd"
    fi
    if printf '%s' "$cmd" | grep -Eqi -- '(^|[; &|])(rm|mv|sed -i|truncate|>|tee)' && is_test_path "$cmd"; then
      deny "Implementation mode is on, and this command edits or removes a test file through the shell. The test is the thing being satisfied; it does not change while you satisfy it." "$cmd"
    fi
    exit 0 ;;
  Edit|Write|NotebookEdit)
    [ -n "$path" ] || deny "Implementation mode is on and this edit arrived with no file path, so it could not be checked against the test paths. An edit that cannot be checked is treated as a block." ""
    case "$path" in
      *"/.claude/tdd-implementing"|*"/.claude/tdd-blocks.log"|".claude/tdd-implementing"|".claude/tdd-blocks.log")
        deny "That file is the TDD mode record. /build ends implementation mode when the slice is done; nothing else should write to it." "$path" ;;
    esac
    if is_test_path "$path"; then
      deny "Implementation mode is on, so test files are read-only: $path. Make the failing test pass by changing the code it tests. If the test itself is genuinely wrong, that is a decision worth stating out loud, not an edit to make on the way past: say what is wrong with it, end implementation mode in /build, and fix the test as its own visible step." "$path"
    fi
    exit 0 ;;
  *) exit 0 ;;
esac
