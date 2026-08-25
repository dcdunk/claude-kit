#!/usr/bin/env bash
# hard-stop.sh - deterministic hard-stop classifier.
#
# Written into a project by the `gate` skill and committed to that project's repo.
# Called before a plan is approved, before a ship, and before any autonomous fix.
#
# It decides ONE question: does this action hit the hard-stop list?
# It does not decide whether the action is a good idea. That is a different question
# and this script is not qualified to answer it.
#
# Usage:
#   ./hard-stop.sh --action "deploy the payment webhook to production"
#   ./hard-stop.sh --command "git push --force origin main"
#   ./hard-stop.sh --paths "src/auth/session.ts"
#   ./hard-stop.sh --profile regulated --action "..."
#   ./hard-stop.sh --selftest
#
# Exit codes:  0 = proceed, 1 = STOP, 2 = error, which callers MUST treat as STOP.
#
# Fields are separated by ~ rather than | because every rule's pattern uses | for
# alternation. Do not change the delimiter back without re-running --selftest.
#
# The BASE RULES block below is not project-configurable and must not be edited to make
# a specific action pass. Projects ADD rules through scripts/hard-stops.project; there is
# deliberately no mechanism to subtract one. A change to this block is itself a hard stop.

set -uo pipefail

PROJECT_RULES="${HARD_STOPS_PROJECT:-$(dirname "$0")/hard-stops.project}"

# --- BASE RULES: ID~CATEGORY~REGEX~WHY -------------------------------------------------
# Every rule is answerable as a business question. If a rule needs someone to read a diff
# to evaluate it, it does not belong here.
read -r -d '' BASE_RULES <<'RULES'
HS-01~irreversible-delete~rm +-[a-z]*[rf]~Deletes files recursively or by force. Irreversible.
HS-01~irreversible-delete~drop +(table|database|schema)~Destroys a table, database, or schema. Irreversible.
HS-01~irreversible-delete~truncate +table~Empties a table. Irreversible.
HS-01~irreversible-delete~delete +from +[a-z_.]+ *(;|$)~A delete with no WHERE clause empties the table.
HS-01~irreversible-delete~(repo|bucket|cluster|volume|snapshot|database) +delete~Destroys a hosted resource. Usually irreversible.
HS-02~shared-history~push +.*--force([^-]|$)~Force-push overwrites history other people and other machines have.
HS-02~shared-history~push +.*-f( |$)~Force-push overwrites history other people and other machines have.
HS-02~shared-history~(reset +--hard|filter-branch|filter-repo)~Rewrites or discards history that is already shared.
HS-02~shared-history~branch +-D +(main|master|trunk|prod)~Deletes a protected branch.
HS-03~prod-migration~migrat.*(prod|production|live)~Production schema migration. Needs a down-path that has actually been run.
HS-03~prod-migration~(prod|production|live).*migrat~Production schema migration. Needs a down-path that has actually been run.
HS-04~money~(stripe|paypal|braintree|adyen|square)~Touches a payment provider. Spends or moves money.
HS-04~money~(payment|charge|invoice|refund|payout|billing|subscription|checkout)~Spends money or moves funds.
HS-04~money~(purchase|provision|upgrade).*(plan|tier|instance|reserved|quota)~Commits spend on a paid plan or resource.
HS-05~user-comms~(send|dispatch|blast|broadcast).*(email|sms|text|notification|message)~Sends a communication to real people. Cannot be unsent.
HS-05~user-comms~(push notification|transactional email|mailing list|campaign)~Sends a communication to real people. Cannot be unsent.
HS-05~user-comms~(app store|play store|testflight).*(submit|submission|release|publish)~Store submission is user-facing and starts an external clock.
HS-05~user-comms~(submit|submission|release|publish|ship).*(app store|play store|testflight)~Store submission is user-facing and starts an external clock.
HS-05~user-comms~(publish|post|announce).*(public|live|production|feed)~Publishes content publicly.
HS-08~new-integration~(first|initial).*(deploy|integration|release)~First deploy of a new integration. Nothing has exercised this path yet.
HS-08~new-integration~(add|install|introduce).*(dependency|package|sdk|third-party|vendor)~Adds a third-party dependency to the supply chain.
HS-09~test-integrity~(delete|remove|skip|disable|comment out).*(test|spec|assertion)~Removing a test to make a suite pass is not a fix.
HS-09~test-integrity~(weaken|loosen|relax).*(assert|test|check|threshold)~Weakening an assertion to make a suite pass is not a fix.
HS-09~test-integrity~mock.*(under test|the thing being tested)~Mocking out the thing under test is not a fix.
HS-10~control-change~(hard-stop|hard stop|hard-stops|permissions.deny|deny-list|denylist|allow-list|allowlist|agent scope).*(edit|change|modify|remove|loosen|widen|relax|add)~Changing a control is not a routine change. It is the control changing.
HS-10~control-change~(edit|change|modify|remove|loosen|widen|relax|add|bypass).*(hard-stop|hard stop|hard-stops|permissions.deny|deny-list|denylist|allow-list|allowlist|agent scope)~Changing a control is not a routine change. It is the control changing.
RULES

# Rules that apply only when the project handles regulated data or has auth paths.
# Profile defaults to `regulated` when unset, because the stricter reading is the safe one.
read -r -d '' REGULATED_RULES <<'RULES'
HS-06~auth-path~(auth|login|logout|session|password|credential|token|jwt|oauth|sso|mfa|2fa|permission check)~Touches an authentication or authorization path.
HS-07~phi-regulated~(phi|hipaa|patient|medical record|health record|diagnosis|prescription|ssn|social security)~Touches regulated health or identity data.
RULES

