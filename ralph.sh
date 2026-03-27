#!/usr/bin/env bash
# ralph.sh - Main orchestration loop for the Ralph Wiggum pattern.
# Spawns fresh AI agent instances per iteration with persistent disk state.
#
# Usage: ./ralph.sh [plan|build|resume|status|test] [options]
#
# Options:
#   --agent NAME         Agent adapter (claude, codex, copilot)
#   --max-iterations N   Override max iterations
#   --dry-run            Print assembled prompts without invoking the agent
#   --debug              Enable verbose logging

set -uo pipefail

RALPH_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$RALPH_ROOT"

# --- Source libraries ---
source "$RALPH_ROOT/lib/platform.sh"
source "$RALPH_ROOT/lib/log.sh"
source "$RALPH_ROOT/lib/state.sh"
source "$RALPH_ROOT/lib/git.sh"
source "$RALPH_ROOT/lib/prompt.sh"

# --- Load configuration ---
if [[ -f "$RALPH_ROOT/ralph.conf" ]]; then
  source "$RALPH_ROOT/ralph.conf"
fi

# --- Parse arguments ---
MODE=""
DRY_RUN=false
ITERATION=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    plan|build|resume|status|test)
      MODE="$1"; shift ;;
    --agent)
      RALPH_AGENT="$2"; shift 2 ;;
    --max-iterations)
      RALPH_MAX_ITERATIONS="$2"; shift 2 ;;
    --dry-run)
      DRY_RUN=true; shift ;;
    --debug)
      RALPH_DEBUG=true; shift ;;
    -h|--help)
      echo "Usage: ./ralph.sh [plan|build|resume|status|test] [options]"
      echo ""
      echo "Modes:"
      echo "  plan      Enrich prompt.md into specs and PRD"
      echo "  build     Iteratively implement stories from PRD"
      echo "  resume    Continue build (resets stuck in_progress tasks)"
      echo "  status    Show task counts and progress"
      echo "  test      Validate template integrity"
      echo ""
      echo "Options:"
      echo "  --agent NAME         Agent adapter (claude, codex, copilot)"
      echo "  --max-iterations N   Override max iterations"
      echo "  --dry-run            Print prompts without invoking agent"
      echo "  --debug              Enable verbose logging"
      exit 0
      ;;
    *)
      log_error "Unknown argument: $1"
      exit 1
      ;;
  esac
done

if [[ -z "$MODE" ]]; then
  echo "Usage: ./ralph.sh [plan|build|resume|status|test] [options]"
  echo "Run ./ralph.sh --help for details."
  exit 1
fi

# --- Load agent adapter ---
load_agent() {
  local adapter_file="$RALPH_ROOT/agents/${RALPH_AGENT}.sh"
  if [[ ! -f "$adapter_file" ]]; then
    local available
    available=$(ls "$RALPH_ROOT/agents/"*.sh 2>/dev/null | xargs -I{} basename {} .sh | grep -v _base | tr '\n' ', ')
    log_error "Unknown agent: $RALPH_AGENT. Available: ${available%,}"
    exit 1
  fi
  source "$RALPH_ROOT/agents/_base.sh"
  source "$adapter_file"

  if ! agent_validate; then
    exit 1
  fi

  if ! agent_available; then
    log_error "Agent '$(agent_name)' CLI is not installed or not in PATH"
    exit 1
  fi

  log_info "Using agent: $(agent_name)"
}

# --- Sync gate config from ralph.conf to gates.conf ---
sync_gate_config() {
  local gates_conf="$RALPH_ROOT/gates/gates.conf"
  # Write ralph.conf gate values into gates.conf for pre-commit.sh to source
  cat > "$gates_conf" <<EOF
GATE_BUILD=${RALPH_GATE_BUILD:-true}
GATE_LINT=${RALPH_GATE_LINT:-true}
GATE_TYPECHECK=${RALPH_GATE_TYPECHECK:-true}
GATE_TEST=${RALPH_GATE_TEST:-true}
GATE_E2E=${RALPH_GATE_E2E:-true}
GATE_CUSTOM="${RALPH_GATE_CUSTOM:-}"
EOF
}

