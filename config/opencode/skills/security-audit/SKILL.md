---
name: security-audit
description: "Use for security review of code, dependencies, or infrastructure. Trigger on 'security check', 'audit', 'vulnerabilities', 'security review', 'is this secure'. OWASP, dependency and secret scanning."
---

# Security Audit Skill

Systematic security review for code and dependencies.

## OWASP Top 10 Checklist

### A01: Broken Access Control
```typescript
// Check: authorization on every endpoint
app.delete('/users/:id', async (req, res) => {
  // BAD: no auth check
  await deleteUser(req.params.id);
  
  // GOOD: verify ownership or admin
  if (req.user.id !== req.params.id && !req.user.isAdmin) {
    return res.status(403).json({ error: 'Forbidden' });
  }
  await deleteUser(req.params.id);
});
```

### A02: Cryptographic Failures
- [ ] Never store passwords in plaintext
- [ ] Use bcrypt/argon2 for password hashing
- [ ] Use TLS everywhere (no HTTP)
- [ ] Don't commit API keys/secrets
- [ ] Use env vars for secrets

### A03: Injection
```typescript
// BAD: SQL injection
const query = `SELECT * FROM users WHERE id = '${userId}'`;

// GOOD: Parameterized query
const query = 'SELECT * FROM users WHERE id = $1';
const result = await db.query(query, [userId]);
```

### A04: Insecure Design
- [ ] Validate input at boundaries
- [ ] Apply principle of least privilege
- [ ] Implement rate limiting
- [ ] Add request size limits

### A05: Security Misconfiguration
- [ ] Disable debug mode in production
- [ ] Remove default credentials
- [ ] Update default error pages
- [ ] Disable unnecessary features

### A06: Vulnerable Components
```bash
# Check for known vulnerabilities
npm audit
pip audit
cargo audit
dotnet list package --vulnerable
```

### A07: Auth Failures
```typescript
// Implement:
// - Rate limiting on login attempts
// - Account lockout after N failures
// - Secure session management
// - Multi-factor authentication (optional)
```

### A08: Data Integrity Failures
- [ ] Verify file uploads (type, size, content)
- [ ] Validate serialized data
- [ ] Use signed URLs for sensitive operations

### A09: Logging Failures
```typescript
// Log security events (but NOT sensitive data)
logger.info('Login attempt', {
  userId,
  ip: req.ip,
  success: false,
  timestamp: Date.now(),
  // NEVER log: passwords, tokens, PII
});
```

### A10: SSRF
```typescript
// BAD: user-controlled URL
const response = await fetch(req.body.url);

// GOOD: validate URL against allowlist
const allowed = ['https://api.trusted.com'];
if (!allowed.some(u => req.body.url.startsWith(u))) {
  throw new Error('URL not allowed');
}
```

## Secrets Detection

Scan for exposed secrets:
```
Patterns to search:
- API keys: /api[_-]?key/i
- Secrets: /secret/i
- Passwords: /password/i
- Tokens: /token/i, /bearer/i
- Private keys: BEGIN.*PRIVATE KEY
```

## Dependency Audit

```bash
# Node.js
npm audit --production
npx better-npm-audit audit

# Python
pip-audit
safety check

# Rust
cargo audit

# .NET
dotnet list package --vulnerable
```

## Security Review Checklist

- [ ] Input validation on all endpoints
- [ ] Output encoding to prevent XSS
- [ ] Parameterized queries (no string concat)
- [ ] Proper authentication on all routes
- [ ] Authorization checks (not just auth)
- [ ] Secrets not in code or version control
- [ ] HTTPS enforced
- [ ] Security headers set
- [ ] Rate limiting enabled
- [ ] Error messages don't leak info
- [ ] Logs don't contain sensitive data
- [ ] Dependencies are up to date
