## End of Session Checklist

Before exiting, complete these steps in order:

1. **Verify your work**: Run ALL verification_steps from the current story. If any step fails, fix the issue before proceeding. Do not exit with broken code.

2. **Run quality checks**: Execute the project's lint, typecheck, and test commands. Read the full output. If anything fails, fix it. These errors are your self-correction signal — compiler and test output tells you exactly what's wrong.

3. **Append learnings to progress.txt**: Add an entry with:
   - What you implemented
   - Files changed
   - Any patterns discovered for future iterations
   - Any gotchas or non-obvious issues encountered
   - If verification failed and you fixed it, note what went wrong

4. **Update AGENTS.md** (if applicable): If you discovered reusable codebase patterns, naming conventions, or important architectural details, add them so future iterations benefit.

5. **Exit cleanly**: Do NOT commit. Do NOT modify state/prd.json. The orchestrator (ralph.sh) handles all git and state operations after you exit.
