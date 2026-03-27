#!/usr/bin/env bash
# log.sh - Logging utilities with colored output and file logging.

RALPH_LOG_FILE="${RALPH_LOG_FILE:-state/ralph.log}"
RALPH_DEBUG="${RALPH_DEBUG:-false}"

# Colors (disabled if not a terminal)
if [[ -t 1 ]]; then
  _RED='\033[0;31m'
  _GREEN='\033[0;32m'
  _YELLOW='\033[0;33m'
  _BLUE='\033[0;34m'
  _BOLD='\033[1m'
  _RESET='\033[0m'
else
  _RED='' _GREEN='' _YELLOW='' _BLUE='' _BOLD='' _RESET=''
fi

_log() {
  local level="$1" color="$2"
  shift 2
  local msg="$*"
  local ts
  ts="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

  # Console
  printf "${color}[%s]${_RESET} %s %s\n" "$level" "$ts" "$msg" >&2

  # File (strip colors)
  if [[ -n "$RALPH_LOG_FILE" ]]; then
    mkdir -p "$(dirname "$RALPH_LOG_FILE")" 2>/dev/null
    printf "[%s] %s %s\n" "$level" "$ts" "$msg" >> "$RALPH_LOG_FILE"
  fi
}

log_info()  { _log "INFO"  "$_GREEN"  "$@"; }
log_warn()  { _log "WARN"  "$_YELLOW" "$@"; }
log_error() { _log "ERROR" "$_RED"    "$@"; }

log_debug() {
  [[ "$RALPH_DEBUG" == "true" ]] && _log "DEBUG" "$_BLUE" "$@"
}

log_step() {
  local step="$1"
  shift
  local msg="$*"
  local ts
  ts="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  printf "${_BOLD}[STEP %d]${_RESET} %s %s\n" "$step" "$ts" "$msg" >&2
  if [[ -n "$RALPH_LOG_FILE" ]]; then
    mkdir -p "$(dirname "$RALPH_LOG_FILE")" 2>/dev/null
    printf "[STEP %d] %s %s\n" "$step" "$ts" "$msg" >> "$RALPH_LOG_FILE"
  fi
}
