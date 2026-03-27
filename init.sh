#!/usr/bin/env bash
# init.sh - One-time project bootstrapper.
# Copies the ralph template into a new project directory and initializes it.
#
# Usage: ./init.sh <target-dir> [--prompt "your simple prompt"]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- Parse arguments ---
TARGET_DIR=""
USER_PROMPT=""
PROMPT_FILE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --prompt)
      USER_PROMPT="$2"
      shift 2
      ;;
    --prompt-file)
      PROMPT_FILE="$2"
      shift 2
      ;;
    -h|--help)
      echo "Usage: ./init.sh <target-dir> [--prompt TEXT | --prompt-file PATH]"
      echo ""
      echo "Creates a new Ralph project from the template."
      echo ""
      echo "Options:"
      echo "  --prompt TEXT       Write TEXT as prompt.md in the new project"
      echo "  --prompt-file PATH  Copy a markdown file as prompt.md in the new project"
      echo "  -h, --help          Show this help"
      exit 0
      ;;
    *)
      if [[ -z "$TARGET_DIR" ]]; then
        TARGET_DIR="$1"
      else
        echo "Error: unexpected argument '$1'" >&2
        exit 1
      fi
      shift
      ;;
  esac
done

if [[ -z "$TARGET_DIR" ]]; then
  echo "Error: target directory required." >&2
  echo "Usage: ./init.sh <target-dir> [--prompt TEXT | --prompt-file PATH]" >&2
  exit 1
fi

# Resolve prompt file to content
if [[ -n "$PROMPT_FILE" ]]; then
  if [[ ! -f "$PROMPT_FILE" ]]; then
    echo "Error: prompt file not found: $PROMPT_FILE" >&2
    exit 1
  fi
  USER_PROMPT="$(cat "$PROMPT_FILE")"
fi

# --- Check prerequisites ---
echo "Checking prerequisites..."

check_cmd() {
  if command -v "$1" &>/dev/null; then
    echo "  [OK] $1"
    return 0
  else
    echo "  [MISSING] $1"
    return 1
  fi
}

PREREQS_OK=true
check_cmd git   || PREREQS_OK=false
check_cmd jq    || PREREQS_OK=false
check_cmd bash  || PREREQS_OK=false

# Check for at least one agent CLI
AGENT_FOUND=false
for agent_cmd in claude codex "gh copilot"; do
  if command -v "$(echo "$agent_cmd" | cut -d' ' -f1)" &>/dev/null; then
    echo "  [OK] $agent_cmd (agent CLI)"
    AGENT_FOUND=true
    break
  fi
done
if [[ "$AGENT_FOUND" == "false" ]]; then
  echo "  [WARN] No agent CLI found (claude, codex, or gh). Install at least one."
fi

if [[ "$PREREQS_OK" == "false" ]]; then
  echo ""
  echo "Error: missing prerequisites. Install git, jq, and bash 4+ before continuing." >&2
  exit 1
fi

# --- Create target directory ---
if [[ -d "$TARGET_DIR" ]]; then
  if [[ -n "$(ls -A "$TARGET_DIR" 2>/dev/null)" ]]; then
    echo "Error: target directory '$TARGET_DIR' is not empty." >&2
    exit 1
  fi
else
  mkdir -p "$TARGET_DIR"
fi

# --- Copy template files ---
echo ""
echo "Copying template to $TARGET_DIR..."

# Excludes: template's own .git, generated state, generated specs, node_modules
if command -v rsync &>/dev/null; then
  rsync -a \
    --exclude='.git' \
    --exclude='node_modules' \
    --exclude='state/prd.json' \
    --exclude='state/progress.txt' \
    --exclude='state/ralph.log' \
    "$SCRIPT_DIR/" "$TARGET_DIR/"
else
  # Fallback: cp doesn't copy dotfiles with *, so handle them explicitly
  cp -r "$SCRIPT_DIR"/* "$TARGET_DIR/"
  for dotfile in .claude .gitignore .gitattributes; do
    if [[ -e "$SCRIPT_DIR/$dotfile" ]]; then
      cp -r "$SCRIPT_DIR/$dotfile" "$TARGET_DIR/"
    fi
  done
  # Remove generated state that shouldn't carry over
  rm -f "$TARGET_DIR/state/prd.json" "$TARGET_DIR/state/progress.txt" "$TARGET_DIR/state/ralph.log"
fi

# Remove any specs from the template (keep only .gitkeep)
find "$TARGET_DIR/specs" -name '*.md' -delete 2>/dev/null || true

# Ensure .gitkeep files exist
touch "$TARGET_DIR/state/.gitkeep" "$TARGET_DIR/specs/.gitkeep"

# --- Write prompt if provided ---
if [[ -n "$USER_PROMPT" ]]; then
  echo "$USER_PROMPT" > "$TARGET_DIR/prompt.md"
  echo "Wrote prompt to prompt.md"
fi

# --- Make scripts executable ---
chmod +x "$TARGET_DIR/ralph.sh" "$TARGET_DIR/init.sh" "$TARGET_DIR/gates/"*.sh 2>/dev/null || true

# --- Initialize git ---
echo ""
echo "Initializing git repository..."
cd "$TARGET_DIR"
git init
git add -A
git commit -m "chore: initialize ralph project from template"

# --- Print summary ---
echo ""
echo "=========================================="
echo "  Ralph project initialized!"
echo "=========================================="
echo ""
echo "  Directory: $TARGET_DIR"
echo ""
echo "  Next steps:"
echo "    1. cd $TARGET_DIR"
if [[ -z "$USER_PROMPT" ]]; then
  echo "    2. Write your prompt in prompt.md"
  echo "    3. Edit ralph.conf (set your preferred agent)"
  echo "    4. ./ralph.sh plan"
  echo "    5. Review specs/ and state/prd.json"
  echo "    6. ./ralph.sh build"
else
  echo "    2. Edit ralph.conf (set your preferred agent)"
  echo "    3. ./ralph.sh plan"
  echo "    4. Review specs/ and state/prd.json"
  echo "    5. ./ralph.sh build"
fi
echo ""