# ==========================================================================
# MODE: plan
# ==========================================================================
do_plan() {
  if [[ ! -f "$RALPH_ROOT/prompt.md" ]]; then
    log_error "prompt.md not found. Write your project prompt there first."
    exit 1
  fi

  local user_prompt
  user_prompt="$(cat "$RALPH_ROOT/prompt.md")"
  if [[ -z "$user_prompt" ]]; then
    log_error "prompt.md is empty. Write your project prompt there first."
    exit 1
  fi

  load_agent

  # --- Step 1: Enrich ---
  log_step 1 "Enriching prompt via JTBD framework"
  prompt_clear_vars
  prompt_set_var "USER_PROMPT" "$user_prompt"
  local enrich_prompt
  enrich_prompt="$(prompt_assemble "$RALPH_ROOT/prompts/plan/enrich.md")"

  if [[ "$DRY_RUN" == "true" ]]; then
    echo "=== DRY RUN: enrich prompt ==="
    cat "$enrich_prompt"
    rm -f "$enrich_prompt"
    return
  fi

  agent_invoke_plan "$enrich_prompt" || {
    log_error "Enrichment failed"
    rm -f "$enrich_prompt"
    exit 1
  }
  rm -f "$enrich_prompt"

  if [[ ! -f "$RALPH_ROOT/specs/_enrichment.md" ]]; then
    log_error "Agent did not create specs/_enrichment.md"
    exit 1
  fi
  log_info "Enrichment complete: specs/_enrichment.md"

  # --- Step 2: Generate specs ---
  log_step 2 "Generating specification files"
  prompt_clear_vars
  local specs_prompt
  specs_prompt="$(prompt_assemble "$RALPH_ROOT/prompts/plan/specs.md")"

  agent_invoke_plan "$specs_prompt" || {
    log_error "Spec generation failed"
    rm -f "$specs_prompt"
    exit 1
  }
  rm -f "$specs_prompt"

  local spec_count
  spec_count=$(find "$RALPH_ROOT/specs" -name '*.md' ! -name '_enrichment.md' ! -name '.gitkeep' | wc -l)
  log_info "Generated $spec_count spec file(s)"

  # --- Step 3: Generate PRD ---
  log_step 3 "Generating PRD (state/prd.json)"
  prompt_clear_vars
  local prd_prompt
  prd_prompt="$(prompt_assemble "$RALPH_ROOT/prompts/plan/prd.md")"

  agent_invoke_plan "$prd_prompt" || {
    log_error "PRD generation failed"
    rm -f "$prd_prompt"
    exit 1
  }
  rm -f "$prd_prompt"

  # Validate prd.json
  if ! jq empty "$RALPH_PRD_FILE" 2>/dev/null; then
    log_warn "Generated prd.json is invalid. Retrying with error context..."
    local err
    err="$(jq empty "$RALPH_PRD_FILE" 2>&1 || true)"
    prompt_clear_vars
    prompt_set_var "USER_PROMPT" "The previous PRD generation produced invalid JSON. Error: $err. Please read the specs/ files and regenerate state/prd.json as valid JSON."
    local retry_prompt
    retry_prompt="$(prompt_assemble "$RALPH_ROOT/prompts/plan/prd.md")"
    agent_invoke_plan "$retry_prompt" || true
    rm -f "$retry_prompt"

    if ! jq empty "$RALPH_PRD_FILE" 2>/dev/null; then
      log_error "PRD is still invalid after retry. Please fix state/prd.json manually."
      exit 1
    fi
  fi

  local story_count
  story_count=$(jq '.stories | length' "$RALPH_PRD_FILE")
  log_info "PRD generated: $story_count stories"

  # --- Step 4: Generate initial AGENTS.md and CLAUDE.md ---
  if [[ ! -f "$RALPH_ROOT/AGENTS.md" ]] || [[ ! -s "$RALPH_ROOT/AGENTS.md" ]]; then
    cat > "$RALPH_ROOT/AGENTS.md" <<'AGENTS_EOF'
# Codebase Patterns & Learnings

This file is updated by the build loop as patterns are discovered.

## Conventions
<!-- Agent-discovered conventions will be added here -->

## Gotchas
<!-- Non-obvious issues found during iterations -->

## Patterns
<!-- Reusable patterns in the codebase -->
AGENTS_EOF
  fi

  if [[ ! -f "$RALPH_ROOT/CLAUDE.md" ]] || [[ ! -s "$RALPH_ROOT/CLAUDE.md" ]]; then
    cat > "$RALPH_ROOT/CLAUDE.md" <<CLAUDE_EOF
# Project Instructions

This project uses the Ralph Wiggum loop for iterative AI-driven development.

## Important Rules
- Do NOT commit code — ralph.sh handles all git operations
- Do NOT modify state/prd.json — ralph.sh manages task status
- Do NOT work on more than one story per session
- Always run verification steps before finishing
- Append learnings to state/progress.txt before exiting

## Project Structure
- \`specs/\` — Topic-of-concern specification files
- \`state/prd.json\` — Task tracking (read-only for agents)
- \`state/progress.txt\` — Append-only iteration log (your external memory)
- \`AGENTS.md\` — Codebase patterns and conventions (update as you discover them)

## Testing
Run all quality checks before considering work done. Read error output carefully — it tells you exactly what to fix.
CLAUDE_EOF
  fi

  # --- Git commit planning artifacts ---
  git add -A
  git commit -m "chore: generate project plan ($story_count stories)" || true

  echo ""
  echo "=========================================="
  echo "  Planning complete!"
  echo "=========================================="
  echo ""
  echo "  Stories: $story_count"
  echo "  Specs:   $spec_count file(s) in specs/"
  echo ""
  echo "  Review the generated plan:"
  echo "    cat state/prd.json | jq '.stories | length'"
  echo "    ls specs/"
  echo ""
  echo "  Then start building:"
  echo "    ./ralph.sh build"
  echo ""
}

# ==========================================================================
# MODE: build / resume
# ==========================================================================
do_build() {
  local resume="${1:-false}"

  if [[ ! -f "$RALPH_PRD_FILE" ]]; then
    log_error "PRD not found at $RALPH_PRD_FILE. Run './ralph.sh plan' first."
    exit 1
  fi

  load_agent
  sync_gate_config

  # Resume: reset stuck tasks
  if [[ "$resume" == "true" ]]; then
    state_reset_stuck
    log_info "Reset stuck in_progress tasks to pending"
  fi

  # Switch to build branch
  git_ensure_branch "$RALPH_BUILD_BRANCH"
  log_info "On branch: $RALPH_BUILD_BRANCH"

  local retry_count=0

  while true; do
    ITERATION=$((ITERATION + 1))

    # Check completion
    local task_id
    task_id="$(state_next_task)"
    if [[ -z "$task_id" ]]; then
      log_info "All tasks complete!"
      echo ""
      state_task_count
      break
    fi

    # Safety cap
    if [[ $ITERATION -gt ${RALPH_MAX_ITERATIONS:-50} ]]; then
      log_warn "Max iterations ($RALPH_MAX_ITERATIONS) reached. Stopping."
      break
    fi

    log_step "$ITERATION" "Story: $task_id"

    # Mark in-progress
    state_mark_task "$task_id" "in_progress"

    # Per-iteration setup
    if [[ -n "${RALPH_SETUP_CMD:-}" ]]; then
      log_debug "Running setup: $RALPH_SETUP_CMD"
      eval "$RALPH_SETUP_CMD" || true
    fi
    if [[ -n "${RALPH_SETUP_VERIFY_CMD:-}" ]]; then
      if ! eval "$RALPH_SETUP_VERIFY_CMD"; then
        log_warn "Baseline verification failed (setup_verify_cmd)"
      fi
    fi

    # Assemble prompt
    local task_json
    task_json="$(state_get_task "$task_id")"

    prompt_clear_vars
    prompt_set_var "STORY_ID" "$task_id"
    prompt_set_var "STORY_TITLE" "$(echo "$task_json" | jq -r '.title')"
    prompt_set_var "STORY_DESCRIPTION" "$(echo "$task_json" | jq -r '.description')"
    prompt_set_var "STORY_ACCEPTANCE_CRITERIA" "$(echo "$task_json" | jq -r '.acceptance_criteria | map("- " + .) | join("\n")')"
    prompt_set_var "STORY_VERIFICATION_STEPS" "$(echo "$task_json" | jq -r '.verification_steps | map("- " + .) | join("\n")')"

    # Completed dependencies context
    local deps
    deps="$(echo "$task_json" | jq -r '(.depends_on // []) | join(", ")')"
    if [[ -n "$deps" ]] && [[ "$deps" != "null" ]]; then
      prompt_set_var "COMPLETED_DEPENDENCIES" "$deps"
    else
      prompt_set_var "COMPLETED_DEPENDENCIES" "(none)"
    fi

    prompt_set_var "GIT_LOG_RECENT" "$(git_log_oneline 15)"
    prompt_set_var "AGENTS_MD_CONTENT" "$(cat "$RALPH_ROOT/AGENTS.md" 2>/dev/null || echo '(empty)')"

    local prompt_file
    prompt_file="$(prompt_assemble "$RALPH_ROOT/prompts/build/iterate.md")"

    if [[ "$DRY_RUN" == "true" ]]; then
      echo "=== DRY RUN: iteration $ITERATION, story $task_id ==="
      cat "$prompt_file"
      rm -f "$prompt_file"
      state_mark_task "$task_id" "pending"
      break
    fi

    # Invoke agent
    log_info "Invoking $(agent_name) for: $task_id"
    local agent_exit=0
    agent_invoke "$prompt_file" || agent_exit=$?
    rm -f "$prompt_file"

    if [[ $agent_exit -ne 0 ]]; then
      log_warn "Agent exited with code $agent_exit for $task_id"
    fi

    # Run quality gates (backpressure)
    log_info "Running quality gates..."
    local gate_output=""
    local gate_exit=0
    gate_output="$(bash "$RALPH_ROOT/gates/pre-commit.sh" 2>&1)" || gate_exit=$?

    if [[ $gate_exit -eq 0 ]]; then
      # PASS: commit and mark done
      log_info "Gates PASSED for $task_id"
      state_mark_task "$task_id" "done"
      ITERATION_EXPORT=$ITERATION git_commit_iteration "$task_id"
      state_append_progress "iteration=$ITERATION story=$task_id STATUS=done"
      retry_count=0

      # Post-iteration validation
      bash "$RALPH_ROOT/gates/post-iteration.sh" 2>&1 || true

    elif [[ "${RALPH_RETRY_ON_GATE_FAIL:-true}" == "true" ]] && [[ $retry_count -lt ${RALPH_MAX_RETRIES:-2} ]]; then
      # FAIL + retry: feed errors back, clean up, retry
      retry_count=$((retry_count + 1))
      log_warn "Gates FAILED for $task_id (retry $retry_count/${RALPH_MAX_RETRIES:-2})"
      state_append_progress "iteration=$ITERATION story=$task_id STATUS=gate_fail retry=$retry_count ERRORS: $gate_output"
      git_clean_working_tree
      state_mark_task "$task_id" "pending"
      sleep "${RALPH_DELAY:-2}"
      continue

    else
      # FAIL + no retries: mark failed, clean up
      log_error "Gates FAILED for $task_id after $retry_count retries. Marking failed."
      state_mark_task "$task_id" "failed"
      state_append_progress "iteration=$ITERATION story=$task_id STATUS=failed ERRORS: $gate_output"
      git_clean_working_tree
      retry_count=0
    fi

    sleep "${RALPH_DELAY:-2}"
  done

  echo ""
  echo "=========================================="
  echo "  Build loop finished"
  echo "=========================================="
  state_task_count
  echo ""
}

# ==========================================================================
# MODE: status
# ==========================================================================
do_status() {
  if [[ ! -f "$RALPH_PRD_FILE" ]]; then
    echo "No PRD found. Run './ralph.sh plan' first."
    exit 0
  fi

  echo "=== Ralph Project Status ==="
  echo ""
  state_task_count
  echo ""

  # Show failed tasks
  local failed
  failed="$(jq -r '[.stories[] | select(.status == "failed")] | map(.id + ": " + .title) | .[]' "$RALPH_PRD_FILE" 2>/dev/null)"
  if [[ -n "$failed" ]]; then
    echo "Failed tasks:"
    echo "$failed" | while IFS= read -r line; do echo "  - $line"; done
    echo ""
  fi

  # Show in-progress tasks (shouldn't normally exist unless interrupted)
  local in_prog
  in_prog="$(jq -r '[.stories[] | select(.status == "in_progress")] | map(.id + ": " + .title) | .[]' "$RALPH_PRD_FILE" 2>/dev/null)"
  if [[ -n "$in_prog" ]]; then
    echo "Stuck in-progress (use './ralph.sh resume' to reset):"
    echo "$in_prog" | while IFS= read -r line; do echo "  - $line"; done
    echo ""
  fi

  # Recent progress
  if [[ -f "$RALPH_PROGRESS_FILE" ]]; then
    echo "Recent progress (last 10 entries):"
    tail -10 "$RALPH_PROGRESS_FILE" | while IFS= read -r line; do echo "  $line"; done
    echo ""
  fi
}

# ==========================================================================
# MODE: test
# ==========================================================================
do_test() {
  echo "=== Ralph Template Integrity Test ==="
  local failures=0

  check_file() {
    if [[ -f "$1" ]]; then
      echo "  [OK] $1"
    else
      echo "  [MISSING] $1"
      ((failures++))
    fi
  }

  check_dir() {
    if [[ -d "$1" ]]; then
      echo "  [OK] $1/"
    else
      echo "  [MISSING] $1/"
      ((failures++))
    fi
  }

  echo ""
  echo "Directories:"
  check_dir agents
  check_dir prompts/plan
  check_dir prompts/build
  check_dir prompts/fragments
  check_dir gates
  check_dir lib
  check_dir state
  check_dir specs

  echo ""
  echo "Core files:"
  check_file ralph.sh
  check_file ralph.conf
  check_file init.sh
  check_file prompt.md

  echo ""
  echo "Libraries:"
  check_file lib/platform.sh
  check_file lib/log.sh
  check_file lib/state.sh
  check_file lib/git.sh
  check_file lib/prompt.sh

  echo ""
  echo "Adapters:"
  check_file agents/_base.sh
  check_file agents/claude.sh
  check_file agents/codex.sh
  check_file agents/copilot.sh

  echo ""
  echo "Prompts:"
  check_file prompts/plan/enrich.md
  check_file prompts/plan/specs.md
  check_file prompts/plan/prd.md
  check_file prompts/build/iterate.md
  check_file prompts/fragments/context-loader.md
  check_file prompts/fragments/guardrails.md
  check_file prompts/fragments/completion.md

  echo ""
  echo "Gates:"
  check_file gates/gates.conf
  check_file gates/pre-commit.sh
  check_file gates/post-iteration.sh

  echo ""
  echo "Prerequisites:"
  if command -v git &>/dev/null; then echo "  [OK] git"; else echo "  [MISSING] git"; ((failures++)); fi
  if command -v jq &>/dev/null; then echo "  [OK] jq"; else echo "  [MISSING] jq"; ((failures++)); fi
  if command -v bash &>/dev/null; then echo "  [OK] bash"; else echo "  [MISSING] bash"; ((failures++)); fi

  echo ""
  echo "Agent CLIs:"
  command -v claude &>/dev/null && echo "  [OK] claude" || echo "  [--] claude (not installed)"
  command -v codex &>/dev/null && echo "  [OK] codex" || echo "  [--] codex (not installed)"
  command -v gh &>/dev/null && echo "  [OK] gh (for copilot)" || echo "  [--] gh (not installed)"

  echo ""
  if [[ $failures -eq 0 ]]; then
    echo "All checks passed!"
  else
    echo "$failures check(s) failed."
    exit 1
  fi
}

# ==========================================================================
# Dispatch
# ==========================================================================
case "$MODE" in
  plan)   do_plan ;;
  build)  do_build false ;;
  resume) do_build true ;;
  status) do_status ;;
  test)   do_test ;;
  *)
    log_error "Unknown mode: $MODE"
    exit 1
    ;;
esac
