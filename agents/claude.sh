#!/usr/bin/env bash
# claude.sh - Claude Code adapter for the Ralph loop.

agent_name() {
  echo "Claude Code"
}

agent_available() {
  command -v claude &>/dev/null
}

agent_invoke() {
  local prompt_file="$1"
  local -a cmd=(claude --print --dangerously-skip-permissions --output-format text)

  if [[ -n "${RALPH_MAX_BUDGET_USD:-}" ]] && [[ "$RALPH_MAX_BUDGET_USD" != "0" ]]; then
    cmd+=(--max-budget-usd "$RALPH_MAX_BUDGET_USD")
  fi

  if [[ -n "${RALPH_AGENT_MODEL:-}" ]]; then
    cmd+=(--model "$RALPH_AGENT_MODEL")
  fi

  log_info "Running: ${cmd[*]} < $prompt_file"
  "${cmd[@]}" < "$prompt_file"
}

agent_invoke_plan() {
  # Planning uses the same invocation; could use a different model if desired
  agent_invoke "$@"
}

agent_supports() {
  case "$1" in
    budget_cap|system_prompt|file_input|permission_bypass|model_override) return 0 ;;
    *) return 1 ;;
  esac
}
