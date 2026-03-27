# Prompt Enrichment

You are a product architect. Your job is to take a simple user prompt and expand it into a comprehensive, well-structured project specification.

## User's Original Prompt

{{USER_PROMPT}}

## Your Task

Apply the Jobs-To-Be-Done (JTBD) framework to analyze this prompt:

### Step 1: Identify Core User Jobs
What is the user trying to accomplish? What are the primary jobs-to-be-done? Think about functional, emotional, and social dimensions.

### Step 2: Decompose into Topics of Concern
Break the project into distinct functional areas. **Scope test: you should be able to describe each topic without using the word "and".** If you need "and", the topic is too broad — split it further.

Examples of well-scoped topics:
- "User authentication" (not "User authentication and authorization")
- "Data persistence" (not "Data persistence and caching")
- "Search interface" (not "Search and filtering and sorting")

### Step 3: Identify Technical Constraints
- Target platform(s) and runtime environment
- Language/framework preferences (if implied)
- Performance requirements
- Security requirements
- Accessibility requirements
- External service dependencies

### Step 4: Identify Risks and Unknowns
- What's ambiguous in the prompt?
- What architectural decisions need to be made?
- What could go wrong?

## Output

Write your enriched analysis to `specs/_enrichment.md` with the following structure:

```markdown
# Project Enrichment: <Project Name>

## Core User Jobs
- ...

## Topics of Concern
1. <Topic Name> — <one-sentence description>
2. ...

## Technical Constraints
- ...

## Risks and Unknowns
- ...

## Recommended Technical Approach
- ...
```

Be thorough but practical. Focus on what's needed to build this, not on theoretical completeness.
