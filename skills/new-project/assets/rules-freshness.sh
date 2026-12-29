#!/usr/bin/env bash
# rules-freshness.sh <base-branch> - warn when this checkout's agent rules are out of date.
#
# A session loads its rules from the folder it opens in. With several checkouts of one repo,
# a folder that nobody updated keeps handing out rules that have since changed, and nothing
# looks wrong. Run from a SessionStart hook: whatever this prints goes into the session.
#
# It warns and never blocks, so it always exits 0. It only compares rule files, because a
# feature branch being a few commits behind on everything else is normal.
set -uo pipefail
base="${1:-main}"
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
export GIT_TERMINAL_PROMPT=0

fetch() {
  git -c http.lowSpeedLimit=1 -c http.lowSpeedTime=5 fetch --quiet origin \
    "+refs/heads/$base:refs/remotes/origin/$base" </dev/null >/dev/null 2>&1
}
note=""
# shortcut: an SSH remote that hangs is only cut off by the hook's own timeout, which loses
# the warning for that session. Add a watchdog if that ever happens in practice.
# The second try is for worktrees whose sessions start together: they share one origin/<base>,
# so the fetches race for its lock and the losers fail against a remote that is fine.
fetch || { sleep 1; fetch; } || note=" (the remote could not be reached, so this compares against the last fetch)"

rules_diff() {
  git diff --name-only "$1" -- ':(top,glob)**/AGENTS.md' ':(top,glob)**/CLAUDE.md' \
    ':(top)REVIEW.md' ':(top).claude' ':(top)scripts/hard-stop.sh' \
    ':(top)scripts/hard-stops.project' 2>/dev/null
}
# A check that cannot run says so, so that silence means the committed rules are current.
# Two comparisons: what the base changed since this branch left it, and what still differs now.
# The first alone would flag a branch whose own rule change was squash-merged.
if ! theirs="$(rules_diff "HEAD...refs/remotes/origin/$base")" \
  || ! differs="$(rules_diff "HEAD..refs/remotes/origin/$base")"; then
  echo "Could not check whether this folder's agent rules are current: no origin/$base, or no shared history with it. Tell the user in one line."
  exit 0
fi

changed="$(comm -12 <(printf '%s\n' "$theirs" | LC_ALL=C sort) <(printf '%s\n' "$differs" | LC_ALL=C sort))"

if [ -n "$changed" ]; then
  cat <<MSG
This folder's agent rules are older than origin/$base$note. Changed there:
$changed
Before any work, read the current version of each with \`git show origin/$base:<path>\` and follow it over the copy loaded here. A file that is no longer there was removed. Where this branch changed the same rule on purpose, do not pick one: ask the user which stands. Tell the user in one line that this folder is out of date, and offer to update it. Do not switch branches or discard changes to do so: another session may be using this folder.
MSG
elif [ -n "$note" ]; then
  echo "Could not confirm this folder's agent rules are current$note. Nothing differs from that copy."
fi
exit 0
