#!/usr/bin/env bash
# pre-commit.sh - Quality gates run before committing.
# Auto-detects project type and runs all applicable checks.
# Exit 0 = all pass, non-zero = at least one failure.
# All output goes to stdout/stderr so ralph.sh can capture it for retry feedback.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/gates.conf"

FAILURES=0
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# --- Detect project type ---
detect_project() {
  if [[ -f "package.json" ]]; then echo "node"; return; fi
  if [[ -f "Cargo.toml" ]]; then echo "rust"; return; fi
  if [[ -f "go.mod" ]]; then echo "go"; return; fi
  if [[ -f "pyproject.toml" ]] || [[ -f "setup.py" ]] || [[ -f "requirements.txt" ]]; then echo "python"; return; fi
  if [[ -f "*.csproj" ]] || [[ -f "*.sln" ]]; then echo "dotnet"; return; fi
  echo "unknown"
}

PROJECT_TYPE="$(detect_project)"

# --- Helper ---
run_gate() {
  local gate_name="$1"
  local gate_flag="$2"
  shift 2

  if [[ "$gate_flag" != "true" ]]; then
    return 0
  fi

  echo "=== GATE: $gate_name ==="
  if "$@"; then
    echo "=== PASS: $gate_name ==="
  else
    echo "=== FAIL: $gate_name ==="
    ((FAILURES++))
  fi
}

# --- Build gate ---
if [[ "$GATE_BUILD" == "true" ]]; then
  case "$PROJECT_TYPE" in
    node)
      if grep -q '"build"' package.json 2>/dev/null; then
        run_gate "build" "true" npm run build
      fi
      ;;
    rust)   run_gate "build" "true" cargo build ;;
    go)     run_gate "build" "true" go build ./... ;;
    dotnet) run_gate "build" "true" dotnet build ;;
    python) ;; # Python doesn't have a build step
  esac
fi

# --- Lint gate ---
if [[ "$GATE_LINT" == "true" ]]; then
  case "$PROJECT_TYPE" in
    node)
      if command -v npx &>/dev/null && [[ -f ".eslintrc"* ]] || grep -q '"eslint"' package.json 2>/dev/null; then
        run_gate "lint" "true" npx eslint . --max-warnings 0
      elif command -v npx &>/dev/null && grep -q '"lint"' package.json 2>/dev/null; then
        run_gate "lint" "true" npm run lint
      fi
      ;;
    rust)   run_gate "lint" "true" cargo clippy -- -D warnings ;;
    go)     run_gate "lint" "true" golangci-lint run 2>/dev/null || go vet ./... ;;
    python)
      if command -v ruff &>/dev/null; then
        run_gate "lint" "true" ruff check .
      elif command -v pylint &>/dev/null; then
        run_gate "lint" "true" pylint --errors-only .
      fi
      ;;
  esac
fi

# --- Typecheck gate ---
if [[ "$GATE_TYPECHECK" == "true" ]]; then
  case "$PROJECT_TYPE" in
    node)
      if [[ -f "tsconfig.json" ]]; then
        run_gate "typecheck" "true" npx tsc --noEmit
      fi
      ;;
    python)
      if command -v mypy &>/dev/null; then
        run_gate "typecheck" "true" mypy .
      fi
      ;;
    rust) ;; # Rust typechecking is part of cargo build
    go)   ;; # Go typechecking is part of go build
  esac
fi

# --- Test gate ---
if [[ "$GATE_TEST" == "true" ]]; then
  case "$PROJECT_TYPE" in
    node)
      if grep -q '"test"' package.json 2>/dev/null; then
        run_gate "test" "true" npm test
      fi
      ;;
    rust)   run_gate "test" "true" cargo test ;;
    go)     run_gate "test" "true" go test ./... ;;
    python)
      if command -v pytest &>/dev/null; then
        run_gate "test" "true" pytest
      elif [[ -f "manage.py" ]]; then
        run_gate "test" "true" python manage.py test
      fi
      ;;
    dotnet) run_gate "test" "true" dotnet test ;;
  esac
fi

# --- E2E gate ---
if [[ "$GATE_E2E" == "true" ]]; then
  case "$PROJECT_TYPE" in
    node)
      if grep -q '"test:e2e"' package.json 2>/dev/null; then
        run_gate "e2e" "true" npm run test:e2e
      elif grep -q '"e2e"' package.json 2>/dev/null; then
        run_gate "e2e" "true" npm run e2e
      fi
      ;;
    python)
      if [[ -d "tests/e2e" ]]; then
        run_gate "e2e" "true" pytest tests/e2e/
      fi
      ;;
  esac
fi

# --- Custom gate ---
if [[ -n "$GATE_CUSTOM" ]] && [[ -x "$GATE_CUSTOM" ]]; then
  run_gate "custom" "true" "$GATE_CUSTOM"
fi

# --- Summary ---
if [[ $FAILURES -gt 0 ]]; then
  echo ""
  echo "=== $FAILURES gate(s) FAILED ==="
  exit 1
else
  echo ""
  echo "=== All gates PASSED ==="
  exit 0
fi
