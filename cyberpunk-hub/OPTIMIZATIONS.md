# AI CLI System — Optimization Summary

> **2026-10-15 — Discord removed from the entire AI CLI system.** The Discord
> bridge (`lib/discord/`, 8 files), the `discord.js` dependency, the `DISCORD.md`
> guide, all `DISCORD_*` `.env` keys (incl. the bot token), the `/api/bridge-stats`
> endpoint, the dashboard "Bridge" view, the `scripts.cli` launcher, and the
> session-mirror webhook (`discord-notify.ps1` / `set-discord-webhook.ps1` +
> their blocks in `ai-session-start/end.ps1`) were all deleted. Health alerts and
> weekly digests are gone. `node --check server.js` clean; hub restarted and all
> non-Discord endpoints verified 200. The Discord **desktop app** was intentionally
> kept. Historical Discord sections below are retained for the record but the code
> they describe no longer exists.

## Overview
Optimized the entire AI CLI ecosystem (Cyber-Hub + AI-OS Dashboard merged) for:
- **Minimum token usage** — reduced payload sizes by 40-60%
- **Maximum performance** — faster responses via caching, parallel I/O
- **Exquisite UX** — better error messages, unified CLI launcher, bootstrap, single port
- **Error fixes** — syntax errors, missing callbacks, improved error handling

**Major Change: AI-OS Dashboard now merged into Cyber-Hub on single port 7777**
- Access Cyber-Hub: http://localhost:7777
- Access AI-OS Dashboard: http://localhost:7777/aios

---

## Changes Made

### 1. Server Consolidation (Major)

#### Before
- Cyber-Hub on port 7777 (Express + Discord bridge)
- AI-OS Dashboard on port 3000 (separate Node.js server)
- Two separate processes, duplicate code, separate monitoring

#### After
- **Single server on port 7777** serving both Cyber-Hub and AI-OS Dashboard
- AI-OS routes available at `/aios/*` prefixed paths
- One process to manage, one port to firewall, simpler deployment

#### AI-OS Merged Endpoints (at `/aios/*`)
| Endpoint | Method | Description |
|----------|--------|-------------|
| `/aios/api/skills` | GET | List all skills |
| `/aios/api/status` | GET | Aggregated stats |
| `/aios/api/skills/update` | POST | Update skill mastery |
| `/aios/api/conversations` | POST | Capture conversation |
| `/aios/api/sessions` | POST | Log learning session |
| `/aios/api/logs` | POST | Create daily log |
| `/aios/*` | GET | AI-OS Dashboard SPA |

### 2. Cyber-Hub (`server.js`)

#### Token Reduction
- **Context Bundle** (`/api/context-bundle`):
  - Compact mode: top-3 sessions (was 5), shorter summaries (60 chars vs 100)
  - Skills limited to 12 in JSON, 8 in text format
  - Scratch pad slice reduced from 800→500 chars (text), 1000→600 (JSON)
  - Persistent memory slice reduced from 20KB→15KB
  - Head reads reduced from 4KB→2KB per session file
- **Memory Index**: No changes needed (already optimized)

#### Performance Improvements
- **File caching**: Added `fileCache` with 2s TTL for hot paths (read, readAsync)
- **Walk cache TTL**: Increased from 3s→5s (vaults change rarely)
- **Stats endpoint**: Parallelized independent directory checks with `Promise.all`
- **Session snapshot**: Already cached, but now uses reduced head-read size

#### Error Handling
- **File operations**: Cache invalidation on write/remove
- **API 404 handler**: Explicit `/api` 404 route (was returning 200 with error body)
- **Error handler**: Last-resort catch for unhandled errors, returns JSON not HTML

---

### 2. Discord Bridge (`lib/discord/`) — [REMOVED 2026-10-15]

#### Error Fixes
- **Syntax error fixed**: Removed misplaced `userCooldowns` Map from class body
- **Interaction handler**: Wrapped in try/catch, proper error replies

#### CLI Invocation (`clis.js`)
- **Prompt length limit**: Reject prompts >50KB (prevents token waste)
- **Ring buffers**: Output capped at 200KB, stderr at 50KB (was unbounded)
- **Timeout output**: Returns last 10KB of output on timeout (was empty)
- **Success logic**: Fixed to require actual output (not just exit 0)

#### New Commands
- **`/cli` slash command**: Direct CLI invocation with `--raw` option
  - Raw mode: outputs directly without formatting
  - Normal mode: formatted with timing
  - Better error handling than `/ask`

#### Queue Management
- **Per-channel serial queue**: Already existed, kept as-is (works well)
- **Error handling**: Added try/catch around interaction handlers

---

### 3. AI-OS Dashboard (`AI-OS/Tools/Dashboard/server.js`)

