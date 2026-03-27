#!/usr/bin/env bash
# git.sh - Git helpers for the Ralph loop.

# Warn if working tree has uncommitted changes.
git_ensure_clean() {
  if ! git diff --quiet HEAD 2>/dev/null || [[ -n "$(git status --porcelain 2>/dev/null)" ]]; then
    log_warn "Working tree has uncommitted changes"
    return 1
  fi
  return 0
}

# Stage all changes and commit with conventional format.
# Usage: git_commit_iteration <story_id> [message]
git_commit_iteration() {
  local story_id="$1"
  local msg="${2:-feat($story_id): implement $story_id}"

  if ! git_has_changes; then
    log_warn "No changes to commit for $story_id"
    return 0
  fi

  git add -A
  git commit -m "$(cat <<EOF
$msg

Ralph iteration: $ITERATION
Agent: ${RALPH_AGENT:-unknown}
Story: $story_id
EOF
)"
}

# Returns 0 if there are uncommitted changes (staged or unstaged).
git_has_changes() {
  [[ -n "$(git status --porcelain 2>/dev/null)" ]]
}

# Recent commit log (one-line format).
# Usage: git_log_oneline [count]
git_log_oneline() {
  local count="${1:-10}"
  git log --oneline -n "$count" 2>/dev/null || echo "(no git history)"
}

# Discard all uncommitted changes (working tree + untracked files).
# Used on gate failure. Only called by ralph.sh, never by the agent.
git_clean_working_tree() {
  git checkout -- . 2>/dev/null
  git clean -fd 2>/dev/null
}

# Create or checkout a branch.
# Usage: git_ensure_branch <branch_name>
git_ensure_branch() {
  local branch="$1"
  if git show-ref --verify --quiet "refs/heads/$branch" 2>/dev/null; then
    git checkout "$branch"
  else
    git checkout -b "$branch"
  fi
}

# Get current HEAD sha (short).
git_head_sha() {
  git rev-parse --short HEAD 2>/dev/null || echo "none"
}
