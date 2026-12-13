---
name: git-discipline
description: "Use for Git workflow, commit messages, branching, or PR process. Trigger on 'git', 'commit', 'branch', 'PR', 'merge', 'rebase', 'conventional commit', 'git bisect'."
---

# Git Discipline

Clean git history and workflow conventions.

## Conventional Commits

```
<type>(<scope>): <description>

[optional body]

[optional footer(s)]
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
- `revert`: Reverts a previous commit

### Examples
```
feat(auth): add OAuth2 login with Google
fix(api): handle null response from /users endpoint
docs(readme): update installation instructions
refactor(db): extract query builder to separate module
perf(search): add index for email lookups
test(user): add integration tests for user creation
```

### Breaking Changes
```
feat(api)!: change response format for /users

BREAKING CHANGE: response now wraps data in { data, meta } envelope
```

## Branch Naming

```
feat/PROJ-123-add-oauth-login
fix/PROJ-456-null-pointer-crash
docs/update-readme
release/v1.2.0
```

## Commit Best Practices

```bash
# Stage specific files (not git add .)
git add src/auth.ts src/types.ts

# Write meaningful messages
git commit -m "feat(auth): add OAuth2 login with Google

- Implement Google OAuth2 flow
- Add user session management
- Store refresh tokens securely

Closes #123"

# Amend last commit (before pushing)
git commit --amend -m "fix: correct typo in README"

# Interactive rebase to clean history
git rebase -i HEAD~3
```

## Useful Git Commands

```bash
# View commit history with graph
git log --oneline --graph --all

# Find when a bug was introduced
git bisect start
git bisect bad          # current commit is bad
git bisect good v1.0.0  # this tag was good
# git bisect will checkout commits to test

# View changes without committing
git diff --cached

# Stash with name
git stash push -m "work in progress on feature X"

# View file at specific commit
git show HEAD~3:src/auth.ts

# Find commits that touched a file
git log --oneline -- src/auth.ts

# Cherry-pick specific commits
git cherry-pick abc123
```

## Branching Strategy

### Git Flow (for releases)
```
main ─────────────────────────────────
  │                                   │
  ├── develop ────────────────────────│── merge
  │   │                               │
  │   ├── feature/auth ───────────────│── merge
  │   │                               │
  │   ├── feature/search ─────────────│── merge
  │                                   │
  └── release/v1.0 ──────────────────│── tag
```

### GitHub Flow (simpler)
```
main ─────────────────────────────────
  │                                   │
  ├── feature/auth ───── PR ──────────│── merge
  │                                   │
  └── feature/search ── PR ───────────│── merge
```

## PR Process

```bash
# Create feature branch
git checkout -b feat/my-feature

# Make changes, commit
git add .
git commit -m "feat: add new feature"

# Push and create PR
git push -u origin feat/my-feature

# After review, squash and merge
git rebase -i main
# squash commits
git push --force-with-lease
```

## Anti-Patterns

```bash
# Bad: vague messages
git commit -m "fix stuff"
git commit -m "WIP"

# Good: specific, scoped
git commit -m "fix(auth): handle expired refresh tokens"

# Bad: force pushing to shared branches
git push --force origin main  # DANGER!

# Good: force with lease (checks for upstream changes)
git push --force-with-lease origin main

# Bad: committing generated files
git add dist/  # usually should be in .gitignore

# Good: .gitignore for generated files
echo "dist/" >> .gitignore
```

## Git Aliases (Recommended)

```bash
# Add to ~/.gitconfig
[alias]
    co = checkout
    br = branch
    ci = commit
    st = status
    lg = log --oneline --graph --all
    last = log -1 HEAD
    unstage = reset HEAD --
    amend = commit --amend --no-edit
```
