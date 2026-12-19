#!/usr/bin/env bash
# guard-deploy.sh - routes deploy-shaped commands through the hard-stop classifier, and
# requires a single-use approval for anything aimed at production.
#
# /gate is called by three skills. A skill can forget; a hook cannot. This is the same
# classifier, wired where it cannot be skipped.
#
# Two independent conditions, either of which denies:
#
#   1. The hard-stop classifier says STOP, or cannot classify the command.
#   2. The command targets production and there is no matching approval token.
#
# Routing is deliberately over-inclusive. A command that looks like a deploy but is not gets
# handed to the classifier, which will say PROCEED, so the cost of a false match is one
# subprocess. Under-matching costs a production deploy nobody authorized.
#
# The approval token is <project>/.claude/deploy-approved, containing the exact command
# approved, on one line. It is consumed on use: one token, one deploy. A token cannot be
# left switched on, which is the failure mode of every "approved until further notice" flag.

set -uo pipefail

PROJECT="${CLAUDE_PROJECT_DIR:-$PWD}"
TOKEN="$PROJECT/.claude/deploy-approved"
APPROVAL_LOG="$PROJECT/.claude/deploy-approvals.log"
EXTRA_PATTERNS="$PROJECT/.claude/deploy-commands"

# Project's own copy first, since that is the one its rules extend. The plugin's copy is the
# fallback so this hook still classifies in a repo that has not run /gate yet.
CLASSIFIER="$PROJECT/scripts/hard-stop.sh"
[ -x "$CLASSIFIER" ] || CLASSIFIER="${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}/skills/gate/assets/hard-stop.sh"

# Word-ish boundaries rather than \b, which differs between BSD and GNU grep. "deployment"
# must not match "deploy", or every command that mentions a deploy gets routed, and a read
# command whose text contains "production" would be denied outright.
DEPLOY_PATTERNS='(^|[^a-z])(deploy|release|publish|promote)([^a-z]|$)
(npm|yarn|pnpm) +publish
gh +release +create
(fly|vercel|netlify|wrangler|serverless|sls|sam|cdk|amplify|eb) +deploy
(^|[^a-z])(vercel|netlify)([^a-z]|$)
(terraform|tofu) +apply
kubectl +(apply|rollout|set +image)
helm +(install|upgrade)
docker +push
(eas|fastlane) +(submit|deploy|release)
(alembic +upgrade|prisma +migrate +deploy|(rails|rake) +db:migrate|(php +)?artisan +migrate|flyway +migrate|dbmate +up)
(pip|twine) +upload
cargo +publish'

PROD_PATTERNS='(^|[^a-z])(prod|production|live)([^a-z]|$)
--prod([^a-z]|$)
-e +prod
--env(ironment)?[= ]+prod'

matches_any() { # text, newline-separated patterns
  local text="$1" patterns="$2" rx
  printf '%s\n' "$patterns" | while IFS= read -r rx; do
    [ -n "$rx" ] || continue
    printf '%s' "$text" | grep -Eqi -- "$rx" && exit 0
  done
  [ $? -eq 0 ]
}

# Reading about a deploy is not deploying. These never reach the classifier, so a search
# whose text happens to contain "production" cannot be denied.
READ_ONLY_LEAD='^[[:space:]]*(grep|rg|ag|cat|less|more|head|tail|ls|find|echo|printf|wc|diff|stat|which|man|git (log|diff|show|status|branch))([[:space:]]|$)'

is_deploy() {
  local cmd="$1" patterns="$DEPLOY_PATTERNS"
  printf '%s' "$cmd" | grep -Eqi -- "$READ_ONLY_LEAD" && return 1
  # Projects ADD commands here. There is no subtract: a deploy this hook does not see is a
  # deploy nobody authorized.
  if [ -f "$EXTRA_PATTERNS" ]; then
    patterns="$patterns
$(grep -v '^[[:space:]]*\(#\|$\)' "$EXTRA_PATTERNS" 2>/dev/null)"
  fi
  matches_any "$cmd" "$patterns"
}

is_production() { matches_any "$1" "$PROD_PATTERNS"; }

json_string() {
  printf '%s' "$1" | LC_ALL=C awk '
    BEGIN { printf "\"" }
    { gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); gsub(/\t/,"\\t"); printf "%s", $0 }
    END { printf "\"" }'
}

deny() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":%s}}\n' "$(json_string "$1")"
  exit 0
}

hard_error() {
  printf 'guard-deploy.sh could not run: %s\n' "$1" >&2
  printf 'A deploy that cannot be classified is treated as one that needs approval.\n' >&2
  exit 2
}

