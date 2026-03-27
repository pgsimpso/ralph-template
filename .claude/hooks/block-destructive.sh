#!/bin/bash
# block-destructive.sh
# PreToolUse hook that blocks destructive bash commands.
# Exit 0 = allow, Exit 2 = block (with stderr message shown to Claude).
# No jq dependency — uses grep to extract the command from JSON input.

INPUT=$(cat)

# Extract the command value from JSON without jq.
# Matches: "command": "..." (handles escaped quotes inside the value).
COMMAND=$(echo "$INPUT" | grep -oP '"command"\s*:\s*"\K(\\.|[^"])*' | head -1)

if [ -z "$COMMAND" ]; then
  exit 0
fi

# Normalize to lowercase for case-insensitive matching (Windows commands are case-insensitive)
COMMAND_LOWER=$(echo "$COMMAND" | tr '[:upper:]' '[:lower:]')

# --- Destructive patterns to block ---
BLOCK_PATTERNS=(
  # Unix
  'rm -rf'
  'rm -r '
  'rm -fr'
  'rimraf'
  'shred '
  'dd if='
  'mkfs'
  'truncate -s 0'
  ':> '
  # Git
  'git reset --hard'
  'git clean -f'
  'git clean -fd'
  'git clean -fx'
  'git checkout -- .'
  'git restore .'
  # Windows native (cmd.exe)
  'rd /s'
  'rd /q'
  'rmdir /s'
  'rmdir /q'
  'del /s'
  'del /f /s'
  'del /q /s'
  'erase /s'
  'format '
  # PowerShell destructive cmdlets
  'remove-item.*-recurse'
  'remove-item.*-force'
  'remove-item -r'
  'ri -r'
  'del -r'
  'clear-content'
  'set-content $null'
  # PowerShell invocations wrapping destructive commands
  'powershell.*remove-item'
  'powershell.*-recurse'
  'pwsh.*remove-item'
  'pwsh.*-recurse'
  'cmd /c rd'
  'cmd /c rmdir'
  'cmd /c del /s'
  'cmd.exe /c rd'
  'cmd.exe /c del'
)

for pattern in "${BLOCK_PATTERNS[@]}"; do
  if [[ "$COMMAND_LOWER" == *"$pattern"* ]]; then
    echo "BLOCKED: Command contains destructive pattern '$pattern'. Refusing to execute: $COMMAND" >&2
    exit 2
  fi
done

# --- Block recursive delete via find ---
if echo "$COMMAND_LOWER" | grep -qE 'find\s.*(-delete|rm\s)'; then
  echo "BLOCKED: 'find' with delete/rm detected. Refusing to execute: $COMMAND" >&2
  exit 2
fi

# --- Block piped destruction ---
if echo "$COMMAND_LOWER" | grep -qE '\|\s*xargs\s+rm'; then
  echo "BLOCKED: Piped rm via xargs detected. Refusing to execute: $COMMAND" >&2
  exit 2
fi

exit 0
