---
name: everything-claude-code
description: "Use for development conventions, commit patterns, and project structure guidance. Trigger on 'ECC', 'conventions', 'coding standards', 'project structure', 'commit format'."
origin: affaan-m/everything-claude-code
---

# Everything Claude Code Conventions

Development conventions and patterns for professional software projects.

## When to Use

- Establishing project conventions for a new codebase
- Following consistent commit message formats
- Understanding project structure and architecture
- Writing tests that match project conventions
- Code review for convention compliance

## Commit Conventions (Conventional Commits)

```
<type>(<scope>): <description>

[optional body]

[optional footer]
```

### Types
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation only
- `style`: Formatting, no code change
- `refactor`: Code change that neither fixes nor adds
- `perf`: Performance improvement
- `test`: Adding/updating tests
- `build`: Build system or dependencies
- `ci`: CI configuration
- `chore`: Other maintenance

### Examples
```
feat(auth): add OAuth2 login with Google
fix(api): handle null response from /users endpoint
docs(readme): update installation instructions
refactor(db): extract query builder to separate module
perf(search): add index for email lookups
test(user): add integration tests for user creation
```

### Guidelines
- Average message length: ~65 characters
- Keep first line concise and descriptive
- Use imperative mood ("Add feature" not "Added feature")
- Scope is optional but recommended

## Code Style

### Naming Conventions
| Element | Convention |
|---------|------------|
| Files | camelCase (JS/TS), snake_case (Python/Rust) |
| Functions | camelCase (JS/TS), snake_case (Python/Rust) |
| Classes | PascalCase |
| Constants | SCREAMING_SNAKE_CASE |
| Types/Interfaces | PascalCase |

### Import Organization
1. External libraries (react, express, etc.)
2. Internal modules (relative imports)
3. Types/interfaces

### Export Style
- Prefer named exports over default exports
- Use barrel files (index.ts) for clean imports

## Testing Patterns

### File Pattern
- `*.test.js` or `*.test.ts`
- `*.spec.js` or `*.spec.ts`
- `__tests__/` directory for unit tests
- `e2e/` directory for end-to-end tests

### Test Structure
```typescript
describe('FeatureName', () => {
  describe('methodName', () => {
    it('should do expected behavior', () => {
      // Arrange
      const input = createMockInput();
      
      // Act
      const result = methodUnderTest(input);
      
      // Assert
      expect(result).toBe(expected);
    });
  });
});
```

### Coverage
- Aim for 80%+ coverage
- Critical paths require tests
- Edge cases must be covered

## Project Structure

```
project/
├── src/
│   ├── components/      # UI components
│   ├── services/        # Business logic
│   ├── utils/           # Helper functions
│   ├── types/           # TypeScript types
│   └── index.ts         # Entry point
├── tests/
│   ├── unit/            # Unit tests
│   ├── integration/     # Integration tests
│   └── e2e/             # End-to-end tests
├── docs/                # Documentation
├── scripts/             # Build/utility scripts
└── config files         # tsconfig, eslint, etc.
```

## Error Handling

```typescript
// Use typed errors
class AppError extends Error {
  constructor(
    message: string,
    public code: string,
    public statusCode: number = 500
  ) {
    super(message);
  }
}

// Specific error types
class NotFoundError extends AppError {
  constructor(resource: string) {
    super(`${resource} not found`, 'NOT_FOUND', 404);
  }
}

// Always handle errors at boundaries
try {
  const result = await riskyOperation();
  return result;
} catch (error) {
  if (error instanceof AppError) {
    throw error; // re-throw known errors
  }
  throw new AppError('Operation failed', 'UNKNOWN', 500);
}
```

## Best Practices

### Do
- Use conventional commit format
- Follow naming conventions consistently
- Write tests for new features
- Document public APIs
- Handle errors explicitly

### Don't
- Write vague commit messages
- Skip tests for "simple" changes
- Use `any` type in TypeScript
- Leave TODO comments without context
- Commit generated files

## Integration with Other Skills

| Pair With | For |
|-----------|-----|
| `git-discipline` | Commit format enforcement |
| `test-strategy` | Test writing patterns |
| `code-review` | Convention compliance checks |
