#!/usr/bin/env bash
# _base.sh - Agent adapter interface contract.
# Every adapter must source this file and override the required functions.
#
# Required functions:
#   agent_name()          - Human-readable name (stdout)
#   agent_available()     - Is the CLI installed? (exit 0/1)
#   agent_invoke()        - Run the agent. $1=prompt_file (exit 0/1)
#   agent_invoke_plan()   - Run the agent for planning. $1=prompt_file (exit 0/1)
#   agent_supports()      - Feature query. $1=feature_name (exit 0/1)
#
# Supported feature names for agent_supports():
#   budget_cap        - Can limit spend per invocation
#   system_prompt     - Can inject system-level instructions
#   file_input        - Can accept a file/stdin as prompt
#   permission_bypass - Can run without interactive permission prompts
#   model_override    - Can specify a different model

# Default implementations (adapters override these)

agent_name() {
  echo "base (not configured)"
}

agent_available() {
  log_error "agent_available() not implemented by adapter"
  return 1
}

agent_invoke() {
  log_error "agent_invoke() not implemented by adapter"
  return 1
}

agent_invoke_plan() {
  # Default: same as agent_invoke (adapters can override for different planning flags)
  agent_invoke "$@"
}

agent_supports() {
  # Default: nothing supported
  return 1
}

# Validate that an adapter implements all required functions.
# Call this after sourcing an adapter to catch missing overrides.
agent_validate() {
  local name
  name="$(agent_name)"
  if [[ "$name" == "base (not configured)" ]]; then
    log_error "Adapter did not override agent_name()"
    return 1
  fi
  return 0
}
