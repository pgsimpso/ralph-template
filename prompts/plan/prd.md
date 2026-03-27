# PRD Generation — Create state/prd.json

You are a project planner. Your job is to read all specification files and generate a structured, granular product requirements document as JSON.

## Context

Read ALL files in `specs/` (except `_enrichment.md`). Each file describes a topic of concern with user stories and acceptance criteria.

## Your Task

Generate `state/prd.json` with the following exact schema:

```json
{
  "project": "<project name>",
  "version": "1.0.0",
  "created": "<ISO-8601 date>",
  "stories": [
    {
      "id": "<category>-<NNN>",
      "category": "<topic name>",
      "priority": <1-999>,
      "title": "<short action title>",
      "description": "<what to implement — describe as an end-to-end user action>",
      "acceptance_criteria": ["<testable criterion 1>", "<testable criterion 2>"],
      "verification_steps": [
        "<concrete, executable step 1>",
        "<concrete, executable step 2>"
      ],
      "depends_on": ["<story-id>"],
      "status": "pending",
      "iteration": null,
      "completed_at": null
    }
  ]
}
```

## Critical Constraints

### Story Sizing
Each story MUST be implementable in a single agent context window:
- Roughly 1-3 files changed per story
- If a story would touch more than 3 files, decompose it into smaller stories
- Foundation stories (project setup, config, core data models) come first

### Granularity
- For substantial projects, aim for **200+ granular stories**
- Each story describes a single, atomic piece of functionality
- A story should be completable in one iteration of the build loop
- Do NOT create large umbrella stories — decompose them

### Descriptions as User Actions
- Descriptions should be end-to-end user actions, not implementation details
- Good: "User can register with email and password"
- Bad: "Implement bcrypt password hashing utility function"

### Verification Steps
- MUST be concrete, executable actions (not abstract criteria)
- The agent executing this story will follow these steps literally to verify the work
- Include specific test commands, URLs to navigate, buttons to click, output to check
- Examples:
  - "Run `npm test -- --grep auth` and verify all tests pass"
  - "Run `./myapp --help` and verify the help text includes the new command"
  - "Navigate to http://localhost:3000/login in a browser"
  - "Enter test@example.com / password123 and click Submit"
  - "Verify redirect to /dashboard with welcome message"

### Dependencies
- Use `depends_on` to express ordering (story IDs that must complete first)
- Project setup / scaffolding stories should have no dependencies and priority 1
- UI stories typically depend on their backing data/API stories

### Priority
- Lower number = higher priority (1 is highest)
- Foundation/setup: 1-10
- Core data models: 10-50
- API/backend: 50-100
- UI/frontend: 100-200
- Polish/optimization: 200+

## Output

Write the JSON to `state/prd.json`. Ensure it is valid JSON (parseable by `jq`).
Do not wrap it in markdown code fences — write the raw JSON file.
