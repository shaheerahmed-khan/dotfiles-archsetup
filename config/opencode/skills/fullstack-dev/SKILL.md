---
name: fullstack-dev
description: "Use for full-stack web development tasks. Trigger on 'fullstack', 'full stack', 'React', 'Node.js', 'Express', 'MongoDB', 'PostgreSQL', 'REST API', 'web app', 'frontend backend'. Vite, Tailwind."
---

# Fullstack Development

End-to-end web application development across frontend, backend, and database layers.

## Tech Stack

```
Frontend:  React 18+ / Vite / Tailwind CSS / Axios / React Router
Backend:   Node.js / Express / Hono / Fastify
Database:  PostgreSQL / MongoDB / SQLite / Prisma / Drizzle
Auth:      JWT / bcrypt / session cookies / OAuth2
Deploy:    Vercel / Render / Cloudflare Pages / Docker
```

## Project Structure

```
project/
├── client/              # React frontend
│   ├── src/
│   │   ├── components/  # Reusable UI components
│   │   ├── pages/       # Route-level components
│   │   ├── hooks/       # Custom React hooks
│   │   ├── lib/         # API client, utilities
│   │   └── App.tsx
│   ├── package.json
│   └── vite.config.ts
├── server/              # Node.js backend
│   ├── src/
│   │   ├── routes/      # API route handlers
│   │   ├── middleware/   # Auth, validation, error handling
│   │   ├── models/      # Database models/schemas
│   │   ├── services/    # Business logic
│   │   └── index.ts
│   ├── package.json
│   └── tsconfig.json
├── shared/              # Shared types/constants
└── docker-compose.yml
```

## Backend Patterns

### Express API Boilerplate
```typescript
import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { rateLimit } from 'express-rate-limit';

const app = express();

app.use(helmet());
app.use(cors({ origin: process.env.CLIENT_URL }));
app.use(express.json({ limit: '10kb' }));
app.use(rateLimit({ windowMs: 15 * 60 * 1000, max: 100 }));

// Routes
app.use('/api/users', userRoutes);
app.use('/api/posts', postRoutes);

// Global error handler
app.use((err, req, res, next) => {
  const status = err.statusCode || 500;
  res.status(status).json({
    error: { code: err.code || 'INTERNAL_ERROR', message: err.message }
  });
});
```

### Database Schema (Prisma)
```prisma
model User {
  id        String   @id @default(cuid())
  email     String   @unique
  name      String?
  posts     Post[]
  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt
}

model Post {
  id        String   @id @default(cuid())
  title     String
  content   String?
  author    User     @relation(fields: [authorId], references: [id])
  authorId  String
  createdAt DateTime @default(now())
}
```

## Frontend Patterns

### React Component Architecture
```typescript
// Atomic design: atoms → molecules → organisms → templates → pages
// Props interface always defined
interface UserCardProps {
  user: User;
  onSelect: (id: string) => void;
}

export function UserCard({ user, onSelect }: UserCardProps) {
  return (
    <Card onClick={() => onSelect(user.id)}>
      <Avatar src={user.image} alt={user.name} />
      <Text>{user.name}</Text>
    </Card>
  );
}
```

### Custom Hook Pattern
```typescript
function useFetch<T>(url: string) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<Error | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const controller = new AbortController();
    fetch(url, { signal: controller.signal })
      .then(res => res.json())
      .then(setData)
      .catch(setError)
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [url]);

  return { data, error, loading };
}
```

## Auth Flow

```
1. Register: POST /api/auth/register (email, password → bcrypt hash)
2. Login:    POST /api/auth/login (credentials → JWT access + refresh tokens)
3. Protected: Authorization: Bearer <token> header
4. Refresh:  POST /api/auth/refresh (refresh token → new access token)
5. Logout:   DELETE /api/auth/session (invalidate refresh token)
```

## Free Resources

- **Frontend**: React docs, Tailwind CSS docs, shadcn/ui components
- **Backend**: Express docs, Hono docs, Prisma docs
- **Learning**: Full Stack Open (fullstackopen.com), The Odin Project
- **Practice**: Frontend Mentor, TodoMVC
- **Deploy**: Vercel (free tier), Render (free tier), Supabase (free PostgreSQL)

## Integration Points

| Pair With | For |
|-----------|-----|
| `api-design` | REST API conventions |
| `ts-best-practices` | TypeScript safety |
| `test-strategy` | API + component tests |
| `security-audit` | Auth, OWASP checks |
| `db-schema` | Database design |
