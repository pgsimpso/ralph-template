# Ralph Wiggum Loop Template

A reusable template for iterative AI-driven software development. Takes a simple prompt and builds it into a fully planned, iteratively implemented project using autonomous coding agents.

## Concept

Long-running AI agents suffer from context window limits, premature completion, and drift. The Ralph Wiggum loop solves this by:

1. **Fresh context per iteration** — each loop spawns a new agent instance with clean context
2. **Disk-based external memory** — persistent state via git, prd.json, and progress.txt
3. **Automated backpressure** — quality gates (lint, typecheck, test, e2e) provide feedback signals that agents use to self-correct

The human focuses on high-level decisions. The machine handles the iteration.

## Quickstart

```bash
# 1. Create a new project from the template
./init.sh my-project --prompt "Build a CLI tool that converts CSV to JSON"

# 2. Configure your agent
cd my-project
# Edit ralph.conf — set RALPH_AGENT to claude, codex, or copilot

# 3. Plan — enriches your prompt into specs and a structured PRD
./ralph.sh plan

# 4. Review the plan
cat state/prd.json | jq '.stories | length'
ls specs/

# 5. Build — iteratively implements each story
./ralph.sh build
```

## How It Works

### Phase 1: Planning (`./ralph.sh plan`)

Three sequential agent invocations:
1. **Enrich** — expands your simple prompt using JTBD framework into functional areas
2. **Specs** — creates detailed spec files in `specs/` for each topic of concern
3. **PRD** — generates `state/prd.json` with granular, testable stories

### Phase 2: Building (`./ralph.sh build`)

```
while tasks remain:
    1. Select next pending task from prd.json
    2. Assemble prompt (task + context + guardrails)
    3. Spawn fresh agent instance
    4. Agent implements code + appends learnings to progress.txt
    5. Quality gates validate the changes (lint, typecheck, test, e2e)
    6. If gates pass → commit + mark done
    7. If gates fail → feed errors back + retry (or mark failed)
    8. Sleep 2s → next iteration
```

## Commands

| Command | Description |
|---------|-------------|
| `./ralph.sh plan` | Enrich prompt into specs and PRD |
| `./ralph.sh build` | Iteratively implement stories |
| `./ralph.sh resume` | Continue build (resets stuck tasks) |
| `./ralph.sh status` | Show task counts and progress |
| `./ralph.sh test` | Validate template integrity |

### Options

| Flag | Description |
|------|-------------|
| `--agent NAME` | Agent adapter: `claude`, `codex`, `copilot` |
| `--max-iterations N` | Override iteration cap |
| `--dry-run` | Print assembled prompts without invoking agent |
| `--debug` | Enable verbose logging |

## Supported Agents

| Agent | CLI | Adapter |
|-------|-----|---------|
| Claude Code | `claude` | `agents/claude.sh` |
| OpenAI Codex | `codex` | `agents/codex.sh` |
| GitHub Copilot | `gh copilot` | `agents/copilot.sh` |

Adding a new agent is one file — see [agents/README.md](agents/README.md).

## Configuration

Edit `ralph.conf` to customize:

- **Agent selection** — which CLI to use, model override
- **Loop control** — max iterations, budget cap, retry policy
- **Per-iteration setup** — dev server startup, baseline verification
- **Quality gates** — which checks to enable (all on by default)

## Quality Gates (Backpressure)

Gates are the feedback mechanism that makes the loop converge. Without them, the agent cannot self-correct. All gates are enabled by default:

| Gate | What it checks |
|------|---------------|
| Build | Does the code compile? |
| Lint | ESLint, clippy, golint, etc. |
| Typecheck | tsc --noEmit, mypy, etc. |
| Test | Full test suite |
| E2E | Project-type-specific verification |
| Custom | Your own gate script |

Gate failures are captured and fed back to the next iteration as self-correction context.

## Project Structure

```
your-project/
├── ralph.sh          # Main loop orchestrator
├── ralph.conf        # Configuration
├── prompt.md         # Your simple prompt
├── agents/           # Agent adapters (one file per agent)
├── prompts/          # Prompt templates and fragments
├── gates/            # Quality gate scripts
├── lib/              # Shell library (state, git, logging, etc.)
├── specs/            # [Generated] Specification files
├── state/            # [Generated] prd.json + progress.txt
├── CLAUDE.md         # Claude Code project instructions
└── AGENTS.md         # Codebase patterns (updated by iterations)
```

## Prerequisites

- **bash** 4+
- **git**
- **jq**
- At least one agent CLI (`claude`, `codex`, or `gh copilot`)

## References

- [How to Ralph Wiggum](https://github.com/ghuntley/how-to-ralph-wiggum) — Geoffrey Huntley's guide
- [snarktank/ralph](https://github.com/snarktank/ralph) — Implementation reference
- [Effective Harnesses for Long-Running Agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents) — Anthropic
- [Skills, Shell & Tips](https://developers.openai.com/blog/skills-shell-tips) — OpenAI
- [Don't Waste Your Backpressure](https://banay.me/dont-waste-your-backpressure/) — Quality gates philosophy