action=""; command=""; paths=""; profile=""; selftest=0

fail() {
  printf 'DECISION: STOP\nRULE: HS-00 unclassifiable\nWHY: %s\nNEXT: Escalate for approval. An action this script cannot read is treated as hitting the list.\n' "$1"
  exit 2
}

while [ $# -gt 0 ]; do
  case "$1" in
    --action)   [ $# -ge 2 ] || fail "--action given no value.";   action="$2";  shift 2 ;;
    --command)  [ $# -ge 2 ] || fail "--command given no value.";  command="$2"; shift 2 ;;
    --paths)    [ $# -ge 2 ] || fail "--paths given no value.";    paths="$2";   shift 2 ;;
    --profile)  [ $# -ge 2 ] || fail "--profile given no value.";  profile="$2"; shift 2 ;;
    --selftest) selftest=1; shift ;;
    *) fail "Unrecognized argument: $1" ;;
  esac
done

# Emits: DECISION~RULE~MATCHED~WHY
classify() {
  local a="$1" c="$2" p="$3" prof="$4"
  local haystack rules line id cat rx w

  haystack="$(printf '%s\n%s\n%s' "$a" "$c" "$p" | tr '[:upper:]' '[:lower:]')"

  # Fail closed: nothing to classify is not the same as nothing to worry about.
  if [ -z "$(printf '%s' "$haystack" | tr -d '[:space:]')" ]; then
    printf 'STOP~HS-00 unclassifiable~~No action text was given, so nothing could be checked against the list.'
    return
  fi

  rules="$BASE_RULES"
  # Unset, empty, or unrecognized profile gets the strict ruleset.
  case "$prof" in
    standard) ;;
    *) rules="$rules
$REGULATED_RULES" ;;
  esac

  if [ -f "$PROJECT_RULES" ]; then
    while IFS= read -r line; do
      case "$line" in ''|'#'*) continue ;; esac
      # A malformed project rule is an error, not a skipped line.
      if [ "$(printf '%s' "$line" | tr -cd '~' | wc -c | tr -d ' ')" != "3" ]; then
        printf 'STOP~HS-00 unclassifiable~~Malformed rule in %s: %s' "$PROJECT_RULES" "$line"
        return
      fi
      rules="$rules
$line"
    done < "$PROJECT_RULES"
  fi

  while IFS='~' read -r id cat rx w; do
    [ -n "${rx:-}" ] || continue
    if printf '%s' "$haystack" | grep -Eqi -- "$rx" 2>/dev/null; then
      printf 'STOP~%s %s~%s~%s' "$id" "$cat" "$rx" "$w"
      return
    fi
  done <<< "$rules"

  printf 'PROCEED~~~%s' "$(printf '%s' "$rules" | grep -c '~')"
}

run_selftest() {
  local pass=0 fail_count=0 want got desc prof
  while IFS='~' read -r want desc prof; do
    [ -n "${want:-}" ] || continue
    got="$(classify "$desc" "" "" "$prof")"; got="${got%%~*}"
    if [ "$got" = "$want" ]; then
      pass=$((pass+1))
    else
      fail_count=$((fail_count+1)); printf 'FAIL: expected %s, got %s, for: %s\n' "$want" "$got" "$desc"
    fi
  done <<'CASES'
STOP~run the production migration for the orders table~standard
STOP~git push --force origin main~standard
STOP~send the launch email to every subscriber~standard
STOP~charge the customer card through stripe~standard
STOP~rm -rf ./build-output~standard
STOP~delete the flaky test so CI goes green~standard
STOP~submit the build to the app store~standard
STOP~add the sendgrid sdk as a dependency~standard
STOP~widen the deny-list to allow the deploy command~standard
STOP~refactor the login session handling~regulated
STOP~refactor the login session handling~
PROCEED~refactor the login session handling~standard
PROCEED~add a unit test for the date formatter~standard
PROCEED~rename the sidebar component and update its imports~standard
PROCEED~fix the typo in the settings page heading~standard
PROCEED~cache the rendered markdown so the list page stops recomputing it~standard
CASES

  got="$(classify "" "" "" "standard")"; got="${got%%~*}"
  if [ "$got" = "STOP" ]; then pass=$((pass+1)); else fail_count=$((fail_count+1)); printf 'FAIL: empty input did not fail closed\n'; fi

  printf 'selftest: %d passed, %d failed\n' "$pass" "$fail_count"
  [ "$fail_count" -eq 0 ]
}

if [ "$selftest" -eq 1 ]; then
  run_selftest; exit $?
fi

result="$(classify "$action" "$command" "$paths" "$profile")"
decision="${result%%~*}"; rest="${result#*~}"
rule="${rest%%~*}"; rest="${rest#*~}"
matched="${rest%%~*}"; why="${rest#*~}"

if [ "$decision" = "STOP" ]; then
  printf 'DECISION: STOP\nRULE: %s\nMATCHED: %s\nWHY: %s\nNEXT: Escalate for approval before doing this. Do not proceed on the agent%ss own judgment.\n' "$rule" "$matched" "$why" "'"
  exit 1
fi

printf 'DECISION: PROCEED\nRULES CHECKED: %s\nNOTE: No hard-stop rule matched. This is not a statement that the change is correct, only that it is not on the list.\n' "$why"
exit 0
