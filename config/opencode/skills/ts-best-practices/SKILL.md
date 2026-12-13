---
name: ts-best-practices
description: "Use for TypeScript/JavaScript code review, refactoring, or best practices. Trigger on 'TypeScript', 'TS', 'JavaScript', 'JS', 'type safety', 'strict mode'."
---

# TypeScript Best Practices

TypeScript and JavaScript idioms for safe, maintainable code.

## Strict Mode Configuration

```json
// tsconfig.json - always use strict
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "noImplicitReturns": true,
    "noFallthroughCasesInSwitch": true,
    "exactOptionalPropertyTypes": true
  }
}
```

## Type Safety Patterns

### Prefer Type Narrowing Over Type Assertions
```typescript
// Bad: unsafe assertion
const value = data as User;

// Bad: non-null assertion
const name = user!.name;

// Good: type narrowing
function processUser(data: unknown): User {
  if (typeof data !== 'object' || data === null) {
    throw new Error('Invalid user data');
  }
  // ... validate shape
  return data as User;
}
```

### Use Zod for Runtime Validation
```typescript
import { z } from 'zod';

const UserSchema = z.object({
  id: z.string().uuid(),
  email: z.string().email(),
  name: z.string().min(1).max(100),
  role: z.enum(['admin', 'user', 'guest']),
});

type User = z.infer<typeof UserSchema>;

// Validate at boundaries
const user = UserSchema.parse(unknownData);
```

### Discriminated Unions for State
```typescript
type AsyncState<T> =
  | { status: 'idle' }
  | { status: 'loading' }
  | { status: 'success'; data: T }
  | { status: 'error'; error: Error };

function render(state: AsyncState<User>) {
  switch (state.status) {
    case 'idle': return <Placeholder />;
    case 'loading': return <Spinner />;
    case 'success': return <UserCard user={state.data} />;
    case 'error': return <ErrorMessage error={state.error} />;
  }
}
```

## Avoid `any`

```typescript
// Bad: defeats TypeScript
function process(data: any): any { ... }

// Good: use unknown and narrow
function process(data: unknown): string {
  if (typeof data === 'string') return data.toUpperCase();
  if (typeof data === 'number') return data.toString();
  throw new Error('Unexpected type');
}
```

## Utility Types

```typescript
// Pick only what you need
type UserPreview = Pick<User, 'id' | 'name' | 'email'>;

// Make optional
type UpdateUser = Partial<User>;

// Make required
type StrictUser = Required<User>;

// Omit sensitive fields
type SafeUser = Omit<User, 'passwordHash' | 'internalNotes'>;

// Record for maps
type UserMap = Record<string, User>;
```

## Async Patterns

```typescript
// Always handle errors
async function fetchData(url: string): Promise<Data> {
  try {
    const res = await fetch(url);
    if (!res.ok) throw new HttpError(res.status);
    return await res.json();
  } catch (error) {
    logger.error('Fetch failed', { url, error });
    throw;
  }
}

// Parallel independent operations
const [users, posts] = await Promise.all([
  fetchUsers(),
  fetchPosts(),
]);

// Sequential dependent operations
const user = await fetchUser(id);
const posts = await fetchUserPosts(user.id);
```

## Module Patterns

```typescript
// Prefer named exports
export function createUser() { ... }
export function deleteUser() { ... }

// Avoid default exports (harder to rename, less explicit)
export default createUser; // avoid

// Re-export from index for clean imports
// index.ts
export { createUser, deleteUser } from './user';
```

## Anti-Patterns to Avoid

```typescript
// Bad: enum (use const objects instead)
enum Status { Active, Inactive } // generates runtime code

// Good: const object
const Status = { Active: 'active', Inactive: 'inactive' } as const;
type Status = typeof Status[keyof typeof Status];

// Bad: string concatenation for paths
const path = '/api/' + version + '/users';

// Good: template literals
const path = `/api/${version}/users`;

// Bad: null/undefined confusion
const value = data ?? undefined; // pointless

// Good: consistent null handling
const value = data?.nested ?? defaultValue;
```
