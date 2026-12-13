---
name: api-design
description: "Use for designing or reviewing REST/GraphQL APIs. Trigger on 'API design', 'REST API', 'endpoint', 'route design', 'OpenAPI', 'versioning', 'pagination'."
---

# API Design Skill

RESTful API design conventions and documentation.

## REST Conventions

### HTTP Methods
| Method | Purpose | Idempotent | Safe |
|--------|---------|------------|------|
| GET | Read resource | Yes | Yes |
| POST | Create resource | No | No |
| PUT | Full replace | Yes | No |
| PATCH | Partial update | No | No |
| DELETE | Remove resource | Yes | No |

### Status Codes
```
2xx Success
├── 200 OK
├── 201 Created
├── 202 Accepted (async)
└── 204 No Content (DELETE)

3xx Redirection
├── 301 Moved Permanently
└── 304 Not Modified (caching)

4xx Client Error
├── 400 Bad Request (validation)
├── 401 Unauthorized (auth required)
├── 403 Forbidden (insufficient permissions)
├── 404 Not Found
├── 409 Conflict (duplicate)
├── 422 Unprocessable Entity
└── 429 Too Many Requests (rate limit)

5xx Server Error
├── 500 Internal Server Error
├── 502 Bad Gateway
├── 503 Service Unavailable
└── 504 Gateway Timeout
```

## Resource Naming

```
# Plural nouns
GET    /api/users          # list
GET    /api/users/:id      # single
POST   /api/users          # create
PUT    /api/users/:id      # update
DELETE /api/users/:id      # delete

# Nested resources (shallow nesting)
GET    /api/users/:id/posts           # user's posts
GET    /api/posts/:id/comments        # post's comments

# Actions (when CRUD doesn't fit)
POST   /api/users/:id/activate        # action on resource
POST   /api/orders/:id/cancel         # action on resource
```

## Query Parameters

```
# Filtering
GET /api/users?status=active&role=admin

# Sorting
GET /api/users?sort=-created_at,name
# - prefix = descending

# Pagination (offset-based)
GET /api/users?offset=20&limit=10

# Pagination (cursor-based, preferred)
GET /api/users?cursor=abc123&limit=10

# Sparse fields
GET /api/users?fields=id,name,email

# Search
GET /api/users?q=john
```

## Response Envelope

```json
// Success
{
  "data": { ... },
  "meta": {
    "requestId": "req_abc123",
    "timestamp": "2026-08-07T12:00:00Z"
  }
}

// List with pagination
{
  "data": [...],
  "meta": {
    "total": 150,
    "offset": 0,
    "limit": 20,
    "hasMore": true
  }
}

// Error
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Invalid input",
    "details": [
      {
        "field": "email",
        "message": "Must be a valid email address"
      }
    ]
  },
  "meta": {
    "requestId": "req_abc123"
  }
}
```

## Versioning

```
# URL versioning (recommended)
GET /api/v1/users
GET /api/v2/users

# Header versioning
GET /api/users
Accept: application/vnd.myapi.v2+json
```

## Authentication

```
# Bearer token (preferred)
Authorization: Bearer <token>

# API key (for server-to-server)
X-API-Key: <key>

# OAuth2 flow
POST /oauth/token
Content-Type: application/x-www-form-urlencoded

grant_type=authorization_code
&code=abc123
&redirect_uri=https://app.example.com/callback
```

## Rate Limiting

```http
HTTP/1.1 200 OK
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 95
X-RateLimit-Reset: 1691234567
Retry-After: 60  # only on 429
```

## OpenAPI Documentation

```yaml
paths:
  /users:
    get:
      summary: List users
      tags: [Users]
      parameters:
        - name: status
          in: query
          schema:
            type: string
            enum: [active, inactive]
      responses:
        '200':
          description: User list
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/UserList'
        '401':
          $ref: '#/components/responses/Unauthorized'
```

## Anti-Patterns

```http
# Bad: verb-based endpoints
GET /api/getUsers
POST /api/createUser
POST /api/deleteUser/123

# Good: resource-based
GET /api/users
POST /api/users
DELETE /api/users/123

# Bad: exposing internal IDs
GET /api/users/uuid-1234-5678  # database UUID

# Good: use slugs or public IDs
GET /api/users/john-doe

# Bad: missing rate limiting
# Unlimited requests possible

# Good: rate limit headers
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 50
```
