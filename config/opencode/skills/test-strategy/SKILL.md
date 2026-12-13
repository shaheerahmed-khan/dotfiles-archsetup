---
name: test-strategy
description: "Use for writing, improving, or analyzing tests. Trigger on 'write tests', 'add coverage', 'test this', 'test strategy', 'missing tests'."
---

# Test Strategy Skill

Write effective tests with clear structure and purpose.

## Test Pyramid

```
       /  E2E  \        (few, slow, high confidence)
      / Integration \   (moderate, test boundaries)
     /    Unit Tests    \  (many, fast, focused)
```

## Unit Test Structure (AAA)

```typescript
describe('UserService', () => {
  describe('createUser', () => {
    it('should create user with valid data', () => {
      // Arrange
      const input = { email: 'test@example.com', name: 'Test' };
      
      // Act
      const result = await createUser(input);
      
      // Assert
      expect(result).toMatchObject(input);
      expect(result.id).toBeDefined();
    });

    it('should reject invalid email', async () => {
      // Arrange
      const input = { email: 'invalid', name: 'Test' };
      
      // Act & Assert
      await expect(createUser(input)).rejects.toThrow('Invalid email');
    });
  });
});
```

## Test Patterns

### Stub/Mock Strategy
```typescript
// Prefer: dependency injection over monkey-patching
class UserService(private db: Database) {}
const mockDb = { insert: vi.fn() };
const service = new UserService(mockDb);

// Avoid: global mocks that leak between tests
```

### Test Data Builders
```typescript
function buildUser(overrides?: Partial<User>): User {
  return {
    id: 'test-id-123',
    email: 'test@example.com',
    name: 'Test User',
    createdAt: new Date(),
    ...overrides,
  };
}

// Usage
const user = buildUser({ email: 'custom@test.com' });
```

### Async Testing
```typescript
// Always await or return promises
it('should fetch data', async () => {
  const result = await fetchData();
  expect(result).toBeDefined();
});

// Test rejections
it('should handle errors', async () => {
  await expect(fetchData()).rejects.toThrow();
});
```

## Coverage Strategy

| Type | Target | Focus |
|------|--------|-------|
| Statements | > 80% | Critical paths |
| Branches | > 75% | Edge cases |
| Functions | > 90% | Public API |
| Lines | > 80% | Business logic |

### What NOT to test
- Framework boilerplate
- Simple getters/setters
- Third-party library internals
- Type-only code

## Test File Organization

```
src/
  services/
    user.service.ts
    user.service.test.ts      # Co-located unit tests
  __tests__/
    integration/
      user-api.test.ts         # Integration tests
  e2e/
    user-flow.test.ts          # End-to-end tests
```

## Checklist

- [ ] Test name describes behavior, not implementation
- [ ] Each test tests ONE thing
- [ ] Tests are independent (no shared state)
- [ ] Arrange/Act/Assert structure
- [ ] Edge cases covered (null, empty, boundary)
- [ ] Error paths tested
- [ ] No test interdependencies
