#!/usr/bin/env bash
# prompt.sh - Template interpolation engine using awk.
# Replaces {{VAR}} placeholders and {{FRAGMENT:name}} includes.

# Associative array for template variables (bash 4+).
declare -A _PROMPT_VARS

# Set a template variable. Usage: prompt_set_var NAME "value"
prompt_set_var() {
  _PROMPT_VARS["$1"]="$2"
}

# Clear all template variables.
prompt_clear_vars() {
  _PROMPT_VARS=()
}

# Assemble a prompt from a template file.
# 1. Expands {{FRAGMENT:name}} by including prompts/fragments/<name>.md
# 2. Replaces {{VAR_NAME}} with values set via prompt_set_var
# Output goes to a temp file; prints the temp file path to stdout.
prompt_assemble() {
  local template="$1"
  local prompts_dir="${RALPH_PROMPTS_DIR:-prompts}"
  local fragments_dir="$prompts_dir/fragments"

  if [[ ! -f "$template" ]]; then
    log_error "Template not found: $template"
    return 1
  fi

  local outfile
  outfile="$(platform_mktemp .md)"

  # Phase 1: Expand fragment includes
  local expanded
  expanded="$(platform_mktemp .md)"
  _prompt_expand_fragments "$template" "$fragments_dir" > "$expanded"

  # Phase 2: Replace {{VAR}} placeholders using awk
  local awk_script=""
  for key in "${!_PROMPT_VARS[@]}"; do
    # Escape special chars in value for awk gsub
    local val="${_PROMPT_VARS[$key]}"
    # Replace backslashes first, then ampersands (awk gsub special chars)
    val="${val//\\/\\\\}"
    val="${val//&/\\&}"
    awk_script="${awk_script}gsub(/\{\{${key}\}\}/, \"${val}\"); "
  done

  if [[ -n "$awk_script" ]]; then
    awk "{${awk_script}print}" "$expanded" > "$outfile"
  else
    cp "$expanded" "$outfile"
  fi

  rm -f "$expanded"
  echo "$outfile"
}

# Internal: recursively expand {{FRAGMENT:name}} directives.
_prompt_expand_fragments() {
  local file="$1"
  local frag_dir="$2"

  while IFS= read -r line; do
    if [[ "$line" =~ \{\{FRAGMENT:([a-zA-Z0-9_-]+)\}\} ]]; then
      local frag_name="${BASH_REMATCH[1]}"
      local frag_file="$frag_dir/$frag_name.md"
      if [[ -f "$frag_file" ]]; then
        # Recursively expand fragments within fragments
        _prompt_expand_fragments "$frag_file" "$frag_dir"
      else
        log_warn "Fragment not found: $frag_file"
        echo "$line"
      fi
    else
      echo "$line"
    fi
  done < "$file"
}
