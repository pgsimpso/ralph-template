#!/usr/bin/env bash
# codex.sh - OpenAI Codex CLI adapter for the Ralph loop.

agent_name() {
  echo "OpenAI Codex CLI"
}

agent_available() {
  command -v codex &>/dev/null
}

agent_invoke() {
  local prompt_file="$1"
  local -a cmd=(codex exec --full-auto)

  if [[ -n "${RALPH_AGENT_MODEL:-}" ]]; then
    cmd+=(--model "$RALPH_AGENT_MODEL")
  fi

  log_info "Running: ${cmd[*]} < $prompt_file"
  "${cmd[@]}" < "$prompt_file"
}

agent_invoke_plan() {
  agent_invoke "$@"
}

agent_supports() {
  case "$1" in
    file_input|permission_bypass|model_override) return 0 ;;
    *) return 1 ;;
  esac
}
