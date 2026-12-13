---
name: debug-methodical
description: "Use for debugging issues, errors, or unexpected behavior. Trigger on 'debug', 'fix this bug', 'why is this broken', 'error in', 'not working'. Systematic root cause analysis."
---

# Debugging Methodology

Systematic approach to finding and fixing bugs.

## Step 1: Reproduce

Before fixing, ensure you can reproduce:
- What are the exact steps to trigger?
- What is the expected vs actual behavior?
- What is the error message/stack trace?
- Does it happen consistently or intermittently?

## Step 2: Isolate

Binary search the problem space:

```
Is it in:
├── Frontend?
│   ├── Component rendering?
│   ├── State management?
│   └── API calls?
├── Backend?
│   ├── Route handler?
│   ├── Business logic?
│   └── Database queries?
├── Infrastructure?
│   ├── Network?
│   ├── DNS?
│   └── Permissions?
└── Configuration?
    ├── Environment vars?
    ├── Feature flags?
    └── Dependencies?
```

## Step 3: Hypothesize

Form 2-3 hypotheses, ranked by likelihood:
1. **Most likely**: Based on recent changes, common patterns
2. **Less likely**: Edge cases, race conditions
3. **Least likely**: Framework bugs, cosmic rays

## Step 4: Investigate

Use targeted debugging tools:

| Context | Tool |
|---------|------|
| TypeScript/JS | `console.log`, debugger, React DevTools |
| Python | `pdb`, `breakpoint()`, logging |
| Rust | `dbg!()`, `RUST_BACKTRACE=1` |
| .NET | Visual Studio debugger, `dotnet-dump` |
| SQL | Query logs, EXPLAIN ANALYZE |
| Git | `git bisect` for regression |

## Step 5: Fix & Verify

1. Write a failing test that reproduces the bug
2. Apply the minimal fix
3. Verify test passes
4. Verify no regressions (run full test suite)
5. Check for similar patterns elsewhere

## Common Bug Categories

### Null/Undefined
```typescript
// Bug: accessing property of undefined
const name = user.profile.name; // crashes if profile undefined

// Fix: optional chaining + nullish coalescing
const name = user?.profile?.name ?? 'Unknown';
```

### Race Conditions
```typescript
// Bug: concurrent state mutations
let count = 0;
async function increment() {
  const current = count; // read
  await someAsyncWork(); // others may write here
  count = current + 1;   // overwrites
}

// Fix: atomic operation
const count = await db.increment('counter', 1);
```

### Off-by-One
```typescript
// Bug: wrong boundary
for (let i = 0; i <= arr.length; i++) { // arr[i] undefined on last

// Fix: correct boundary
for (let i = 0; i < arr.length; i++) {
```

## Debugging Checklist

- [ ] Can you reproduce the issue?
- [ ] Have you read the full error message?
- [ ] Have you checked recent changes (git log)?
- [ ] Have you checked the documentation?
- [ ] Is the issue in dependencies?
- [ ] Have you tried a clean build/restart?
- [ ] Is it environment-specific?
