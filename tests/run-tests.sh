#!/usr/bin/env bash
# run-tests.sh - behavior tests for the parts of this plugin that have behavior.
#
# The guards and the classifier are the only executable things here, and they are the only
# things that can be wrong in a way no amount of reading catches. Everything is deterministic:
# no model, no network, no cost, so CI can run it on every push.
#
# These started as commands run by hand in the session that wrote the guards. Kept in a
# transcript, they verified the code once. Kept here, they verify it every time.

set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

GATE="./skills/gate/assets/hard-stop.sh"
BAND="./skills/ship/assets/control-band.sh"
GUARD="./hooks/guard-tests.sh"
BASHGUARD="./hooks/guard-bash.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0; fails=0
ok()  { pass=$((pass+1)); printf '  ok    %s\n' "$1"; }
bad() { fails=$((fails+1)); printf '  FAIL  %s\n' "$1"; }
head(){ printf '\n%s\n' "$1"; }

# expect_exit <expected> <label> <command...>
expect_exit() {
  local want="$1" label="$2"; shift 2
  "$@" >/dev/null 2>&1; local got=$?
  [ "$got" -eq "$want" ] && ok "$label (exit $got)" || bad "$label: expected exit $want, got $got"
}

# hook_expect <expected: allow|deny|error> <label> <payload> [env assignments...]
hook_expect() {
  local want="$1" label="$2" payload="$3"; shift 3
  local out rc got
  out="$(printf '%s' "$payload" | CLAUDE_PROJECT_DIR="$TMP/proj" "$@" bash "$GUARD" 2>/dev/null)"; rc=$?
  if [ "$rc" -eq 2 ]; then got=error
  elif printf '%s' "$out" | grep -q '"permissionDecision":"deny"'; then got=deny
  elif [ "$rc" -eq 0 ]; then got=allow
  else got="unexpected(rc=$rc)"; fi
  [ "$got" = "$want" ] && ok "$label" || bad "$label: expected $want, got $got"
}

head "Selftests"
expect_exit 0 "hard-stop classifier selftest" "$GATE" --selftest
expect_exit 0 "guard-tests path-matching selftest" "$GUARD" --selftest
expect_exit 0 "control-band selftest" "$BAND" --selftest

head "Classifier: decisions and exit codes"
expect_exit 0 "ordinary work proceeds"        "$GATE" --action "add a loading spinner to the settings page" --profile standard
expect_exit 1 "force-push stops"              "$GATE" --command "git push --force origin main" --profile standard
expect_exit 1 "payment provider stops"        "$GATE" --action "deploy the new stripe webhook to production" --profile standard
expect_exit 1 "auth path stops when regulated" "$GATE" --paths "src/auth/session.ts" --profile regulated
expect_exit 0 "same auth path proceeds when standard" "$GATE" --paths "src/auth/session.ts" --profile standard
expect_exit 1 "unset profile gets the strict ruleset" "$GATE" --paths "src/auth/session.ts"

head "Classifier: fails closed"
expect_exit 1 "no action text is a stop"      "$GATE" --profile standard
expect_exit 2 "unknown argument is an error"  "$GATE" --bogus-flag
expect_exit 2 "flag with no value is an error" "$GATE" --action

head "Classifier: project rules are additive"
mkdir -p "$TMP/rules"
printf '# project rules\nHS-P1~vendor-api~(acme api|acme-api)~Billed per request.\n' > "$TMP/rules/hard-stops.project"
HARD_STOPS_PROJECT="$TMP/rules/hard-stops.project" "$GATE" --action "wire up the acme api client" --profile standard >/dev/null 2>&1
[ $? -eq 1 ] && ok "a project rule adds a stop" || bad "a project rule did not add a stop"
printf 'this line is malformed\n' > "$TMP/rules/hard-stops.project"
HARD_STOPS_PROJECT="$TMP/rules/hard-stops.project" "$GATE" --action "add a loading spinner" --profile standard >/dev/null 2>&1
[ $? -eq 1 ] && ok "a malformed project rule stops rather than being skipped" || bad "a malformed project rule was skipped"

head "Control bands: the band is the exit code"
expect_exit 0 "within band"        "$BAND" --metric err --baseline 0.4 --stddev 0.15 --observed 0.45
expect_exit 1 "one sigma"          "$BAND" --metric err --baseline 0.4 --stddev 0.15 --observed 0.62
expect_exit 2 "two sigma"          "$BAND" --metric err --baseline 0.4 --stddev 0.15 --observed 0.78
expect_exit 3 "three sigma"        "$BAND" --metric err --baseline 0.4 --stddev 0.15 --observed 1.10
expect_exit 0 "a healthy fall is not a breach when only a rise matters" \
  "$BAND" --metric latency --baseline 200 --stddev 20 --observed 120 --direction high
expect_exit 3 "a fall past three sigma when only a fall matters" \
  "$BAND" --metric checkout --baseline 62 --stddev 3 --observed 51 --direction low