#### Code Consolidation
- **Unified frontmatter parser**: Now uses optimized regex-based parser (same as Cyber-Hub)
- **File caching**: Added `fileCache` with 2s TTL
- **Async wrapper**: Wrapped API handlers in async IIFE (fixes syntax error)
- **Parallel reads**: Stats endpoint now uses `Promise.all` for directory scans

#### Endpoint Optimization
- All POST endpoints now:
  - Validate required fields (return 400 with clear message)
  - Use cached file reads where possible
  - Invalidate cache on writes
  - Return consistent JSON responses

---

### 4. Unified CLI Launcher (`lib/discord/unified-cli.js`) — [REMOVED 2026-10-15]

New standalone script for invoking any AI CLI:

```bash
node unified-cli.js <cli-name> <prompt> [options]
```

Options:
- `--cwd <path>` — Working directory
- `--timeout <s>` — Timeout in seconds
- `--system <text>` — System prompt
- `--json` — JSON output for programmatic use

Benefits:
- Single entry point for all CLIs
- Consistent error handling
- Output limits prevent token waste
- Can be used from scripts/automation

---

### 5. Bootstrap Script (`bootstrap.js`)

New coordinated startup script:

```bash
node bootstrap.js              # Start Cyber-Hub only
node bootstrap.js --all       # Start Cyber-Hub + AI-OS Dashboard
node bootstrap.js --status    # Check if services are running
node bootstrap.js --stop      # Stop all AI services
```

Features:
- Parallel startup with health checking
- Conflict detection (port already in use)
- Up to 15s wait for health checks
- Clean shutdown via `--stop`

---

### 6. PowerShell Profile (`Microsoft.PowerShell_profile.ps1`)

Updated `cyberhub` function:
- Uses `bootstrap.js` for optimized startup
- Faster polling (250ms intervals, 20 attempts)
- Better error reporting if startup fails
- Added `cyberhub-restart` function

---

### 7. Package.json Scripts

Added new npm scripts:
```json
{
  "scripts": {
    "start": "node server.js",
    "bootstrap": "node bootstrap.js",
    "bootstrap:all": "node bootstrap.js --all",
    "cli": "node lib/discord/unified-cli.js"
  }
}
```

Usage:
```bash
npm run bootstrap          # Start with health checks
npm run bootstrap:all      # Start everything
npm run cli -- codex "Fix bug"  # Run CLI via unified launcher
```

---

## Token Savings Estimate

| Endpoint | Before | After | Savings |
|----------|--------|-------|---------|
| Context bundle (text) | ~15KB | ~8KB | 47% |
| Context bundle (JSON) | ~25KB | ~15KB | 40% |
| Sessions list | Full metadata | Head-only (2KB) | 80%+ |
| CLI output | Unbounded | Capped at 200KB | Variable |
| File reads (hot paths) | Every request | 2s cache | Repeat reads: 100% |

---

## Error Fixes Summary

1. **Syntax error in bot.js**: Removed misplaced class property
2. **Syntax error in AI-OS server.js**: Wrapped async handlers in IIFE
3. **Unbounded CLI output**: Added ring buffers (200KB/50KB)
4. **CLI success logic**: Fixed to check for actual output
5. **API 404 responses**: Fixed to return proper 404 status
6. **Missing error handling**: Added try/catch to interactions

---

## Quick Start

```bash
# Start everything (single command, single port)
cd ~/cyberpunk-hub
npm run bootstrap

# Or from PowerShell
cyberhub  # Starts Cyber-Hub (includes AI-OS), opens browser

# Access points:
#   Dashboard: http://localhost:7777
#   AI-OS:     http://localhost:7777/aios

# Run a CLI directly
node lib/discord/unified-cli.js claude "Explain the codebase"

# Check status
node bootstrap.js --status

# Stop all services
node bootstrap.js --stop
```

---

## Rate Limiting

CLI commands are now rate-limited to prevent abuse:
- **Limit**: 10 CLI runs per minute per user
- **Cooldown**: Automatic cleanup every 30 seconds
- **Agents**: Have their own rate limit bucket (separate from users)
- **Error message**: "Rate limit exceeded. Please wait Xs before running another CLI command."

---

## Discord Commands — [REMOVED 2026-10-15]

| Command | Description |
|---------|-------------|
| `/ask cli:<name> prompt:<text>` | One-shot prompt to CLI (rate limited) |
| `/cli cli:<name> prompt:<text>` | Direct CLI with raw option (rate limited) |
| `/agent-create name:<n> cli:<c>` | Create persistent agent |
| `/agent-spawn template:<key>` | Spawn from template |
| `/status` | Live system health dashboard |
| `/digest-now` | Post weekly digest immediately |

---

## Verification Tests (All Passing)

