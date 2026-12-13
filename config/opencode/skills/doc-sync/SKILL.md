---
name: doc-sync
description: "Use for keeping documentation in sync with code. Trigger on 'update docs', 'document this', 'doc drift', 'add comments', 'write README'."
---

# Documentation Sync Skill

Keep documentation accurate, complete, and useful.

## Documentation Types

### 1. Code-Level Documentation

#### JSDoc / Docstrings
```typescript
/**
 * Creates a new user account.
 * 
 * @param input - User registration data
 * @returns The created user with assigned ID
 * @throws {ValidationError} If input fails validation
 * @throws {ConflictError} If email already exists
 * 
 * @example
 * const user = await createUser({
 *   email: 'alice@example.com',
 *   name: 'Alice'
 * });
 */
async function createUser(input: CreateUserInput): Promise<User> {
  // implementation
}
```

#### Type Documentation
```typescript
/**
 * Configuration for the database connection pool.
 * 
 * @property max - Maximum connections (default: 10)
 * @property idle - Idle timeout in ms (default: 30000)
 * @property acquire - Max wait for connection in ms (default: 60000)
 */
interface PoolConfig {
  max?: number;
  idle?: number;
  acquire?: number;
}
```

### 2. File-Level Documentation

```typescript
// src/services/payment.ts
/**
 * Payment processing module.
 * 
 * Handles Stripe integration for subscription billing.
 * 
 * Key flows:
 * - checkout.create → payment.process → subscription.activate
 * - invoice.created → payment.attempt → (success | failure)
 * 
 * @module payment
 */
```

### 3. README Structure

```markdown
# Project Name

One-line description.

## Quick Start

Minimal steps to get running.

## Installation

`npm install` / `pip install` / `cargo add`

## Usage

Core API examples.

## Configuration

Environment variables, config files.

## Development

Setup for contributors.

## Architecture

High-level system design (optional, link to docs/).
```

## Documentation Checklist

### For Functions/Methods
- [ ] Purpose clearly stated
- [ ] Parameters documented
- [ ] Return value documented
- [ ] Error cases documented
- [ ] Edge cases noted

### For Modules/Files
- [ ] Module purpose stated
- [ ] Key exports listed
- [ ] Dependencies noted
- [ ] Usage examples provided

### For Projects
- [ ] README has quick start
- [ ] Installation steps verified
- [ ] API reference exists (if public API)
- [ ] Architecture documented (if complex)

## Anti-Patterns to Avoid

### Don't Document the Obvious
```typescript
// Bad: comments that restate code
// Increment counter by 1
counter++;

// Good: explain WHY, not WHAT
// Reset counter at midnight (UTC) per billing policy
counter = getDailyResetValue();
```

### Don't Let Docs Drift
```typescript
// Bad: docs say 3 params, function now takes 5
/**
 * @param a - first
 * @param b - second
 * @param c - third
 */
function process(a, b, c, d, e) { ... }

// Fix: update docs when signature changes
```

## Sync Strategy

1. **Write code first, docs second** - but always in same PR
2. **Review docs in PRs** - docs drift is a bug
3. **Automate what you can** - typedoc, sphinx, rustdoc
4. **Test documentation examples** - they should run
