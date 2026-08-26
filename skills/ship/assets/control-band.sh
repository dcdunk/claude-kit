#!/usr/bin/env bash
# control-band.sh - decides which control band an observed metric is in.
#
# Written into a project by /ship and committed there. Called during the post-deploy
# monitoring window, and by whatever runs on a schedule afterward.
#
# It answers one question arithmetically: how far from its own baseline is this number?
# It does not decide whether that is bad. The response per band is a decision the project
# made in advance and wrote into DECISIONS.md, which is the point: at 3am the response is
# looked up, not invented.
#
# Usage:
#   ./control-band.sh --metric error_rate --baseline 0.4 --stddev 0.15 --observed 1.1
#   ./control-band.sh --metric checkout_rate --baseline 62 --stddev 3 --observed 51 --direction low
#
# Exit codes:
#   0  within band       no action
#   1  1 sigma           log only
#   2  2 sigma           diagnose, read-only
#   3  3 sigma           act: pre-approved runbook, or open a PR, both through /gate
#   4  cannot classify   treat as a breach and escalate to a person
#
# Exit 4 is not "probably fine". A band that cannot be computed is a metric nobody is
# actually watching, which is the state this whole mechanism exists to make visible.

set -uo pipefail

metric=""; baseline=""; stddev=""; observed=""; direction="both"; selftest=0

err() {
  printf 'BAND: UNKNOWN\nWHY: %s\nNEXT: Treat as a breach. A band that cannot be computed means the metric is not being watched.\n' "$1"
  exit 4
}

while [ $# -gt 0 ]; do
  case "$1" in
    --metric)    [ $# -ge 2 ] || err "--metric given no value";    metric="$2";    shift 2 ;;
    --baseline)  [ $# -ge 2 ] || err "--baseline given no value";  baseline="$2";  shift 2 ;;
    --stddev)    [ $# -ge 2 ] || err "--stddev given no value";    stddev="$2";    shift 2 ;;
    --observed)  [ $# -ge 2 ] || err "--observed given no value";  observed="$2";  shift 2 ;;
    --direction) [ $# -ge 2 ] || err "--direction given no value"; direction="$2"; shift 2 ;;
    --selftest)  selftest=1; shift ;;
    *) err "Unrecognized argument: $1" ;;
  esac
done

# Emits: BAND|Z  or  ERR|reason
classify() {
  local b="$1" s="$2" o="$3" d="$4" v
  case "$d" in high|low|both) ;; *) printf 'ERR|--direction must be high, low, or both, not %s' "$d"; return ;; esac
  for v in "$b" "$s" "$o"; do
    printf '%s' "$v" | grep -Eq '^-?[0-9]+(\.[0-9]+)?$' || { printf 'ERR|not a number: %s' "$v"; return; }
  done
  awk -v b="$b" -v s="$s" -v o="$o" -v d="$d" 'BEGIN{
    if (s <= 0) { printf "ERR|standard deviation must be greater than zero, got %s", s; exit }
    delta = o - b
    # A move in the harmless direction is not a breach. Saying which direction matters is
    # the whole reason this flag exists: latency spiking and latency dropping are not the
    # same event, and treating them alike is how a band stops being believed.
    if ((d == "high" && delta < 0) || (d == "low" && delta > 0)) { printf "0|0.00"; exit }
    z = delta < 0 ? -delta / s : delta / s
    band = z < 1 ? 0 : (z < 2 ? 1 : (z < 3 ? 2 : 3))
    printf "%d|%.2f", band, z
  }'
}

if [ "$selftest" -eq 1 ]; then
  pass=0; fails=0
  t() { # want baseline stddev observed direction label
    got="$(classify "$2" "$3" "$4" "$5")"; got="${got%%|*}"
    if [ "$got" = "$1" ]; then pass=$((pass+1)); else fails=$((fails+1)); printf 'FAIL: %s -> expected %s, got %s\n' "$6" "$1" "$got"; fi
  }
  t 0 0.4 0.15 0.45 both "half a sigma above"
  t 1 0.4 0.15 0.60 both "between one and two sigma"
  t 2 0.4 0.15 0.75 both "between two and three sigma"
  t 3 0.4 0.15 1.10 both "beyond three sigma"
  t 3 0.4 0.15 0.85 both "exactly three sigma is band three"
  t 0 62  3    71   low  "a rise is harmless when only a fall matters"
  t 3 62  3    51   low  "a fall past three sigma when only a fall matters"
  t 0 200 20   120  high "a fall is harmless when only a rise matters"
  t 3 200 20   280  high "a rise past three sigma when only a rise matters"
  t 3 200 20   120  both "the same fall is a breach when both directions matter"
  t ERR 0.4 0    0.9 both     "a zero standard deviation cannot be classified"
  t ERR 0.4 abc  0.9 both     "a non-numeric input cannot be classified"
  t ERR 0.4 0.15 0.9 sideways "an unrecognized direction cannot be classified"
  printf 'control-band selftest: %d passed, %d failed\n' "$pass" "$fails"
  [ "$fails" -eq 0 ]; exit $?
fi

[ -n "$metric" ]   || err "no --metric given"
[ -n "$baseline" ] || err "no --baseline given"
[ -n "$stddev" ]   || err "no --stddev given"
[ -n "$observed" ] || err "no --observed given"

result="$(classify "$baseline" "$stddev" "$observed" "$direction")"
case "$result" in ERR\|*) err "${result#ERR|}" ;; esac
band="${result%%|*}"; z="${result#*|}"

printf 'METRIC: %s\nOBSERVED: %s (baseline %s, sigma %s, direction %s)\nZ: %s\n' \
  "$metric" "$observed" "$baseline" "$stddev" "$direction" "$z"

case "$band" in
  0) printf 'BAND: within\nRESPONSE: none. Keep watching for the rest of the window.\n' ;;
  1) printf 'BAND: 1 sigma\nRESPONSE: log only. Record the reading and move on. Acting on one sigma is how a band stops meaning anything.\n' ;;
  2) printf 'BAND: 2 sigma\nRESPONSE: diagnose, read-only. No writes, no deploys, no config changes. Produce a hypothesis and the evidence for it.\n' ;;
  3) printf 'BAND: 3 sigma\nRESPONSE: act. Run the pre-approved runbook for this metric, or open a PR with the fix. Both go through the hard-stop classifier first.\n' ;;
esac
exit "$band"