if [ "${1:-}" = "--selftest" ]; then
  pass=0; fails=0
  chk() { # want(YES|NO) fn cmd label
    if "$2" "$3"; then got=YES; else got=NO; fi
    if [ "$got" = "$1" ]; then pass=$((pass+1)); else fails=$((fails+1)); printf 'FAIL: %s -> expected %s, got %s\n' "$4" "$1" "$got"; fi
  }
  chk YES is_deploy "npm run deploy" "npm run deploy"
  chk YES is_deploy "npm publish" "npm publish"
  chk YES is_deploy "fly deploy --app api" "fly deploy"
  chk YES is_deploy "terraform apply -auto-approve" "terraform apply"
  chk YES is_deploy "gh release create v1.2.0" "gh release create"
  chk YES is_deploy "prisma migrate deploy" "prisma migrate deploy"
  chk YES is_deploy "kubectl rollout restart deploy/api" "kubectl rollout"
  chk NO  is_deploy "npm test" "npm test"
  chk NO  is_deploy "git status" "git status"
  chk NO  is_deploy "grep -r deployment docs/" "a grep that merely mentions deployment"
  chk NO  is_deploy "git log --oneline --grep deploy" "a git log searching for deploy"
  chk NO  is_deploy "cat docs/production-deploy.md" "reading a doc about production deploys"
  chk YES is_deploy "npm run deploy:preview" "a preview deploy still routes to the classifier"
  # Some CLIs deploy with no deploy word in the command at all. Missing one of these is the
  # expensive direction of this hook being wrong.
  chk YES is_deploy "vercel --prod" "vercel with no subcommand"
  chk YES is_deploy "netlify deploy --prod" "netlify deploy"
  chk YES is_production "fly deploy --app api-prod" "an app name ending in prod"
  chk YES is_production "vercel --prod" "the --prod flag"
  chk YES is_production "kubectl apply -f k8s/production/api.yaml" "a production path"
  chk NO  is_production "fly deploy --app api-staging" "staging"
  chk NO  is_production "npm run deploy:preview" "a preview deploy"
  printf 'guard-deploy selftest: %d passed, %d failed\n' "$pass" "$fails"
  [ "$fails" -eq 0 ]; exit $?
fi

payload="$(cat)"
[ -n "$payload" ] || exit 0
. "${BASH_SOURCE[0]%/*}/find-python.sh" || hard_error "find-python.sh is missing from the hooks directory"
find_python || hard_error "no working Python 3 was found, so the command cannot be read"

read -r tool cmd <<EOF
$(printf '%s' "$payload" | hook_python -c '
import json,sys
try: d=json.load(sys.stdin)
except Exception: sys.exit(3)
ti=d.get("tool_input") or {}
print(d.get("tool_name",""), (ti.get("command","") or "").replace("\n"," "))
' 2>/dev/null)
EOF
[ -n "${tool:-}" ] || hard_error "the hook payload was not valid JSON"
[ "$tool" = "Bash" ] || exit 0
[ -n "${cmd:-}" ] || exit 0

is_deploy "$cmd" || exit 0

# 1. The classifier gets it first, whatever it is aimed at.
if [ -x "$CLASSIFIER" ]; then
  verdict="$("$CLASSIFIER" --command "$cmd" 2>/dev/null)"; rc=$?
  case "$rc" in
    1) deny "The hard-stop classifier stopped this deploy. $(printf '%s' "$verdict" | grep -E '^(RULE|WHY):' | tr '\n' ' ') Escalate for approval rather than working around it." ;;
    2) deny "The hard-stop classifier could not read this command, which is treated as hitting the list. Fix the input or escalate." ;;
  esac
else
  deny "This looks like a deploy and no hard-stop classifier could be found to check it. Run /gate to install scripts/hard-stop.sh, then try again."
fi

# 2. Production needs a token, whatever the classifier said.
if is_production "$cmd"; then
  if [ -f "$TOKEN" ] && [ "$(head -1 "$TOKEN" | sed 's/[[:space:]]*$//')" = "$(printf '%s' "$cmd" | sed 's/[[:space:]]*$//')" ]; then
    mkdir -p "$(dirname "$APPROVAL_LOG")" 2>/dev/null
    printf '%s\tapproved\t%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$cmd" >> "$APPROVAL_LOG" 2>/dev/null
    rm -f "$TOKEN"   # one token, one deploy
    exit 0
  fi
  deny "This targets production and no approval token matches it. Production deploys are authorized one at a time: the owner writes the exact command into .claude/deploy-approved, and it is consumed on use. Ask for that approval, in plain language, saying what this release does and whether it can be undone."
fi

exit 0
