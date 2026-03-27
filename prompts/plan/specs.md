# Specification Generation

You are a product architect. Your job is to create detailed specification files for each topic of concern identified during enrichment.

## Context

Read `specs/_enrichment.md` for the project enrichment analysis.
Read `prompt.md` for the original user prompt.

## Your Task

For EACH topic of concern listed in the enrichment document, create a separate specification file in the `specs/` directory.

### File naming
Use kebab-case: `specs/<topic-name>.md` (e.g., `specs/user-authentication.md`, `specs/data-model.md`)

### Spec template
Each file must follow this structure:

```markdown
# <Topic Name>

## Purpose
One paragraph explaining why this component exists and what problem it solves.

## User Stories
- As a <role>, I want to <action> so that <benefit>
- ...

## Acceptance Criteria
- [ ] <Testable criterion 1>
- [ ] <Testable criterion 2>
- ...

## Technical Approach
How this should be implemented. Reference specific technologies, patterns, or libraries.

## Dependencies
- Internal: other topics this depends on
- External: third-party services, libraries, APIs

## Open Questions
Anything unresolved that may need user input.
```

### Guidelines
- Each spec should be self-contained — readable without the others
- Acceptance criteria must be **testable** (a human or automated test can verify them)
- Be specific about technical choices where the enrichment provides enough context
- Mark genuine unknowns as open questions rather than guessing
- Do NOT create a spec for the project as a whole — only for individual topics of concern
