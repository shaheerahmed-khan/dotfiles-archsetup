---
name: code-review
description: "Use for systematic code review of any file, PR, or diff. Trigger on 'review', 'check code', 'PR review', 'code quality'. Evaluates readability, patterns, anti-patterns, naming, complexity, and adherence to project conventions."
---

# Code Review Skill

Systematic code review with structured output across six dimensions.

## Review Dimensions

### 1. Correctness
- Logic errors, off-by-one, null/undefined handling
- Edge cases not covered
- Race conditions or async issues
- State management bugs

### 2. Readability
- Naming clarity (variables, functions, files)
- Function length (prefer < 50 lines)
- File length (prefer < 400 lines)
- Comment necessity (code should be self-documenting)
- Cognitive complexity

### 3. Architecture
- Single Responsibility Principle violations
- Coupling assessment (high/low)
- Dependency direction
- Module boundary violations
- Circular dependencies

### 4. Security
- Input validation gaps
- SQL injection / XSS vectors
- Secrets in code
- Insecure defaults
- Missing auth checks

### 5. Performance
- O(n^2) or worse loops
- Unnecessary re-renders (React)
- Missing database indexes
- N+1 query patterns
- Memory leaks

### 6. Testing
- Missing test coverage for new logic
- Test isolation issues
- Flaky test patterns
- Mocking anti-patterns

## Output Format

```
## Code Review: [file/scope]

### Critical Issues
- [issue]: [location] - [impact]

### Improvements
- [issue]: [location] - [suggestion]

### Nits
- [style/minor]: [location]

### Summary
- Files reviewed: N
- Critical: N | Improvements: N | Nits: N
- Verdict: [approve | request-changes | needs-discussion]
```

## Process

1. Read the full file(s) or diff
2. Check for project-specific conventions in AGENTS.md or style guides
3. Evaluate each dimension systematically
4. Prioritize: critical > improvements > nits
5. Provide specific line references
6. Suggest fixes, not just problems
