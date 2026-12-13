---
name: db-schema
description: "Use for database schema design, migrations, or query optimization. Trigger on 'database', 'schema', 'migration', 'SQL', 'index', 'query optimization', 'normalization'."
---

# Database Schema Skill

Schema design, migrations, and query optimization.

## Schema Design Principles

### Normalization (3NF)
```
1NF: Each cell has single value
2NF: No partial dependencies (all non-key depends on whole key)
3NF: No transitive dependencies (non-key depends only on key)

Users table:
  id (PK)
  email (unique)
  name
  created_at

Orders table:
  id (PK)
  user_id (FK → Users.id)
  total
  created_at

OrderItems table:
  id (PK)
  order_id (FK → Orders.id)
  product_id (FK → Products.id)
  quantity
  price_at_time
```

### When to Denormalize
- Read-heavy tables (analytics, reporting)
- Performance-critical queries
- Data that changes together (full_name = first + last)
- Caching computed values (order_count on users)

## Naming Conventions

```sql
-- Tables: plural, snake_case
users
order_items
user_profiles

-- Columns: snake_case
created_at
updated_at
first_name

-- Primary keys: id (always)
id SERIAL PRIMARY KEY

-- Foreign keys: table_singular_id
user_id REFERENCES users(id)
order_id REFERENCES orders(id)

-- Indexes: idx_table_column
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_orders_user_id ON orders(user_id);

-- Unique constraints: uq_table_column
ALTER TABLE users ADD CONSTRAINT uq_users_email UNIQUE(email);
```

## Common Patterns

### Soft Deletes
```sql
ALTER TABLE users ADD COLUMN deleted_at TIMESTAMP NULL;
CREATE INDEX idx_users_deleted_at ON users(deleted_at);

-- Query active users
SELECT * FROM users WHERE deleted_at IS NULL;

-- Soft delete
UPDATE users SET deleted_at = NOW() WHERE id = 123;
```

### Audit Trail
```sql
CREATE TABLE audit_log (
    id BIGSERIAL PRIMARY KEY,
    table_name VARCHAR(100) NOT NULL,
    record_id BIGINT NOT NULL,
    action VARCHAR(10) NOT NULL, -- INSERT, UPDATE, DELETE
    old_data JSONB,
    new_data JSONB,
    changed_by BIGINT REFERENCES users(id),
    changed_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_audit_log_table_record 
ON audit_log(table_name, record_id);
```

### Polymorphic Associations
```sql
-- Using type + id (simpler, less strict)
comments
  id
  commentable_type  -- 'post' or 'video'
  commentable_id    -- post.id or video.id
  content

-- Using foreign keys (stricter)
comments
  id
  post_id NULL
  video_id NULL
  content
  CHECK ((post_id IS NOT NULL) != (video_id IS NOT NULL))
```

## Indexing Strategy

```sql
-- B-tree (default, most common)
CREATE INDEX idx_users_email ON users(email);

-- Partial index (index only subset of rows)
CREATE INDEX idx_active_users ON users(email) 
WHERE deleted_at IS NULL;

-- Composite index (order matters!)
CREATE INDEX idx_orders_user_status ON orders(user_id, status);
-- Good for: WHERE user_id = ? AND status = ?
-- Also good for: WHERE user_id = ?

-- GIN for JSON/arrays
CREATE INDEX idx_users_metadata ON users USING GIN(metadata);

-- Covering index (includes extra columns)
CREATE INDEX idx_users_email_name ON users(email) INCLUDE (name);
```

### Index Rules
```sql
-- Good candidates for indexing:
-- WHERE clauses
-- JOIN columns
-- ORDER BY columns
-- Columns with high cardinality

-- Bad candidates:
-- Small tables (< 1000 rows)
-- Low cardinality columns (boolean, status)
-- Columns that change frequently
```

## Migrations

### Forward-Only Pattern
```sql
-- 20260807_120000_create_users.sql
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    email VARCHAR(255) NOT NULL,
    name VARCHAR(100) NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE UNIQUE INDEX idx_users_email ON users(email);
```

### Migration Safety
```sql
-- Always: add column as nullable first
ALTER TABLE users ADD COLUMN bio TEXT NULL;

-- Backfill data
UPDATE users SET bio = '' WHERE bio IS NULL;

-- Then add constraint (if needed)
ALTER TABLE users ALTER COLUMN bio SET NOT NULL;

-- Never: add NOT NULL column without default
-- This fails if rows exist!
```

## Query Optimization

```sql
-- Use EXPLAIN ANALYZE
EXPLAIN ANALYZE
SELECT u.name, COUNT(o.id) as order_count
FROM users u
LEFT JOIN orders o ON o.user_id = u.id
WHERE u.created_at > '2026-01-01'
GROUP BY u.id
ORDER BY order_count DESC
LIMIT 10;

-- Common fixes:
-- 1. Add index on users.created_at
-- 2. Add index on orders.user_id
-- 3. Use covering index if SELECT is small
```

## Anti-Patterns

```sql
-- Bad: SELECT *
SELECT * FROM users;  -- fetches unnecessary columns

-- Good: select only what you need
SELECT id, name, email FROM users;

-- Bad: N+1 queries
-- Query 1: SELECT * FROM users
-- Query 2: SELECT * FROM orders WHERE user_id = 1
-- Query 3: SELECT * FROM orders WHERE user_id = 2...

-- Good: JOIN or IN
SELECT u.*, o.*
FROM users u
LEFT JOIN orders o ON o.user_id = u.id;

-- Bad: functions on indexed columns
WHERE YEAR(created_at) = 2026  -- can't use index

-- Good: range query
WHERE created_at >= '2026-01-01' 
  AND created_at < '2027-01-01';
```
