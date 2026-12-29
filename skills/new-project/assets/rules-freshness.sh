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

note=""
# shortcut: an SSH remote that hangs is only cut off by the hook's own timeout, which loses
# the warning for that session. Add a watchdog if that ever happens in practice.
git -c http.lowSpeedLimit=1 -c http.lowSpeedTime=5 fetch --quiet origin \
  "+refs/heads/$base:refs/remotes/origin/$base" </dev/null >/dev/null 2>&1 \
  || note=" (the remote could not be reached, so this compares against the last fetch)"

# A check that cannot run says so. Silence has to mean "up to date" and nothing else.
if ! changed="$(git diff --name-only "HEAD...refs/remotes/origin/$base" -- \
  ':(top,glob)**/AGENTS.md' ':(top,glob)**/CLAUDE.md' ':(top)REVIEW.md' \
  ':(top).claude' ':(top)scripts/hard-stop.sh' ':(top)scripts/hard-stops.project' 2>/dev/null)"; then
  echo "Could not check whether this folder's agent rules are current: no usable origin/$base. Tell the user in one line."
  exit 0
fi

if [ -n "$changed" ]; then
  cat <<MSG
This folder's agent rules are older than origin/$base$note. Changed there:
$changed
Before any work, read the current version of each with \`git show origin/$base:<path>\` and follow it over the copy loaded here. Tell the user in one line that this folder is out of date, and offer to update it. Do not switch branches or discard changes to do so: another session may be using this folder.
MSG
elif [ -n "$note" ]; then
  echo "Could not confirm this folder's agent rules are current$note. Nothing differs from that copy."
fi
exit 0
