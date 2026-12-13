---
name: get-shit-done
description: "Use for structured spec-driven workflow for planning and executing software projects. Trigger on 'GSD', 'plan this out', 'break down this project', 'roadmap', 'sprint planning', 'spec-driven'."
origin: gsd-build/get-shit-done
---

# Get Shit Done (GSD) — Spec-Driven Development

Structured planning, phase execution, and verification for software projects.

## When to Use

- User asks to plan a complex multi-PR project
- Breaking down work into phases with clear deliverables
- Sprint planning or roadmap creation
- Spec-driven development workflows
- Multi-session engineering projects

## Core Workflow

### 1. Plan Phase
```
Objective → Break into phases → Define deliverables → Set acceptance criteria
```

### 2. Execute Phase
```
Pick phase → Implement → Test → Verify → Mark complete → Next phase
```

### 3. Verify Phase
```
Run tests → Check specs → Review → Document → Close
```

## Project Structure

```
.gsd/
├── planning/
│   ├── config.json          # Project configuration
│   ├── ROADMAP.md           # High-level phases
│   ├── phases/
│   │   ├── 01-auth.md       # Phase-specific spec
│   │   ├── 02-api.md
│   │   └── 03-dashboard.md
│   └── current.md           # Active phase summary
└── workflows/
    └── spikes/              # Research outputs
```

## Phase File Format

```markdown
# Phase: Authentication System

## Objective
Implement JWT-based authentication with login, register, and password reset.

## Deliverables
- [ ] User registration endpoint
- [ ] Login endpoint with JWT
- [ ] Password reset flow
- [ ] Auth middleware

## Acceptance Criteria
- [ ] All endpoints return proper status codes
- [ ] Tokens expire after 24h
- [ ] Passwords hashed with bcrypt
- [ ] Tests pass with >80% coverage

## Dependencies
- Database schema (Phase 0)

## Notes
- Use refresh token pattern
- Implement rate limiting on login
```

## Commands

| Command | Purpose |
|---------|---------|
| `/gsd-new-project` | Initialize new project plan |
| `/gsd-status` | Show current phase and progress |
| `/gsd-next` | Move to next task in current phase |
| `/gsd-verify` | Run verification on current phase |
| `/gsd-spike` | Research spike for unknowns |

## Planning Checklist

- [ ] Clear objective stated
- [ ] Phases ordered by dependency
- [ ] Each phase has deliverables
- [ ] Acceptance criteria defined
- [ ] Dependencies documented
- [ ] Estimated complexity (S/M/L)

## Anti-Patterns

- Don't skip planning for "quick" tasks — they compound
- Don't mix unrelated changes in one phase
- Don't proceed to next phase without verification
- Don't ignore dependencies — they cause cascading failures

## Integration with Other Skills

| Pair With | For |
|-----------|-----|
| `code-review` | Verify phase deliverables |
| `test-strategy` | Write tests for each phase |
| `git-discipline` | Branch per phase |
