#!/usr/bin/env bash
# find-python.sh - sourced by the guards. Finds a Python 3 that runs, not just one on PATH.
#
# Windows ships a python3.exe placeholder that is on PATH, prints an advert for the Microsoft
# Store, and exits nonzero. `command -v python3` is satisfied by it, so each candidate is
# executed before it is trusted.

find_python() {
  local candidate
  for candidate in python3 python "py -3"; do
    # Unquoted on purpose: "py -3" is a command and its argument.
    if $candidate -c 'import sys; sys.exit(sys.version_info[0] != 3)' >/dev/null 2>&1 </dev/null; then
      PYTHON="$candidate"
      return 0
    fi
  done
  return 1
}

# Windows Python writes CRLF. Left in, the tool name reads as "Bash\r", matches no case, and
# the guard fails open. Callers set pipefail, so Python's exit status survives the pipe.
hook_python() { PYTHONUTF8=1 $PYTHON "$@" | tr -d '\r'; }
