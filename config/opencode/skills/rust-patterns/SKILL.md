---
name: rust-patterns
description: "Use for Rust code review, refactoring, or best practices. Trigger on 'Rust', 'cargo', 'ownership', 'borrowing', 'lifetime', 'clippy'."
---

# Rust Patterns

Idiomatic Rust for safe, performant code.

## Error Handling

### Use Thiserror for Libraries
```rust
use thiserror::Error;

#[derive(Debug, Error)]
pub enum AppError {
    #[error("User not found: {0}")]
    UserNotFound(String),
    
    #[error("Database error: {0}")]
    Database(#[from] sqlx::Error),
    
    #[error("Validation failed: {field} - {message}")]
    Validation { field: String, message: String },
}

// Result alias for convenience
pub type AppResult<T> = Result<T, AppError>;
```

### Use Anyhow for Applications
```rust
use anyhow::{Context, Result, bail};

fn process_file(path: &Path) -> Result<String> {
    let content = std::fs::read_to_string(path)
        .context(format!("Failed to read {}", path.display()))?;
    
    if content.is_empty() {
        bail!("File is empty: {}", path.display());
    }
    
    Ok(content)
}
```

### Error Handling Anti-Patterns
```rust
// Bad: unwrap() in production code
let value = config.get("key").unwrap();

// Good: proper error handling
let value = config.get("key")
    .context("Missing config key")?;

// Bad: String errors
fn parse(input: &str) -> Result<Data, String> {
    Err(format!("Invalid: {}", input))
}

// Good: typed errors
#[derive(Debug, thiserror::Error)]
enum ParseError {
    #[error("Invalid format")]
    Format,
    #[error("Missing field: {0}")]
    MissingField(String),
}
```

## Ownership & Borrowing

```rust
// Prefer borrowing over cloning
fn process_users(users: &[User]) -> Vec<String> {  // &[] not owned
    users.iter().map(|u| u.name.clone()).collect()
}

// Use references in struct fields when possible
struct UserView<'a> {
    name: &'a str,  // borrows, doesn't own
    email: &'a str,
}

// Clone only when necessary
let user_copy = user.clone();  // explicit, intentional
```

## Pattern Matching

```rust
// Exhaustive matching
match status {
    Status::Active => { /* ... */ }
    Status::Inactive => { /* ... */ }
    Status::Banned { reason } => { /* ... */ }
    // compiler warns if you miss a variant
}

// if-let for single patterns
if let Some(user) = maybe_user {
    process(user);
}

// while-let for loops
while let Some(chunk) = reader.next().await? {
    process_chunk(chunk);
}
```

## Option/Result Combinators

```rust
// Chain operations with map/and_then
let email = user
    .profile
    .map(|p| p.contact)
    .flatten()
    .and_then(|c| c.email)
    .unwrap_or_default();

// Collect into Result<Vec<T>, E>
let results: Result<Vec<_>, _> = items
    .iter()
    .map(|item| process(item))
    .collect();

// Inspect for debugging
let value = some_operation()
    .inspect(|v| println!("Got: {v:?}"))
    .context("Operation failed")?;
```

## Performance Patterns

```rust
// Use iterators over loops (optimized by compiler)
let sum: i32 = numbers.iter().filter(|&&n| n > 0).sum();

// Pre-allocate with capacity
let mut vec = Vec::with_capacity(items.len());
for item in items {
    vec.push(process(item));
}

// UseCow for potentially cloned strings
use std::borrow::Cow;

fn get_display_name(name: &str, nickname: Option<&str>) -> Cow<'_, str> {
    match nickname {
        Some(n) => Cow::Owned(format!("{name} ({n})")),
        None => Cow::Borrowed(name),
    }
}
```

## Clippy Configuration

```toml
# clippy.toml
msrv = "1.75"
avoid-breaking-exported-api = true
```

```rust
// Allow specific lints when intentional
#[allow(clippy::module_in_response)]
pub mod handlers { ... }
```

## Anti-Patterns

```rust
// Bad: unnecessary clone
let data = config.clone();  // if only reading

// Good: borrow
let data = &config;

// Bad: string concat in loops
let mut result = String::new();
for item in &items {
    result.push_str(&item.name);
}

// Good: use join
let result: String = items.iter().map(|i| &i.name).join(", ");

// Bad: Box<dyn Error> everywhere
fn process() -> Result<(), Box<dyn Error>> { ... }

// Good: typed errors
fn process() -> Result<(), AppError> { ... }
```
