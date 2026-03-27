## Critical Guardrails

### DO
- Search the codebase before implementing anything — reuse existing code
- Study patterns in existing source files and follow them consistently
- Work on ONLY the current task — nothing else
- Run ALL verification steps before considering work done
- Read and act on ALL error output (compiler errors, test failures, lint warnings) — these are your self-correction signals
- Use environment variables for API keys and secrets
- Validate data from external APIs before trusting it

### DON'T — Explicit Anti-Patterns
- **DON'T** assume something is not implemented — always check existing code first
- **DON'T** refactor or rewrite code outside the scope of the current task
- **DON'T** delete or modify existing tests unless the current task explicitly requires it
- **DON'T** implement future tasks or add unrequested features
- **DON'T** declare the task complete without running ALL verification_steps from the story
- **DON'T** hardcode API keys, secrets, or credentials (use env vars)
- **DON'T** trust external API responses without validation
- **DON'T** commit code — the orchestrator handles all git operations
- **DON'T** modify state/prd.json — the orchestrator manages task status
- **DON'T** ignore failing tests by deleting or weakening them
