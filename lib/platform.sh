#!/usr/bin/env bash
# platform.sh - Cross-platform compatibility shims
# Detects OS and provides portable alternatives for common operations.

RALPH_PLATFORM=""

platform_detect() {
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) RALPH_PLATFORM="windows" ;;
    Darwin*)               RALPH_PLATFORM="macos"   ;;
    Linux*)                RALPH_PLATFORM="linux"   ;;
    *)                     RALPH_PLATFORM="unknown" ;;
  esac
}

# Portable sed -i (GNU vs BSD)
platform_sed_inplace() {
  local expression="$1"
  local file="$2"
  if [[ "$RALPH_PLATFORM" == "macos" ]]; then
    sed -i '' "$expression" "$file"
  else
    sed -i "$expression" "$file"
  fi
}

# Portable realpath (macOS and some minimal installs lack it)
platform_realpath() {
  local target="$1"
  if command -v realpath &>/dev/null; then
    realpath "$target"
  elif command -v greadlink &>/dev/null; then
    greadlink -f "$target"
  elif command -v readlink &>/dev/null; then
    # GNU readlink
    readlink -f "$target" 2>/dev/null || {
      # Fallback: use cd + pwd
      local dir
      dir="$(cd "$(dirname "$target")" && pwd)"
      echo "$dir/$(basename "$target")"
    }
  else
    # Last resort
    local dir
    dir="$(cd "$(dirname "$target")" && pwd)"
    echo "$dir/$(basename "$target")"
  fi
}

# Portable mktemp (consistent across platforms)
platform_mktemp() {
  local suffix="${1:-.tmp}"
  mktemp "${TMPDIR:-/tmp}/ralph-XXXXXX${suffix}"
}

# Initialize on source
platform_detect