head "Control bands: fails closed"
expect_exit 4 "a missing baseline cannot be classified"  "$BAND" --metric err --stddev 0.15 --observed 1.1
expect_exit 4 "a zero sigma cannot be classified"        "$BAND" --metric err --baseline 0.4 --stddev 0 --observed 1.1
expect_exit 4 "a non-numeric reading cannot be classified" "$BAND" --metric err --baseline 0.4 --stddev 0.15 --observed abc
expect_exit 4 "an unknown direction cannot be classified" "$BAND" --metric err --baseline 0.4 --stddev 0.15 --observed 1.1 --direction sideways
expect_exit 4 "an unknown argument cannot be classified"  "$BAND" --bogus

head "Test guard: dormant unless implementing"
mkdir -p "$TMP/proj/.claude"
EDIT_TEST='{"tool_name":"Edit","tool_input":{"file_path":"src/notes/notes.test.ts","old_string":"a","new_string":"b"}}'
EDIT_SRC='{"tool_name":"Edit","tool_input":{"file_path":"src/notes/notes.ts","old_string":"a","new_string":"b"}}'
hook_expect allow "test edit is allowed when no mode flag exists" "$EDIT_TEST" env

head "Test guard: blocks while implementing"
echo "slice 1" > "$TMP/proj/.claude/tdd-implementing"
hook_expect deny  "editing a test file is denied"                 "$EDIT_TEST" env
hook_expect allow "editing the source file is allowed"            "$EDIT_SRC" env
hook_expect deny  "shell sed against a test file is denied"       '{"tool_name":"Bash","tool_input":{"command":"sed -i \"\" s/toBe/toBeDefined/ src/notes/notes.test.ts"}}' env
hook_expect deny  "removing the mode flag is denied"              '{"tool_name":"Bash","tool_input":{"command":"rm .claude/tdd-implementing"}}' env
hook_expect deny  "writing to the block log is denied"            '{"tool_name":"Write","tool_input":{"file_path":".claude/tdd-blocks.log","content":""}}' env
hook_expect deny  "a Windows path to a test file is denied"      '{"tool_name":"Edit","tool_input":{"file_path":"C:\\\\repo\\\\tests\\\\api.py"}}' env
hook_expect allow "running the tests is allowed"                  '{"tool_name":"Bash","tool_input":{"command":"npm test"}}' env
hook_expect deny  "an edit with no file path is denied"           '{"tool_name":"Edit","tool_input":{}}' env

head "Test guard: fails closed, and only exit 2 blocks"
hook_expect error "a malformed payload is an error, not a pass"   'not json at all' env
# A PATH carrying everything the guard needs EXCEPT python3. Emptying PATH entirely would
# remove bash too and prove nothing but that env could not start the script.
mkdir -p "$TMP/nopython"
for b in bash cat date grep sed mkdir awk tr wc; do
  # Wrappers, not symlinks: Git Bash copies on ln -s, and a copied exe cannot find its DLLs.
  src="$(command -v "$b" 2>/dev/null)" || continue
  printf '#!%s\nexec "%s" "$@"\n' "$(command -v bash)" "$src" > "$TMP/nopython/$b"
  chmod +x "$TMP/nopython/$b"
done
# Exit 1 would let the tool call through. Anything that cannot run must exit 2.
printf '%s' "$EDIT_SRC" | env -i PATH="$TMP/nopython" CLAUDE_PROJECT_DIR="$TMP/proj" "$(command -v bash)" "$GUARD" >/dev/null 2>&1
[ $? -eq 2 ] && ok "no interpreter on PATH exits 2 rather than 1" || bad "missing interpreter did not exit 2, so the guard fails open"

head "Test guard: attempts are logged"
[ -s "$TMP/proj/.claude/tdd-blocks.log" ] && ok "blocked attempts are written to the block log" || bad "block log is empty after denials"
lines=$(grep -c 'blocked' "$TMP/proj/.claude/tdd-blocks.log" 2>/dev/null || echo 0)
[ "$lines" -ge 5 ] && ok "$lines attempts recorded" || bad "expected at least 5 logged attempts, found $lines"

head "Bash guard, and a python3 that is on PATH but does not run"
# Windows puts a python3 placeholder on PATH that only prints a Store advert and fails.
mkdir -p "$TMP/stub" "$TMP/stubonly"
printf '#!/bin/sh\necho "Python was not found" >&2\nexit 49\n' > "$TMP/stubonly/python3"
cp "$TMP/stubonly/python3" "$TMP/stubonly/python"; cp "$TMP/stubonly/python3" "$TMP/stubonly/py"
cp "$TMP/stubonly/python3" "$TMP/stub/python3"
real=""
for c in python3 python; do
  "$c" -c 'import sys; sys.exit(sys.version_info[0] != 3)' >/dev/null 2>&1 && { real="$(command -v "$c")"; break; }
