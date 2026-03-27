#!/usr/bin/env bash
# post-iteration.sh - Validates state consistency after each iteration.
# Exit 0 = all checks pass, non-zero = state inconsistency detected.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

PRD_FILE="${RALPH_PRD_FILE:-state/prd.json}"
PROGRESS_FILE="${RALPH_PROGRESS_FILE:-state/progress.txt}"
PRE_HEAD="${1:-}"  # Optional: commit SHA before iteration started

FAILURES=0

# Check prd.json is valid JSON
if [[ -f "$PRD_FILE" ]]; then
  if ! jq empty "$PRD_FILE" 2>/dev/null; then
    echo "FAIL: $PRD_FILE is not valid JSON"
    ((FAILURES++))
  fi
else
  echo "FAIL: $PRD_FILE not found"
  ((FAILURES++))
fi

# Check progress.txt was appended to (only if it existed before)
if [[ -f "$PROGRESS_FILE" ]]; then
  if [[ ! -s "$PROGRESS_FILE" ]]; then
    echo "WARN: $PROGRESS_FILE is empty (agent may not have appended learnings)"
  fi
else
  echo "WARN: $PROGRESS_FILE not found (agent should have created it)"
fi

# Check git has a new commit since iteration start (if PRE_HEAD provided)
if [[ -n "$PRE_HEAD" ]]; then
  local_head="$(git rev-parse HEAD 2>/dev/null)"
  if [[ "$local_head" == "$PRE_HEAD" ]]; then
    echo "WARN: No new commits since iteration start (HEAD unchanged)"
  fi
fi

exit $FAILURES
