# Adding a New Agent Adapter

1. Create `agents/<name>.sh`
2. Source `agents/_base.sh` at the top of your file
3. Override all required functions:
   - `agent_name` - return a human-readable name
   - `agent_available` - exit 0 if CLI is installed, 1 if not
   - `agent_invoke` - run the agent with `$1` as the prompt file path
   - `agent_invoke_plan` - (optional) run agent for planning phase (defaults to `agent_invoke`)
   - `agent_supports` - return 0/1 for feature queries (budget_cap, system_prompt, file_input, permission_bypass, model_override)
4. Test with: `./ralph.sh build --agent <name> --dry-run --max-iterations 1`

## Example minimal adapter

```bash
#!/usr/bin/env bash
# myagent.sh

agent_name() { echo "My Agent"; }
agent_available() { command -v myagent &>/dev/null; }
agent_invoke() { myagent run --auto < "$1"; }
agent_supports() {
  case "$1" in
    file_input|permission_bypass) return 0 ;;
    *) return 1 ;;
  esac
}
```

No changes to `ralph.sh` are needed - just pass `--agent myagent` on the command line.