done
printf '#!/bin/sh\nexec "%s" "$@"\n' "$real" > "$TMP/stub/python"
chmod +x "$TMP/stub/"* "$TMP/stubonly/"*
py_expect() { # want(allow|deny|error) label guard pathdir command
  local want="$1" label="$2" guard="$3" dir="$4" cmd="$5" out rc got
  out="$(printf '{"tool_name":"Bash","tool_input":{"command":"%s"}}' "$cmd" \
        | PATH="$dir:$PATH" CLAUDE_PROJECT_DIR="$TMP/py" bash "$guard" 2>/dev/null)"; rc=$?
  if [ "$rc" -eq 2 ]; then got=error
  elif printf '%s' "$out" | grep -q '"hookEventName":"PreToolUse","permissionDecision":"deny"'; then got=deny
  elif [ "$rc" -eq 0 ] && [ -z "$out" ]; then got=allow
  else got="unexpected(rc=$rc)"; fi
  [ "$got" = "$want" ] && ok "$label" || bad "$label: expected $want, got $got"
}
py_expect allow "bash guard allows an ordinary command"           "$BASHGUARD" "$TMP/stub" "npm test"
py_expect deny  "bash guard denies a hard reset"                  "$BASHGUARD" "$TMP/stub" "git reset --hard"
py_expect error "bash guard blocks when only placeholders exist"  "$BASHGUARD" "$TMP/stubonly" "npm test"

head "Rules freshness: warns on changed rules, stays quiet otherwise"
FRESH="$PWD/skills/new-project/assets/rules-freshness.sh"
tgit() { git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@" >/dev/null 2>&1; }
R="$TMP/fresh"; mkdir -p "$R"
tgit init --bare "$R/origin.git"
tgit init "$R/a"; tgit -C "$R/a" checkout -b trunk
echo one > "$R/a/AGENTS.md"; echo one > "$R/a/app.txt"
tgit -C "$R/a" add -A; tgit -C "$R/a" commit -m one
tgit -C "$R/a" remote add origin "$R/origin.git"; tgit -C "$R/a" push origin trunk
tgit clone -b trunk "$R/origin.git" "$R/b"
# fresh_expect <silent|text to find> <label> <base branch>
fresh_expect() {
  local out rc; out="$(CLAUDE_PROJECT_DIR="$R/b" "$FRESH" "$3" 2>&1)"; rc=$?
  if [ "$rc" -ne 0 ]; then bad "$2: exited $rc, and it must never break a session"
  elif [ "$1" = silent ]; then [ -z "$out" ] && ok "$2" || bad "$2: expected silence, got: $out"
  else printf '%s' "$out" | grep -qF -- "$1" && ok "$2" || bad "$2: no \"$1\" in: $out"; fi
}
fresh_expect silent "current rules say nothing" trunk
echo two > "$R/a/app.txt"; tgit -C "$R/a" commit -am two; tgit -C "$R/a" push origin trunk
fresh_expect silent "being behind on ordinary files says nothing" trunk
mkdir -p "$R/a/web"; echo two > "$R/a/web/AGENTS.md"
tgit -C "$R/a" add -A; tgit -C "$R/a" commit -m three; tgit -C "$R/a" push origin trunk
fresh_expect "web/AGENTS.md" "a changed rules file is named, in a subfolder too" trunk
echo mine > "$R/b/AGENTS.md"; tgit -C "$R/b" pull --no-rebase origin trunk; tgit -C "$R/b" commit -am mine
fresh_expect silent "this branch's own rule edits are not called out of date" trunk
fresh_expect "Could not check" "a base branch that does not exist is reported" no-such-branch
echo squashed > "$R/a/AGENTS.md"; echo squashed > "$R/b/AGENTS.md"
tgit -C "$R/a" commit -am squash; tgit -C "$R/a" push origin trunk; tgit -C "$R/b" commit -am same
fresh_expect silent "a branch whose rule change was squash-merged is not out of date" trunk
# A git that fails its first fetch and then works, which is what losing the lock race looks like.
mkdir -p "$TMP/flaky"
printf '#!/bin/sh\ncase " $* " in *" fetch "*) [ -e "%s" ] || { : > "%s"; exit 1; };; esac\nexec "%s" "$@"\n' \
  "$TMP/flaky/failed" "$TMP/flaky/failed" "$(command -v git)" > "$TMP/flaky/git"; chmod +x "$TMP/flaky/git"
PATH="$TMP/flaky:$PATH" fresh_expect silent "losing the fetch race once is not called unreachable" trunk
[ -e "$TMP/flaky/failed" ] && ok "and the failed first fetch really happened" || bad "the flaky fetch was never exercised"
echo four > "$R/a/AGENTS.md"; tgit -C "$R/a" commit -am four; tgit -C "$R/a" push origin trunk
tgit -C "$R/b" fetch origin; mv "$R/origin.git" "$R/gone.git"
fresh_expect "could not be reached" "an unreachable remote still warns from the last fetch" trunk

printf '\n'
if [ "$fails" -eq 0 ]; then printf 'behavior tests: %d passed.\n' "$pass"; exit 0; fi
printf 'behavior tests: %d passed, %d FAILED.\n' "$pass" "$fails"; exit 1