Run these to verify system health:

```bash
# 1. Health check
echo "Health:" && curl -s http://localhost:7777/api/health

# 2. System status (CLI fleet)
echo "System:" && curl -s http://localhost:7777/api/system-status | python -m json.tool | head

# 3. Context bundle (compact)
echo "Context:" && curl -s "http://localhost:7777/api/context-bundle?format=text" | head

# 4. AI-OS status (merged)
echo "AI-OS:" && curl -s http://localhost:7777/aios/api/status | python -m json.tool

# 5. Skills list
echo "Skills:" && curl -s http://localhost:7777/aios/api/skills | python -m json.tool | head

# 6. Stats
echo "Stats:" && curl -s http://localhost:7777/api/stats | python -m json.tool | head

# 7. Sessions
echo "Sessions:" && curl -s "http://localhost:7777/api/sessions?limit=3" | python -m json.tool

# 8. Learning progress
echo "Progress:" && curl -s http://localhost:7777/api/learning-progress | python -m json.tool
```

---

# Performance Pass 2 — Speed & Smoothness (2026-10-03)

Goal: make Cyber-Hub feel instant and eliminate scroll/input jank without dropping features.

## Backend (server.js)
- **Content caches added** with longer TTLs and write invalidation:
  - \/api/stats\ → 30s cache (measured 45ms → 3ms warm)
  - \/api/skills\ → 60s cache
  - \/api/projects\ → 60s cache
- **TTL tuning**: file cache 2s→10s, walk cache 5s→30s, session snapshot 60s→120s,
  sessions list 15s→60s, system-status 60s→120s.
- **Removed \s.realpathSync\ per directory** in \walk()\/\walkAsync()\ (was an extra
  syscall per dir on every dashboard load).
- **\scanSystemStatusAsync\ fully parallelized**: where.exe scan and vault-health
  checks now run concurrently via \Promise.allSettled\, and the where.exe
  timeout was tightened to 3s.
- **\umpSessionSnapshot()\** now also clears stats/skills/projects caches so edits
  refresh immediately.
- Static serving: added a \Cache-Control\ rule for \.json\ assets.

## Frontend (public/index.html)
- **Particle canvas** (was the biggest CPU hog): count 60→30 (24→12 mobile),
  **removed the O(n^2) connection-line pass**, throttled to ~30fps, \desynchronized\`n  context, paused when tab hidden.
- **Parallax orbs**: throttled to ~30fps, direct \querySelectorAll\ loop, stops when
  the pointer settles.
- **Scanlines**: switched \ackground-position\ animation (main-thread repaint every
  frame) to a composited \	ransform\ on a pseudo-element.
- **Scroll-perf mode**: while \.main\ is scrolling, a \html.is-scrolling\ class drops
  backdrop-filter blurs on content cards (they are re-sampled every frame), then
  restores the glass look ~120ms after scrolling stops.
- **Glass blur radii reduced** (12px→10px, 24px→16px on persistent chrome).
- **Learning-paths data extracted** from inline JS (43KB) to
  \public/data/learning-paths.json\, lazily fetched + cached. SPA HTML dropped from
  ~130KB to ~98KB; the JSON (45KB) is cached 1h.
- **Client-side GET cache + in-flight dedupe** in \pi()\ (5s TTL). Navigating back
  to a recent view paints from memory; any mutation clears it.
- **Fonts load non-blocking** (\media=print\ swap + preconnect) so first paint never
  waits on an external CDN.
- **content-visibility: auto** extended to \.sr2\ list rows.

## Verification
- \
ode --check server.js\ + all inline \<script>\ blocks parse (vm.Script).
- All endpoints 200 on a temp port before restart; production restarted via detached
  process and verified: \/api/health\, \/api/stats\, \/api/sessions\,
  \/data/learning-paths.json\, Discord bridge \connected=true\.


## Pass 2b - ETag/304 + batched Learning fetch (2026-10-03)
- **ETag/304 on every JSON response**: the JSON pipeline now hashes the body with
  SHA-1, sets a strong \ETag\, \Vary: Accept-Encoding\ and \Cache-Control: no-cache\`n  (store-but-revalidate). Revalidation returns \304 Not Modified\ with no body.
  Verified: 200 + ETag first hit, 304 on If-None-Match. Gzip still applied (sessions
  44KB -> 3.8KB on the wire).
- **\/api/learning-paths?full=1\ batch endpoint**: returns all 13 paths with rendered
  \html\ + \aw\ in one response (server-cached 30s, invalidated by any write via
  bumpSessionSnapshot). The Learning view now makes 1 request instead of 14
  (1 list + 13 per-path). Frontend keeps a per-path fallback for older servers.
- Client \pi()\ handles a bare \304\ defensively (returns the last cached value).

