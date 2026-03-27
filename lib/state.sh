#!/usr/bin/env bash
# state.sh - State management for prd.json and progress.txt (requires jq).

# Paths (overridable via ralph.conf)
RALPH_PRD_FILE="${RALPH_PRD_FILE:-state/prd.json}"
RALPH_PROGRESS_FILE="${RALPH_PROGRESS_FILE:-state/progress.txt}"

# Returns the ID of the next pending task (respects depends_on ordering).
# Prints the task ID to stdout. Prints nothing if all tasks are done.
state_next_task() {
  if [[ ! -f "$RALPH_PRD_FILE" ]]; then
    return 1
  fi
  jq -r '
    .stories as $all |
    [.stories[] | select(.status == "pending") |
     select(
       (.depends_on // []) | length == 0 or
       all(. as $dep | $all[] | select(.id == $dep) | .status == "done")
     )] |
    sort_by(.priority) |
    .[0].id // empty
  ' "$RALPH_PRD_FILE"
}

# Update a task's status. Usage: state_mark_task <story_id> <status>
# Valid statuses: pending, in_progress, done, failed, skipped
state_mark_task() {
  local story_id="$1"
  local new_status="$2"

  if [[ ! -f "$RALPH_PRD_FILE" ]]; then
    log_error "PRD file not found: $RALPH_PRD_FILE"
    return 1
  fi

  local tmp
  tmp="$(platform_mktemp .json)"

  local now
  now="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

  if [[ "$new_status" == "done" ]]; then
    jq --arg id "$story_id" --arg status "$new_status" --arg now "$now" '
      .stories |= map(
        if .id == $id then .status = $status | .completed_at = $now else . end
      )
    ' "$RALPH_PRD_FILE" > "$tmp" && mv "$tmp" "$RALPH_PRD_FILE"
  else
    jq --arg id "$story_id" --arg status "$new_status" '
      .stories |= map(
        if .id == $id then .status = $status else . end
      )
    ' "$RALPH_PRD_FILE" > "$tmp" && mv "$tmp" "$RALPH_PRD_FILE"
  fi
}

# Append a timestamped entry to progress.txt.
state_append_progress() {
  local msg="$1"
  local ts
  ts="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  mkdir -p "$(dirname "$RALPH_PROGRESS_FILE")" 2>/dev/null
  printf "[%s] %s\n" "$ts" "$msg" >> "$RALPH_PROGRESS_FILE"
}

# Print task counts by status. Output: pending=N done=N failed=N skipped=N total=N
state_task_count() {
  if [[ ! -f "$RALPH_PRD_FILE" ]]; then
    echo "pending=0 done=0 failed=0 skipped=0 in_progress=0 total=0"
    return
  fi
  jq -r '
    .stories | {
      pending:     [.[] | select(.status == "pending")]     | length,
      in_progress: [.[] | select(.status == "in_progress")] | length,
      done:        [.[] | select(.status == "done")]        | length,
      failed:      [.[] | select(.status == "failed")]      | length,
      skipped:     [.[] | select(.status == "skipped")]     | length,
      total:       length
    } |
    "pending=\(.pending) in_progress=\(.in_progress) done=\(.done) failed=\(.failed) skipped=\(.skipped) total=\(.total)"
  ' "$RALPH_PRD_FILE"
}

# Returns 0 if all tasks are done or skipped, 1 otherwise.
state_is_complete() {
  if [[ ! -f "$RALPH_PRD_FILE" ]]; then
    return 1
  fi
  local remaining
  remaining=$(jq '[.stories[] | select(.status != "done" and .status != "skipped" and .status != "failed")] | length' "$RALPH_PRD_FILE")
  [[ "$remaining" -eq 0 ]]
}

# Reset any stuck in_progress tasks back to pending (used by resume mode).
state_reset_stuck() {
  if [[ ! -f "$RALPH_PRD_FILE" ]]; then
    return 1
  fi
  local tmp
  tmp="$(platform_mktemp .json)"
  jq '.stories |= map(if .status == "in_progress" then .status = "pending" else . end)' \
    "$RALPH_PRD_FILE" > "$tmp" && mv "$tmp" "$RALPH_PRD_FILE"
}

# Get a specific task's details as JSON. Usage: state_get_task <story_id>
state_get_task() {
  local story_id="$1"
  jq --arg id "$story_id" '.stories[] | select(.id == $id)' "$RALPH_PRD_FILE"
}
