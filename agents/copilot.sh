#!/usr/bin/env bash
# copilot.sh - GitHub Copilot CLI adapter for the Ralph loop.
# Requires: gh cli with copilot extension (gh copilot)

agent_name() {
  echo "GitHub Copilot CLI"
}

agent_available() {
  command -v gh &>/dev/null && gh copilot --help &>/dev/null
}

agent_invoke() {
  local prompt_file="$1"
  local prompt_text
  prompt_text="$(cat "$prompt_file")"

  log_info "Running: gh copilot < $prompt_file"
  echo "$prompt_text" | gh copilot
}

agent_invoke_plan() {
  agent_invoke "$@"
}

agent_supports() {
  case "$1" in
    file_input|permission_bypass) return 0 ;;
    *) return 1 ;;
  esac
}
