const express = require('express');
const fs = require('fs');
const fsp = fs.promises;
const os = require('os');
const path = require('path');
const crypto = require('crypto');
const { marked } = require('marked');
const zlib = require('zlib');
const { execFile, spawn } = require('child_process');
const util = require('util');
const execFileAsync = util.promisify(execFile);

// ── OPTIMIZED: Aggressive caching & minimal payload architecture ──

// Keep GFM task-list checkboxes interactive: only strip the default `disabled`
// attribute. Everything else (list item parsing, nested lists, inline formatting)
// stays stock so checklist text renders correctly.
const renderer = new marked.Renderer();
renderer.checkbox = ({ checked }) => `<input type="checkbox"${checked ? ' checked' : ''}>`;
marked.use({ renderer });

const app = express();
const PORT = process.env.CYBER_HUB_PORT || 7777;
app.disable('x-powered-by'); // don't advertise the stack to probes

// ── Vault roots ────────────────────────────────────────────────────────
const USER_HOME = process.env.USERPROFILE || process.env.HOME || os.homedir();
const H = path.join(USER_HOME, 'AI History Vault');
const A = path.join(USER_HOME, 'AI-OS');
const VAULTS = { history: H, 'ai-os': A };
// Supported terminal fleet; keep this in sync with the shell aliases and vault docs.
const TOOLS = ['codex', 'claude', 'opencode', 'hermes', 'agy', 'freebuff', 'copilot'];
const BACKUP_DIR_H = path.join(H, '09 - Tools', 'State', 'backups');
const BACKUP_DIR_A = path.join(A, '.backups');
const SCRATCH = path.join(H, '09 - Tools', 'State', 'scratch-pad.md');

// AI-OS Dashboard directories (for merged routes)
const SKILLS_DIR = path.join(A, '02 - Skills');
const CONVERSATIONS_DIR = path.join(A, '04 - AI Conversations');
const LOGS_DIR = path.join(A, '06 - Daily Logs');

// ── Middleware ──────────────────────────────────────────────────────────
app.use(express.json({ limit: '10mb', strict: false }));

// ── Security headers ────────────────────────────────────────────────────
app.use((req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'SAMEORIGIN');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Permissions-Policy', 'geolocation=(), microphone=(), camera=()');
  res.setHeader('Content-Security-Policy', "frame-ancestors 'self'; base-uri 'self'");
  next();
});

// ── Cache headers for static assets ────────────────────────────────────
// Serve marked from node_modules so the UI works offline (CDN is only a fallback)
app.use('/vendor', express.static(path.join(__dirname, 'node_modules', 'marked'), { maxAge: '1d' }));

// ── Fast-path for index.html ───────────────────────────────────────────
// The SPA is ~130KB; static middleware served it uncompressed on every load.
// Precompress once at boot, serve gzip with a 5s TTL revalidation, and hand
// back ETag 304s when nothing changed.
const INDEX_FILE = path.join(__dirname, 'public', 'index.html');
let indexCache = null; // { gz, raw, etag, mtimeMs, builtAt }
const buildIndexCache = () => {
  try {
    const raw = fs.readFileSync(INDEX_FILE);
    const gz = zlib.gzipSync(raw, { level: 9 });
    const st = fs.statSync(INDEX_FILE);
    const etag = 'W/"' + st.size.toString(16) + '-' + Math.floor(st.mtimeMs).toString(16) + '"';
    indexCache = { gz, raw, etag, mtimeMs: st.mtimeMs, builtAt: Date.now() };
  } catch { indexCache = null; }
  return indexCache;
};
buildIndexCache();
const INDEX_TTL = 5000;
const getIndexCache = () => (indexCache && Date.now() - indexCache.builtAt < INDEX_TTL) ? indexCache : buildIndexCache();

app.get('/', (req, res) => {
  const c = getIndexCache();
  if (!c) { res.status(500).send('index.html missing'); return; }
  const isHead = req.method === 'HEAD';
  const wantsGzip = (req.headers['accept-encoding'] || '').includes('gzip');
  // Make the ETag encoding-specific so an HTTP cache keyed on ETag + Vary
  // cannot reuse the gzip body for an identity request (or vice versa).
  const etag = c.etag.replace(/"$/, '-' + (wantsGzip ? 'gz' : 'id') + '"');
  res.setHeader('ETag', etag);
  res.setHeader('Vary', 'Accept-Encoding');
  if (req.headers['if-none-match'] === etag) { res.status(304).end(); return; }
  if (wantsGzip) {
    res.setHeader('Content-Encoding', 'gzip');
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.setHeader('Content-Length', c.gz.length);
    res.setHeader('Cache-Control', 'no-cache');
    res.end(isHead ? undefined : c.gz);
  } else {
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.setHeader('Content-Length', c.raw.length);
    res.setHeader('Cache-Control', 'no-cache');
    res.end(isHead ? undefined : c.raw);
  }
});

app.use(express.static(path.join(__dirname, 'public'), {
  maxAge: 0,
  etag: false,
  lastModified: false,
  setHeaders: (res, filePath) => {
    if (filePath.endsWith('.html')) {
      res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
      res.setHeader('Pragma', 'no-cache');
    } else if (filePath.match(/\.(js|css)$/)) {
      res.setHeader('Cache-Control', 'public, max-age=3600');
    } else if (filePath.match(/\.json$/)) {
      res.setHeader('Cache-Control', 'public, max-age=3600');
    } else if (filePath.match(/\.(png|jpg|gif|svg|ico|woff2?)$/)) {
      res.setHeader('Cache-Control', 'public, max-age=86400');
    }
  }
}));

// ── JSON response pipeline: ETag/304 + gzip ────────────────────────────
// Computes a strong ETag for every JSON body so clients can revalidate with
// If-None-Match (304 = nothing on the wire). Gzip is applied when the client
// advertises support and the body is worth compressing.
app.use((req, res, next) => {
  res.json = (data) => {
    const body = JSON.stringify(data);
    const accept = req.headers['accept-encoding'] || '';
    const isHead = req.method === 'HEAD';
    const wantsGzip = accept.includes('gzip') && body.length >= 512;
    // Encoding-specific ETag so ETag + Vary caches never mix gzip and identity.
    const etag = '"' + crypto.createHash('sha1').update(body).digest('hex').slice(0, 32) + (wantsGzip ? '-gz' : '') + '"';
    res.setHeader('ETag', etag);
    res.setHeader('Vary', 'Accept-Encoding');
    res.setHeader('Cache-Control', 'no-cache');
    const inm = req.headers['if-none-match'];
    if (inm && (inm === etag || inm === '*')) {
      res.status(304).end();
      return;
    }
    if (!wantsGzip) {
      res.setHeader('Content-Type', 'application/json; charset=utf-8');
      res.setHeader('Content-Length', Buffer.byteLength(body));
      res.end(isHead ? undefined : body);
      return res;
    }
    zlib.gzip(Buffer.from(body), { level: 6 }, (err, compressed) => {
      if (err) {
        res.setHeader('Content-Type', 'application/json; charset=utf-8');
        res.end(isHead ? undefined : body);
        return;
      }
      res.setHeader('Content-Encoding', 'gzip');
      res.setHeader('Content-Type', 'application/json; charset=utf-8');
      res.setHeader('Content-Length', compressed.length);
      res.end(isHead ? undefined : compressed);
    });
    return res;
  };
  next();
});

// ── Request timing + logging ───────────────────────────────────────────
app.use((req, res, next) => {
  const start = Date.now();
  res.on('finish', () => {
    const ms = Date.now() - start;
    if (ms > 100 || res.statusCode >= 400) {
      const status = res.statusCode;
      const color = status >= 500 ? '\x1b[31m' : status >= 400 ? '\x1b[33m' : '\x1b[32m';
      console.log(`  ${color}${req.method}\x1b[0m ${req.path} \x1b[90m${status} ${ms}ms\x1b[0m`);
    }
  });
  next();
});

// ── Loopback guard (defence in depth) ─────────────────────────────────
// The server binds 127.0.0.1/::1 only, so a genuinely remote peer cannot reach
// it. What can still happen is LOCAL abuse: a web page the user visits POSTing
// to http://127.0.0.1:7777, or DNS rebinding, where an attacker-controlled
// hostname resolves to a loopback address and the browser then treats the hub as
// same-origin. Read-only traffic stays open - the dashboard polls constantly and
// every legitimate caller (session hooks, `cyberhub`, the CLI shims) uses
// http://127.0.0.1:7777 - but mutating verbs must come from a loopback PEER and
// present a loopback Host header. A 403 here means the request would have been
// able to rewrite vault documents or delete files.
const LOOPBACK_PEERS = new Set(['127.0.0.1', '::1', '::ffff:127.0.0.1', 'localhost']);
const LOOPBACK_HOSTS = new Set(['localhost', '127.0.0.1', '::1', '[::1]']);
// Strip a trailing :port so `127.0.0.1:7777` and `[::1]:7777` both match.
const hostNameOf = h => String(h || '').replace(/:\d+$/, '').toLowerCase();
app.use((req, res, next) => {
  const m = req.method;
  if (m === 'GET' || m === 'HEAD' || m === 'OPTIONS') return next();
  const peer = (req.socket && req.socket.remoteAddress) || '';
  if (!LOOPBACK_PEERS.has(peer)) {
    return res.status(403).json({ error: 'Forbidden: mutating requests must originate from loopback' });
  }
  if (!LOOPBACK_HOSTS.has(hostNameOf(req.headers.host))) {
    return res.status(403).json({ error: 'Forbidden: mutating requests must target a loopback Host' });
  }
  next();
});

// ── Helpers (optimized with file cache for hot paths) ─────────────────
const exists = p => { try { return fs.existsSync(p); } catch { return false; } };
const existsAsync = async p => { try { await fsp.access(p); return true; } catch { return false; } };

// File content cache — avoids re-reading unchanged files on every request
const fileCache = new Map();
const FILE_CACHE_TTL = 10000;
const cachedRead = (fp) => {
  const now = Date.now();
  let st;
  try { st = fs.statSync(fp); } catch { return null; }
  const hit = fileCache.get(fp);
  // Validate on mtime as well as size: a same-length edit within the TTL used
  // to serve stale content.
  if (hit && now - hit.t < FILE_CACHE_TTL && hit.size === st.size && hit.mtime === st.mtimeMs) return hit.data;
  try {
    const data = fs.readFileSync(fp, 'utf-8');
    if (fileCache.size > 400) { for (const k of fileCache.keys()) { fileCache.delete(k); if (fileCache.size <= 200) break; } }
    fileCache.set(fp, { t: now, data, size: st.size, mtime: st.mtimeMs });
    return data;
  } catch { return null; }
};

const read = (rel, v = H) => { if (!safePath(rel, v)) return null; const f = path.join(v, rel); return exists(f) ? cachedRead(f) : null; };
const readAsync = async (rel, v = H) => { if (!safePath(rel, v)) return null; const f = path.join(v, rel); return await existsAsync(f) ? await fsp.readFile(f, 'utf-8') : null; };
const write = (rel, c, v = H) => {
  if (!safePath(rel, v)) return;
  const f = path.join(v, rel);
  fs.mkdirSync(path.dirname(f), { recursive: true });
  fs.writeFileSync(f, c, 'utf-8');
  fileCache.delete(f);
  if (typeof bumpSessionSnapshot === 'function') bumpSessionSnapshot();
};
const writeAsync = async (rel, c, v = H) => {
  if (!safePath(rel, v)) return;
  const f = path.join(v, rel);
  await fsp.mkdir(path.dirname(f), { recursive: true });
  await fsp.writeFile(f, c, 'utf-8');
  fileCache.delete(f);
  if (typeof bumpSessionSnapshot === 'function') bumpSessionSnapshot();
};
const remove = (rel, v = H) => { if (!safePath(rel, v)) return false; const f = path.join(v, rel); if (exists(f)) { fs.unlinkSync(f); fileCache.delete(f); if (typeof bumpSessionSnapshot === 'function') bumpSessionSnapshot(); return true; } return false; };
const removeAsync = async (rel, v = H) => { if (!safePath(rel, v)) return false; const f = path.join(v, rel); if (await existsAsync(f)) { await fsp.unlink(f); fileCache.delete(f); if (typeof bumpSessionSnapshot === 'function') bumpSessionSnapshot(); return true; } return false; };

const backupDir = v => v === A ? BACKUP_DIR_A : BACKUP_DIR_H;
const BACKUP_KEEP = 20;
const backup = (rel, v = H) => {
  const c = read(rel, v); if (!c) return;
  const slug = rel.replace(/[\/\\]/g, '_').replace(/\.md$/, '');
  const ts = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
  const dir = backupDir(v);
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, `${slug}_${ts}.md`), c, 'utf-8');
  // Retention: keep the newest BACKUP_KEEP per document (timestamps sort
  // lexicographically) so the backup dirs cannot grow without bound.
  try {
    const prefix = `${slug}_`;
    const stale = fs.readdirSync(dir)
      .filter(f => f.startsWith(prefix) && f.endsWith('.md'))
      .sort()
      .slice(0, -BACKUP_KEEP);
    for (const f of stale) fs.unlinkSync(path.join(dir, f));
  } catch { }
};

// TTL cache for walk() listings — vault dirs change rarely, and /api/stats hits
// walk() on every dashboard load. Skips all readdir/stat work for 30s.
const walkCache = new Map();
const WALK_TTL = 30000;

const walk = (dir, ext = '.md', depth = 0, vault = H) => {
  const ck = vault + '|' + dir + '|' + ext;
  const hit = walkCache.get(ck);
  if (hit && Date.now() - hit.t < WALK_TTL) return hit.v;
  const full = path.join(vault, dir);
  if (!exists(full)) return [];
  const results = [];
  const recurse = (d, currentDepth) => {
    if (currentDepth > 4) return;
    let entries;
    try { entries = fs.readdirSync(d, { withFileTypes: true }); } catch { return; }
    for (const ent of entries) {
      if (ent.name.startsWith('.')) continue;
      const fp = path.join(d, ent.name);
      try {
        if (ent.isDirectory()) { recurse(fp, currentDepth + 1); continue; }
        if (ext && !ent.name.endsWith(ext)) continue;
        const s = fs.statSync(fp);
        results.push({ name: ent.name, path: path.relative(vault, fp).replace(/\\/g, '/'), size: s.size, modified: s.mtime.toISOString() });
      } catch { continue; }
    }
  };
  recurse(full, depth);
  const sorted = results.sort((a, b) => b.modified.localeCompare(a.modified));
  walkCache.set(ck, { t: Date.now(), v: sorted });
  return sorted;
};

const walkAsync = async (dir, ext = '.md', depth = 0, vault = H) => {
  const ck = vault + '|' + dir + '|' + ext;
  const hit = walkCache.get(ck);
  if (hit && Date.now() - hit.t < WALK_TTL) return hit.v;
  const full = path.join(vault, dir);
  if (!(await existsAsync(full))) return [];
  const results = [];
  const recurse = async (d, currentDepth) => {
    if (currentDepth > 4) return;
    let entries;
    try { entries = await fsp.readdir(d, { withFileTypes: true }); } catch { return; }
    for (const ent of entries) {
      if (ent.name.startsWith('.')) continue;
      const fp = path.join(d, ent.name);
      try {
        if (ent.isDirectory()) { await recurse(fp, currentDepth + 1); continue; }
        if (ext && !ent.name.endsWith(ext)) continue;
        const s = await fsp.stat(fp);
        results.push({ name: ent.name, path: path.relative(vault, fp).replace(/\\/g, '/'), size: s.size, modified: s.mtime.toISOString() });
      } catch { continue; }
    }
  };
  await recurse(full, depth);
  const sorted = results.sort((a, b) => b.modified.localeCompare(a.modified));
  walkCache.set(ck, { t: Date.now(), v: sorted });
  return sorted;
};

const fm = c => {
  const normalized = c.replace(/\r\n/g, '\n');
  const m = normalized.match(/^---\n([\s\S]*?)\n---/);
  if (!m) return { meta: {}, body: c };
  const meta = {};
  for (const l of m[1].split('\n')) {
    const i = l.indexOf(':');
    if (i > 0) {
      const key = l.slice(0, i).trim();
      let val = l.slice(i + 1).trim();
      try {
        if (val.startsWith('[') || val.startsWith('"') || val.startsWith('{')) val = JSON.parse(val);
      } catch {
        if (val.startsWith('[') && val.endsWith(']')) {
          val = val.slice(1, -1).split(',').map(s => s.trim().replace(/^["']|["']$/g, ''));
        }
      }
      meta[key] = val;
    }
  }
  return { meta, body: normalized.slice(m[0].length).trim() };
};

const render = (rel, v = H) => {
  if (!safePath(rel, v)) return null;
  const c = read(rel, v);
  if (!c) return null;
  const { meta, body } = fm(c);
  return { meta, body, raw: c, html: marked(body) };
};

const json = (res, d) => res.json(d);
const err = (res, msg, code = 400) => res.status(code).json({ error: msg });
const safe = fn => (req, res) => {
  try {
    const r = fn(req, res);
    if (r && typeof r.catch === 'function') r.catch(e => { console.error('  \x1b[31mERR\x1b[0m', e.message); if (!res.headersSent) err(res, e.message, 500); });
  } catch (e) { console.error('  \x1b[31mERR\x1b[0m', e.message); if (!res.headersSent) err(res, e.message, 500); }
};

// Read only the head of a file — enough for frontmatter + first body line.
// Session transcripts can be 100KB+; listings only ever need the first ~4KB.
const readHead = (fp, bytes = 4096) => {
  const fd = fs.openSync(fp, 'r');
  try {
    const buf = Buffer.alloc(bytes);
    const got = fs.readSync(fd, buf, 0, bytes, 0);
    return buf.toString('utf-8', 0, got);
  } finally { fs.closeSync(fd); }
};

const readHeadAsync = async (fp, bytes = 4096) => {
  const fd = await fsp.open(fp, 'r');
  try {
    const buf = Buffer.alloc(bytes);
    const { bytesRead } = await fd.read(buf, 0, bytes, 0);
    return buf.toString('utf-8', 0, bytesRead);
  } finally { await fd.close(); }
};

const vaultFor = v => v === 'ai-os' ? A : H;
const sanitize = s => (s || '').replace(/[<>]/g, '').replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/[\r\n]+/g, ' ');
const safePath = (rel, v) => {
  const resolved = path.resolve(v, rel).toLowerCase();
  const vault = path.resolve(v).toLowerCase();
  return resolved.startsWith(vault + path.sep) || resolved === vault;
};

// ── Health ─────────────────────────────────────────────────────────────
app.get('/api/health', safe(async (_, res) => {
  const [hExists, aExists] = await Promise.all([existsAsync(H), existsAsync(A)]);
  json(res, {
    status: 'ok',
    uptime: Math.floor(process.uptime()),
    vaults: { history: hExists, 'ai-os': aExists },
    timestamp: new Date().toISOString()
  });
}));

// ── Token Report (per-request context cost + skill-loading audit) ───────
// Answers two questions: "what does every request pay before any work starts?"
// and "which CLIs actually load the vault skill library?". Read-only and
// uncached - these files change rarely and this is not a hot path.
const estTok = b => Math.round(b / 4); // ~4 chars per token
const fmDescription = text => {
  if (!text) return '';
  const m = text.match(/^---[\s\S]*?\n---/);
  if (!m) return '';
  const d = m[0].match(/description:\s*([^\n]+)/);
  return d ? d[1].trim().replace(/^["']|["']$/g, '') : '';
};
const scanSkillDescs = async dir => {
  const out = [];
  if (!(await existsAsync(dir))) return out;
  let entries = [];
  try { entries = await fsp.readdir(dir, { withFileTypes: true }); } catch { return out; }
  for (const e of entries) {
    if (!e.isDirectory()) continue;
    try {
      const txt = await fsp.readFile(path.join(dir, e.name, 'SKILL.md'), 'utf-8');
      out.push({ name: e.name, bytes: Buffer.byteLength(fmDescription(txt), 'utf-8') });
    } catch {}
  }
  return out.sort((a, b) => b.bytes - a.bytes);
};

app.get('/api/token-report', safe(async (req, res) => {
  const cliFiles = [
    { tool: 'opencode', file: '.config/opencode/AGENTS.md' },
    { tool: 'claude',   file: '.claude/CLAUDE.md' },
    { tool: 'codex',    file: '.codex/AGENTS.md' },
    { tool: 'agy',      file: '.agy/AGENTS.md' },
    { tool: 'copilot',  file: '.copilot/instructions.md' },
    { tool: 'hermes',   file: 'AppData/Local/hermes/config.yaml' }
  ];
  const instructions = [];
  for (const c of cliFiles) {
    let bytes = 0;
    try { bytes = (await fsp.stat(path.join(USER_HOME, c.file))).size; } catch {}
    instructions.push({ tool: c.tool, file: c.file, bytes, tokens: estTok(bytes) });
  }

  const opencodeDir = path.join(USER_HOME, '.config', 'opencode', 'skills');
  const vaultDir = path.join(H, '.agents', 'skills');
  const [ocSkills, vSkills] = await Promise.all([scanSkillDescs(opencodeDir), scanSkillDescs(vaultDir)]);
  const sum = a => a.reduce((s, x) => s + x.bytes, 0);

  let mcp = { tools: 0, bytes: 0, lean: true, note: 'launcher not found' };
  try {
    const launcher = await fsp.readFile(path.join(USER_HOME, '.local', 'bin', 'jev-mcp-launcher.mjs'), 'utf-8');
    const descs = [...launcher.matchAll(/^\s{2}(jev_\w+):\s*"((?:[^"\\]|\\.)*)"/gm)];
    mcp = {
      tools: descs.length,
      bytes: descs.reduce((s, d) => s + d[2].length + 120, 0),
      lean: !/JEV_WRAPPER_LEAN_TOOLS\s*=\s*['"]?0/.test(launcher),
      note: 'lean schemas (JEV_WRAPPER_LEAN_TOOLS default ON)'
    };
  } catch {}

  let ocPaths = [];
  try {
    const cfg = JSON.parse(await fsp.readFile(path.join(USER_HOME, '.config', 'opencode', 'opencode.json'), 'utf-8'));
    ocPaths = (cfg.skills && cfg.skills.paths) || [];
  } catch {}
  const claudeSkills = path.join(USER_HOME, '.claude', 'skills');
  const claudeCount = (await existsAsync(claudeSkills))
    ? (await fsp.readdir(claudeSkills, { withFileTypes: true })).filter(e => e.isDirectory()).length : 0;
  const skillLoading = [
    { tool: 'opencode', loads: ocPaths, count: ocSkills.length, vault: false },
    { tool: 'claude', loads: ['.claude/skills'], count: claudeCount, vault: false },
    { tool: 'vault .agents/skills', loads: [], count: vSkills.length, vault: true, note: 'read on demand via prose only - not auto-loaded' }
  ];

  const surfaces = [
    { name: 'CLI instruction files', bytes: sum(instructions), tokens: estTok(sum(instructions)), detail: 'one file per CLI, always-on' },
    { name: 'opencode skill descriptions', bytes: sum(ocSkills), tokens: estTok(sum(ocSkills)), detail: ocSkills.length + ' skills, always-on list' },
    { name: 'vault skill descriptions', bytes: sum(vSkills), tokens: estTok(sum(vSkills)), detail: vSkills.length + ' skills (not auto-loaded)' },
    { name: 'MCP tool schemas (lean)', bytes: mcp.bytes, tokens: estTok(mcp.bytes), detail: mcp.tools + ' tools' }
  ];
  const perRequest = mcp.bytes + sum(ocSkills) + (((instructions.find(i => i.tool === 'opencode') || {}).bytes) || 0);
  const top = [...ocSkills.map(s => ({ ...s, src: 'opencode' })), ...vSkills.map(s => ({ ...s, src: 'vault' }))]
    .sort((a, b) => b.bytes - a.bytes).slice(0, 10)
    .map(s => ({ name: s.name, source: s.src, bytes: s.bytes, tokens: estTok(s.bytes) }));

  if (req.query.format === 'text') {
    const L = [
      '# CONTEXT COST - ' + new Date().toISOString().slice(0, 19).replace('T', ' '),
      'Always-on total: ~' + surfaces.reduce((s, x) => s + x.tokens, 0) + ' tok',
      'Reference per-request (opencode): ~' + estTok(perRequest) + ' tok',
      '', '## Surfaces'
    ];
    for (const s of surfaces) L.push('- ' + s.name + ': ~' + s.tokens + ' tok (' + s.bytes + ' B) - ' + s.detail);
    L.push('', '## Largest descriptions');
    for (const s of top) L.push('- ' + s.source + '/' + s.name + ': ~' + s.tokens + ' tok');
    L.push('', '## MCP', '- ' + mcp.tools + ' tools, lean=' + mcp.lean + ' (~' + estTok(mcp.bytes) + ' tok): ' + mcp.note);
    L.push('', '## Skill-loading audit');
    for (const l of skillLoading) L.push('- ' + l.tool + ': vault=' + l.vault + ', count=' + l.count);
    res.type('text/plain; charset=utf-8');
    return res.send(L.join('\n'));
  }

  json(res, {
    generated: new Date().toISOString(),
    host: os.hostname(),
    totals: {
      bytes: surfaces.reduce((s, x) => s + x.bytes, 0),
      tokens: surfaces.reduce((s, x) => s + x.tokens, 0),
      perRequestBytes: perRequest,
      perRequestTokens: estTok(perRequest)
    },
    surfaces, cliFiles: instructions, topSkills: top, mcp, skillLoading
  });
}));

// ── System Status (AI CLI availability) ───────────────────────────────
let systemStatusCache = null;
let systemStatusCacheTime = 0;
let systemStatusScanPromise = null;
const SYSTEM_STATUS_TTL = 120000; // 120s cache

// Deduped async scan. execSync is inherently blocking, but this way only ONE
// caller triggers it, stale responses never queue parallel scans, and the
// startup prime keeps the first Fleet visit snappy.
const scanStatusAsync = () => {
  if (!systemStatusScanPromise) {
    systemStatusScanPromise = (async () => {
      try { systemStatusCache = await scanSystemStatusAsync(); systemStatusCacheTime = Date.now(); }
      finally { systemStatusScanPromise = null; }
    })();
  }
  return systemStatusScanPromise;
};

const scanSystemStatusAsync = async () => {
  const cliNames = [...TOOLS];
  const cliChecks = {};
  for (const name of cliNames) {
    cliChecks[name] = { installed: false, path: null };
  }

  // Run all checks in parallel: where.exe scan, vault health
  const [whereResult, vaultHealth] = await Promise.allSettled([
    // execFile, not exec: `where.exe` is spawned directly with an argument vector, so no
    // shell parses the CLI names and no `2>nul` redirect string is needed.
    execFileAsync('where.exe', cliNames, { encoding: 'utf-8', timeout: 3000, windowsHide: true }),
    Promise.all([existsAsync(H), existsAsync(A)])
  ]);

  // Process where.exe results
  if (whereResult.status === 'fulfilled') {
    for (const line of whereResult.value.stdout.trim().split(/\r?\n/)) {
      const p = line.trim();
      if (!p) continue;
      const base = path.basename(p).toLowerCase().replace(/\.(exe|cmd|bat|ps1)$/, '');
      if (cliChecks[base] && !cliChecks[base].installed) {
        cliChecks[base] = { installed: true, path: p };
      }
    }
  } else {
    // Fallback: check each CLI individually in parallel
    const checks = await Promise.allSettled(cliNames.map(async name => {
      try {
        const { stdout } = await execFileAsync('where.exe', [name], { encoding: 'utf-8', timeout: 800, windowsHide: true });
        return { name, installed: true, path: stdout.trim().split(/\r?\n/)[0].trim() };
      } catch {
        return { name, installed: false, path: null };
      }
    }));
    for (const check of checks) {
      if (check.status === 'fulfilled') {
        cliChecks[check.value.name] = { installed: check.value.installed, path: check.value.path };
      }
    }
  }

  // Vault health
  const [hExists, aExists] = vaultHealth.status === 'fulfilled' ? vaultHealth.value : [false, false];
  cliChecks['cyberhub'] = { installed: true, path: `http://localhost:${PORT}`, status: 'running' };
  cliChecks['vaults'] = {
    history: hExists,
    'ai-os': aExists,
    historyPath: H,
    aiOsPath: A
  };

  return { cli: cliChecks, platform: os.platform(), hostname: os.hostname(), timestamp: new Date().toISOString() };
};

app.get('/api/system-status', safe(async (_, res) => {
  const now = Date.now();
  // Stale-while-revalidate: serve the cached snapshot immediately, refresh after
  if (systemStatusCache && (now - systemStatusCacheTime < SYSTEM_STATUS_TTL)) {
    return json(res, systemStatusCache);
  }
  if (systemStatusCache) {
    scanStatusAsync();
    return json(res, systemStatusCache);
  }
  // Cold start: the very first caller waits for the scan (later ones hit cache)
  await scanStatusAsync();
  json(res, systemStatusCache);
}));

// ── Session snapshot cache ─────────────────────────────────────────────
// Every CLI session-start hook hits /api/context-bundle; scanning 130+ session
// files (readdir + stat per file) on each call is wasteful. Snapshot the
// per-tool latest-file scan for 120s; write endpoints invalidate it.
let sessionSnapshotCache = null;
let sessionSnapshotTime = 0;
const SESSION_SNAPSHOT_TTL = 120000;
// Sessions listing cache (/api/sessions): full metadata scan of every session
// file. Rebuilt lazily after the TTL; invalidated with the snapshot below.
let sessionsListCache = null;
let sessionsListTime = 0;
const SESSIONS_LIST_TTL = 60000;
const bumpSessionSnapshot = () => {
  sessionSnapshotCache = null;
  sessionsListCache = null;
  // Directory listings are stale the moment a file is written/removed. Without
  // this, every walkAsync consumer (/api/projects, /skills, /daily-logs, ...)
  // served old listings for up to 30s and the content caches rebuilt through it.
  try { walkCache.clear(); } catch {}
  try { SEARCH_CACHE.clear(); } catch {}
  // Content caches (declared later in the module) are cleared lazily; guard
  // against the TDZ in case this ever runs during module initialisation.
  try { statsCache = null; } catch {}
  try { skillsCache = null; } catch {}
  try { projectsCache = null; } catch {}
  try { learningPathsCache = null; } catch {}
};
const getSessionSnapshot = async () => {
  if (sessionSnapshotCache && Date.now() - sessionSnapshotTime < SESSION_SNAPSHOT_TTL) return sessionSnapshotCache;
  const sd = path.join(H, '02 - Session History', 'by-tool');
  const candidates = [];
  let totalSessions = 0;
  if (await existsAsync(sd)) {
    const tools = (await fsp.readdir(sd, { withFileTypes: true })).filter(d => d.isDirectory()).map(d => d.name);
    for (const t of tools) {
      const td = path.join(sd, t);
      let latestFile = null;
      let count = 0;
      for (const f of (await fsp.readdir(td)).filter(f => f.endsWith('.md'))) {
        count++;
        try {
          const s = await fsp.stat(path.join(td, f));
          if (!latestFile || s.mtime > latestFile.mtime) latestFile = { name: f, mtime: s.mtime };
        } catch {}
      }
      totalSessions += count;
      if (latestFile) candidates.push({ tool: t, filename: latestFile.name, modified: latestFile.mtime.toISOString(), td });
    }
  }
  candidates.sort((a, b) => b.modified.localeCompare(a.modified));
  sessionSnapshotCache = { candidates, totalSessions };
  sessionSnapshotTime = Date.now();
  return sessionSnapshotCache;
};

// ── Context Bundle (optimized: minimal payload by default) ──────────────
// GET /api/context-bundle               → JSON snapshot (compact)
// GET /api/context-bundle?format=text   → markdown briefing (paste-ready)
// GET /api/context-bundle?full=1        → include full memory archive
// Default: COMPACT mode — memory index + top-3 sessions (not 5), smaller payloads
app.get('/api/context-bundle', safe(async (req, res) => {
  const full = req.query.full === '1' || req.query.full === 'true';
  // Parallelize all reads — don't wait for memory if not needed
  const [memIndex, latest, scratchExists] = await Promise.all([
    readAsync('08 - Cross-Tool Sync/MEMORY_INDEX.md'),
    readAsync('08 - Cross-Tool Sync/LATEST_CONTEXT.md'),
    existsAsync(SCRATCH)
  ]);
  const scratch = scratchExists ? await fsp.readFile(SCRATCH, 'utf-8') : '';
  // Only load full memory if explicitly requested (saves ~70KB default)
  const memory = full ? await readAsync('08 - Cross-Tool Sync/PERSISTENT_MEMORY.md') : '';

  // Skills: use cached walk for efficiency
  const skillsDir = path.join(A, '02 - Skills');
  const skillsExists = await existsAsync(skillsDir);
  const skills = skillsExists ? (await fsp.readdir(skillsDir)).filter(f => f.endsWith('.md')).map(f => {
    const { meta } = fm(read(`02 - Skills/${f}`, A) || '');
    return { name: f.replace('.md', ''), level: parseInt(meta.mastery_level) || 0, progress: parseInt(meta.progress) || 0, status: meta.status || 'Unknown' };
  }) : [];

  // Recent sessions: use TTL-cached snapshot, fewer sessions in compact mode
  const { candidates, totalSessions } = await getSessionSnapshot();
  const maxSessions = full ? 8 : 3; // Reduced from 5→3 for compact (token savings)
  const sumSlice = full ? 120 : 60; // Shorter summaries by default
  const recentSessions = await Promise.all(candidates.slice(0, maxSessions).map(async c => {
    let title = c.filename.replace('.md', ''), summary = '';
    try {
      const head = await readHeadAsync(path.join(c.td, c.filename), 2048); // Reduced from 4KB
      const { meta, body } = fm(head);
      title = meta.title || title;
      const m = body.match(/## Summary\s*\n\s*(.+)/);
      if (m) summary = m[1].slice(0, sumSlice);
    } catch {}
    return { tool: c.tool, title, summary, modified: c.modified };
  }));

  const avgLevel = skills.length ? (skills.reduce((s, k) => s + k.level, 0) / skills.length).toFixed(1) : 0;
  const avgProgress = skills.length ? Math.round(skills.reduce((s, k) => s + k.progress, 0) / skills.length) : 0;

  if (req.query.format === 'text') {
    // Strip raw control chars for JSON-safe transport
    const ctrlFree = s => s.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '');
    const [hExists, aExists] = await Promise.all([existsAsync(H), existsAsync(A)]);
    const memoryBlock = full
      ? ['## Persistent Memory (long-term decisions)', (memory || '').slice(0, 10000).trim() || '(empty)'] // Reduced slice
      : ['## Persistent Memory (index only — full: /api/memory-index?full=1)', (memIndex || '(empty — run /api/memory-index?full=1 for archive)').trim()];
    const brief = [
      `# CYBER-HUB CONTEXT — ${new Date().toISOString().replace('T', ' ').slice(0, 19)}${full ? ' [FULL]' : ' [compact]'}`,
      `Host: ${os.hostname()} | Vaults: ${hExists ? 'History OK' : 'History MISSING'}, ${aExists ? 'AI-OS OK' : 'AI-OS MISSING'} | Sessions: ${totalSessions} | Avg: L${avgLevel}/${avgProgress}%`,
      '',
      '## Latest Context',
      latest.trim() || '(empty)',
      '',
      ...memoryBlock,
      '',
      '## Skills',
      ...skills.slice(0, 8).map(s => `- ${s.name}: L${s.level} ${s.progress}%`), // Limit to 8 skills in text
      '',
      `## Recent Sessions (latest ${maxSessions})`,
      ...recentSessions.map(s => `- [${s.tool}] ${s.title}${s.summary ? ' — ' + s.summary : ''} (${s.modified.slice(0, 10)})`),
      '',
      '## Scratch',
      scratch.slice(-500).trim() || '(empty)' // Reduced from 800→500
    ].map(l => ctrlFree(l)).join('\n');
    res.type('text/plain; charset=utf-8');
    return res.send(brief);
  }

  json(res, {
    generated: new Date().toISOString(),
    host: os.hostname(),
    compact: !full,
    vaults: { history: await existsAsync(H), 'ai-os': await existsAsync(A), historyPath: H, aiOsPath: A },
    stats: { totalSessions, skills: skills.length, averageLevel: parseFloat(avgLevel), averageProgress: avgProgress },
    skills: skills.slice(0, 12), // Limit to 12 skills in JSON (not all)
    recentSessions,
    latestContext: latest,
    memoryIndex: memIndex,
    persistentMemory: full ? (memory || '').slice(0, 15000) : undefined, // Reduced from 20KB
    memoryArchiveUrl: '/api/memory-index?full=1',
    scratch: scratch.slice(-600), // Reduced from 1000→600
    tools: TOOLS
  });
}));

// ── Memory Index (cheap memory surface for AI CLIs) ────────────────────
// GET /api/memory-index          → distilled MEMORY_INDEX.md (text)
// GET /api/memory-index?full=1   → full PERSISTENT_MEMORY.md archive (text)
// GET /api/memory-index?format=json → { index, archive } metadata
app.get('/api/memory-index', safe(async (req, res) => {
  if (req.query.format === 'json') {
    const [index, archive] = await Promise.all([
      readAsync('08 - Cross-Tool Sync/MEMORY_INDEX.md'),
      readAsync('08 - Cross-Tool Sync/PERSISTENT_MEMORY.md')
    ]);
    return json(res, {
      indexFile: '08 - Cross-Tool Sync/MEMORY_INDEX.md',
      archiveFile: '08 - Cross-Tool Sync/PERSISTENT_MEMORY.md',
      indexBytes: index ? index.length : 0,
      archiveBytes: archive ? archive.length : 0,
      index
    });
  }
  if (req.query.full === '1' || req.query.full === 'true') {
    const archive = await readAsync('08 - Cross-Tool Sync/PERSISTENT_MEMORY.md');
    res.type('text/plain; charset=utf-8');
    return res.send(archive || '# Persistent Memory (archive not found)');
  }
  const index = await readAsync('08 - Cross-Tool Sync/MEMORY_INDEX.md');
  res.type('text/plain; charset=utf-8');
  res.send(index || `# Memory Index missing\nFull archive: /api/memory-index?full=1`);
}));

// ── Semantic search over the memory index (built by scripts/memory-index-build.mjs) ──
const MEM_DB_PATH = path.join(__dirname, 'data', 'memory-index.sqlite');
let memIndexCache = null;      // { rows: [{rel, text, embedding:Float32Array, norm}], mtime }
function loadMemIndex() {
  try {
    const st = fs.statSync(MEM_DB_PATH);
    if (memIndexCache && memIndexCache.mtime === st.mtimeMs) return memIndexCache;
    const { DatabaseSync } = require('node:sqlite');
    const db = new DatabaseSync(MEM_DB_PATH, { readOnly: true });
    const rows = db.prepare('SELECT rel, chunk_idx, text, embedding, dims FROM chunks').all().map(r => {
      const e = new Float32Array(r.embedding.buffer, r.embedding.byteOffset, r.dims);
      let n = 0; for (let i = 0; i < e.length; i++) n += e[i] * e[i];
      return { rel: r.rel, chunkIdx: r.chunk_idx, text: r.text, embedding: e, norm: Math.sqrt(n) || 1 };
    });
    db.close();
    memIndexCache = { rows, mtime: st.mtimeMs };
    return memIndexCache;
  } catch { return null; }
}
async function embedQuery(q) {
  const key = process.env.FREELLMAPI_API_KEY;
  if (!key) throw new Error('FREELLMAPI_API_KEY not set');
  const r = await fetch('http://127.0.0.1:3001/v1/embeddings', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${key}` },
    body: JSON.stringify({ model: 'nvidia/nemotron-3-embed-1b:free', input: q.slice(0, 4000) }),
  });
  if (!r.ok) throw new Error(`embeddings ${r.status}`);
  const j = await r.json();
  const v = new Float32Array(j.data[0].embedding);
  let n = 0; for (let i = 0; i < v.length; i++) n += v[i] * v[i];
  return { v, norm: Math.sqrt(n) || 1 };
}
// GET /api/search?q=...&k=5&path_prefix=...&mode=semantic|fts|hybrid → top-k over the vault
app.get('/api/search', safe(async (req, res) => {
  const q = (req.query.q || '').toString().trim();
  if (!q) return res.status(400).json({ error: 'missing q' });
  const k = Math.max(1, Math.min(Math.floor(Number(req.query.k)) || 5, 20));
  const prefix = (req.query.path_prefix || '').toString();
  const reqMode = (req.query.mode || '').toString();
  if (reqMode && !['semantic', 'fts', 'hybrid'].includes(reqMode)) return res.status(400).json({ error: 'mode must be semantic, fts, or hybrid' });
  const vecIdx = reqMode === 'fts' ? null : loadMemIndex();
  const hasVectors = !!(vecIdx && vecIdx.rows && vecIdx.rows.length);
  const mode = reqMode || (hasVectors ? 'semantic' : 'fts');
  const idx = vecIdx;
  if (mode === 'semantic' && !hasVectors) return res.status(503).json({ error: 'vector memory index not built — run scripts/memory-index-build.mjs or use mode=fts' });

  const tokens = q.replace(/[^\p{L}\p{N}_\s]/gu, ' ').split(/\s+/).filter(Boolean)
    .filter(t => !/^(OR|AND|NOT)$/i.test(t)).slice(0, 32);
  const ftsQuery = tokens.map(t => '"' + t + '"').join(' OR ');
  const ftsResults = async () => {
    if (!ftsQuery) return [];
    let db;
    try {
      const { DatabaseSync } = require('node:sqlite');
      db = new DatabaseSync(MEM_DB_PATH, { readOnly: true });
      const tbl = db.prepare("SELECT 1 FROM sqlite_master WHERE type='table' AND name='chunks_fts'").get();
      if (!tbl) { db.close(); return null; }
      const rows = db.prepare(`SELECT rel, chunk_idx, text, bm25(chunks_fts) AS rank
        FROM chunks_fts WHERE chunks_fts MATCH ? ORDER BY rank LIMIT ?`).all(ftsQuery, k * 4);
      db.close();
      return rows.filter(r => !prefix || r.rel.startsWith(prefix))
        .map(r => {
          const w = prefix ? 1 : r.rel.startsWith('99 - Archive/') ? 0.6 : r.rel.startsWith('02 - Session History/') ? 0.8 : 1;
          return { rel: r.rel, chunk_idx: r.chunk_idx, score: -r.rank * w, text: r.text };
        })
        .sort((a, b) => b.score - a.score);
    } catch (e) { try { if (db) db.close(); } catch {} return null; }
  };
  const makeSnippet = (text, maxLen = 380) => {
    const lower = text.toLowerCase();
    let pos = -1;
    for (const t of tokens) {
      const p = lower.indexOf(t.toLowerCase());
      if (p !== -1 && (pos === -1 || p < pos)) pos = p;
    }
    if (pos === -1) return text.slice(0, maxLen).trim();
    const start = Math.max(0, pos - 90);
    const end = Math.min(text.length, start + maxLen);
    return (start > 0 ? '…' : '') + text.slice(start, end).trim() + (end < text.length ? '…' : '');
  };
  const toOut = (arr) => arr.slice(0, k).map(s => ({ rel: s.rel, chunk_idx: s.chunk_idx, score: Number(s.score.toFixed(4)), snippet: makeSnippet(s.text) }));

  try {
    if (mode === 'fts') {
      const fr = await ftsResults();
      if (!fr) return res.status(503).json({ error: 'FTS index not built — run scripts/memory-index-build.mjs --fts-only' });
      return res.json({ q, k, mode, results: toOut(fr) });
    }
    if (!hasVectors && mode === 'hybrid') {
      const fr = await ftsResults();
      if (!fr) return res.status(503).json({ error: 'FTS index not built — run scripts/memory-index-build.mjs --fts-only' });
      return res.json({ q, k, mode, fallback: 'fts', results: toOut(fr) });
    }
    let v, norm;
    try { ({ v, norm } = await embedQuery(q)); }
    catch (e2) { if (mode === 'hybrid') { v = null; } else throw e2; }
    if (!v && mode === 'hybrid') {
      const fr = await ftsResults();
      if (!fr) return res.status(503).json({ error: 'FTS index not built — run scripts/memory-index-build.mjs --fts-only' });
      return res.json({ q, k, mode, fallback: 'fts', results: toOut(fr) });
    }
    const scored = [];
    for (const row of idx.rows) {
      if (prefix && !row.rel.startsWith(prefix)) continue;
      let dot = 0; for (let i = 0; i < v.length; i++) dot += v[i] * row.embedding[i];
      scored.push({ rel: row.rel, chunk_idx: row.chunkIdx, score: dot / (norm * row.norm), text: row.text });
    }
    scored.sort((a, b) => b.score - a.score);
    if (mode === 'hybrid') {
      const fr = await ftsResults();
      const byKey = new Map();
      scored.slice(0, k * 4).forEach((s, i) => byKey.set(s.rel + '#' + s.chunk_idx, { ...s, rrf: 1 / (60 + i) }));
      fr.forEach((s, i) => {
        const key = s.rel + '#' + s.chunk_idx;
        const cur = byKey.get(key);
        if (cur) cur.rrf += 1 / (60 + i);
        else byKey.set(key, { ...s, rrf: 1 / (60 + i) });
      });
      const merged = [...byKey.values()].sort((a, b) => b.rrf - a.rrf);
      return res.json({ q, k, mode, results: merged.slice(0, k).map(s => ({ rel: s.rel, chunk_idx: s.chunk_idx, score: Number(s.rrf.toFixed(4)), snippet: makeSnippet(s.text) })) });
    }
    res.json({ q, k, model: 'nvidia/nemotron-3-embed-1b:free', mode, results: scored.slice(0, k).map(s => ({ rel: s.rel, chunk_idx: s.chunk_idx, score: Number(s.score.toFixed(4)), snippet: makeSnippet(s.text) })) });
  } catch (e) {
    res.status(502).json({ error: String(e.message || e) });
  }
}));

// ── Stats cache ──────────────────────────────────────────────────────────
let statsCache = null;
let statsCacheTime = 0;
const STATS_TTL = 30000;

// ── Stats (optimized: parallel reads, minimal metadata, cached) ───────────
app.get('/api/stats', safe(async (_, res) => {
  const now = Date.now();
  if (statsCache && now - statsCacheTime < STATS_TTL) {
    return json(res, statsCache);
  }
  // Parallelize independent directory checks
  const [sdExists, skillsDirExists, dlExists, pjExists, tnExists, bkHExists, bkAExists] = await Promise.all([
    existsAsync(path.join(H, '02 - Session History', 'by-tool')),
    existsAsync(path.join(A, '02 - Skills')),
    existsAsync(path.join(A, '06 - Daily Logs')),
    existsAsync(path.join(H, '03 - Projects')),
    existsAsync(path.join(H, '06 - Tool Notes')),
    existsAsync(BACKUP_DIR_H),
    existsAsync(BACKUP_DIR_A)
  ]);
  
  const sd = path.join(H, '02 - Session History', 'by-tool');
  const sc = {}; let total = 0;
  if (sdExists) {
    for (const t of TOOLS) {
      const td = path.join(sd, t);
      const n = await existsAsync(td) ? (await fsp.readdir(td)).filter(f => f.endsWith('.md')).length : 0;
      sc[t] = n; total += n;
    }
  }
  
  const skills = skillsDirExists ? (await fsp.readdir(path.join(A, '02 - Skills'))).filter(f => f.endsWith('.md')).map(f => {
    const { meta } = fm(read(`02 - Skills/${f}`, A) || '');
    return { name: f.replace('.md', ''), level: meta.mastery_level || 0, progress: meta.progress || 0, status: meta.status || 'Unknown' };
  }) : [];
  const dl = dlExists ? (await fsp.readdir(path.join(A, '06 - Daily Logs'))).filter(f => f.endsWith('.md')).length : 0;
  const pj = pjExists ? (await fsp.readdir(path.join(H, '03 - Projects'))).filter(f => f.endsWith('.md')).length : 0;
  const tn = tnExists ? (await fsp.readdir(path.join(H, '06 - Tool Notes'))).filter(f => f.endsWith('.md')).length : 0;
  const bkH = bkHExists ? (await fsp.readdir(BACKUP_DIR_H)).filter(f => f.endsWith('.md')).length : 0;
  const bkA = bkAExists ? (await fsp.readdir(BACKUP_DIR_A)).filter(f => f.endsWith('.md')).length : 0;

  const recentSessions = [];
  for (const t of TOOLS) {
    const td = path.join(sd, t);
    if (!(await existsAsync(td))) continue;
    const files = (await fsp.readdir(td)).filter(f => f.endsWith('.md')).slice(0, 3);
    for (const f of files) {
      try {
        const fp = path.join(td, f);
        const s = await fsp.stat(fp);
        recentSessions.push({ tool: t, filename: f, modified: s.mtime.toISOString() });
      } catch {}
    }
  }
  recentSessions.sort((a, b) => b.modified.localeCompare(a.modified));

  const response = {
    sessionCounts: sc, totalSessions: total, skills, dailyLogs: dl, projects: pj, toolNotes: tn,
    backups: bkH + bkA, recentSessions: recentSessions.slice(0, 5),
    vaultHistory: H, vaultAiOs: A
  };
  statsCache = response;
  statsCacheTime = Date.now();
  json(res, response);
}));

// ── Sessions ───────────────────────────────────────────────────────────
app.get('/api/sessions', safe(async (req, res) => {
  const filter = req.query.tool || 'all';
  const limit = parseInt(req.query.limit) || 200;
  // 15s TTL listing cache: the dashboard re-requests this constantly, and the
  // underlying scan (readdir + stat + 4KB head read per file) is not cheap.
  // bumpSessionSnapshot() invalidates on any vault write/remove/new-session.
  if (!sessionsListCache || Date.now() - sessionsListTime > SESSIONS_LIST_TTL) {
    const sd = path.join(H, '02 - Session History', 'by-tool');
    // Keep legacy session folders readable through the vault, but do not expose
    // retired tools in the active Cyber-Hub fleet selector.
    const allTools = [...TOOLS];
    const built = [];
    for (const t of allTools) {
      const td = path.join(sd, t);
      if (!(await existsAsync(td))) continue;
      const files = (await fsp.readdir(td)).filter(f => f.endsWith('.md'));
      for (const f of files) {
        try {
          const fp = path.join(td, f);
          const s = await fsp.stat(fp);
          // Head-only read: listings need frontmatter + summary line, not full transcripts
          const head = await readHeadAsync(fp, 4096);
          const { meta, body } = fm(head);
          const summaryMatch = body.match(/## Summary\s*\n\s*(.+)/);
          built.push({
            tool: t, path: `02 - Session History/by-tool/${t}/${f}`, filename: f,
            title: meta.title || f.replace('.md', ''), date: meta.date || '',
            modified: s.mtime.toISOString(), size: s.size,
            summary: summaryMatch ? summaryMatch[1].slice(0, 200) : ''
          });
        } catch { continue; }
      }
    }
    built.sort((a, b) => b.modified.localeCompare(a.modified));
    sessionsListCache = built;
    sessionsListTime = Date.now();
  }
  const sessions = filter === 'all' ? sessionsListCache : sessionsListCache.filter(s => s.tool === filter);
  json(res, sessions.slice(0, limit));
}));

app.get('/api/session/*', safe((req, res) => {
  const r = render(req.params[0]);
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.put('/api/session/*', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  backup(req.params[0]);
  write(req.params[0], req.body.content);
  json(res, { ok: true });
}));

app.delete('/api/session/*', safe((req, res) => {
  backup(req.params[0]);
  remove(req.params[0]) ? json(res, { ok: true }) : err(res, 'Not found', 404);
}));

app.post('/api/new-session', safe((req, res) => {
  const { tool, title, summary, transcript } = req.body;
  if (!tool || !TOOLS.includes(tool)) return err(res, 'Invalid tool');
  const now = new Date();
  const d = now.toISOString().slice(0, 10);
  const t = now.toTimeString().slice(0, 8).replace(/:/g, '-');
  const slug = (title || 'session').toLowerCase().replace(/[^a-z0-9]+/g, '_').slice(0, 60);
  const fn = `${d}_${t}_${tool}_${slug}.md`;
  const dir = path.join(H, '02 - Session History', 'by-tool', tool);
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, fn), [
    '---',
    `tags: [ai-session, manual, ${tool}]`,
    `tool: ${tool}`,
    `date: ${d}`,
    `session_id: manual-${Date.now()}`,
    `title: ${sanitize(title)}`,
    '---',
    '',
    `# ${title || 'Session'}`,
    '',
    `- **Tool:** ${tool}`,
    `- **Date:** ${now.toISOString().replace('T', ' ').slice(0, 19)}`,
    '',
    '## Summary',
    '',
    summary || '',
    '',
    '## Transcript / Notes',
    '',
    transcript || '',
    '',
    '---',
    '*Saved via Cyber-Hub*'
  ].join('\n'), 'utf-8');
  bumpSessionSnapshot();
  json(res, { ok: true, path: `02 - Session History/by-tool/${tool}/${fn}` });
}));

app.post('/api/duplicate-session', safe((req, res) => {
  const { path: src } = req.body;
  if (!src) return err(res, 'Source path required');
  const c = read(src); if (!c) return err(res, 'Source not found', 404);
  const now = new Date();
  const d = now.toISOString().slice(0, 10);
  const t = now.toTimeString().slice(0, 8).replace(/:/g, '-');
  const fn = path.basename(src).replace(/^\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}/, `${d}_${t}`);
  const tool = (src.match(/by-tool[/\\]([^/\\]+)[/\\]/) || [])[1] || 'opencode';
  const dir = path.join(H, '02 - Session History', 'by-tool', tool);
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, fn), c, 'utf-8');
  bumpSessionSnapshot();
  json(res, { ok: true });
}));

// ── Projects cache ───────────────────────────────────────────────────────
let projectsCache = null;
let projectsCacheTime = 0;
const PROJECTS_TTL = 60000;

// ── Projects ───────────────────────────────────────────────────────────
app.get('/api/projects', safe(async (_, res) => {
  const now = Date.now();
  if (projectsCache && now - projectsCacheTime < PROJECTS_TTL) {
    return json(res, projectsCache);
  }
  const p3 = await walkAsync('03 - Projects');
  const p7 = await walkAsync('07 - Projects');
  const all = [...p3];
  const p3Names = new Set(p3.map(f => f.name));
  for (const f of p7) {
    if (!p3Names.has(f.name)) all.push(f);
  }
  const projects = all.map(f => {
    const { meta, body } = fm(read(f.path) || '');
    return { ...f, meta, snippet: body.slice(0, 200) };
  });
  projectsCache = projects;
  projectsCacheTime = now;
  json(res, projects);
}));

app.get('/api/project/*', safe((req, res) => {
  const r = render(req.params[0]);
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.post('/api/project', safe((req, res) => {
  const { name, domain, tech, description } = req.body;
  if (!name || !name.trim()) return err(res, 'Project name required');
  const d = new Date().toISOString().slice(0, 10);
  write(`03 - Projects/${name.trim()}.md`, [
    '---',
    'tags: [project]',
    'status: Planning',
    `domain: ${domain || ''}`,
    `tech: [${(tech || '').split(',').map(t => `"${t.trim()}"`).join(', ')}]`,
    `date: ${d}`,
    '---',
    '',
    `# ${name.trim()}`,
    '',
    `**Status:** Planning | **Start:** ${d} | **Domain:** ${domain || 'TBD'}`,
    '',
    '## Overview',
    '',
    description || '',
    '',
    '## Skills Demonstrated',
    '',
    '- [ ]',
    '',
    '## What I Learned',
    '',
    '-'
  ].join('\n'));
  projectsCache = null; // Invalidate cache
  json(res, { ok: true });
}));

app.put('/api/project/*', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  backup(req.params[0]);
  write(req.params[0], req.body.content);
  projectsCache = null; // Invalidate cache
  json(res, { ok: true });
}));

app.delete('/api/project/*', safe((req, res) => {
  backup(req.params[0]);
  remove(req.params[0]) ? json(res, { ok: true }) : err(res, 'Not found', 404);
  projectsCache = null; // Invalidate cache
}));

// ── Daily Logs ─────────────────────────────────────────────────────────
app.get('/api/daily-logs', safe(async (_, res) => {
  const prefix = '06 - Daily Logs/';
  json(res, (await walkAsync('06 - Daily Logs', '.md', 0, A)).map(f => ({
    ...f, path: prefix + f.name
  })));
}));

app.get('/api/daily-log/:date', safe((req, res) => {
  const r = render(`06 - Daily Logs/${req.params.date}.md`, A);
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.post('/api/daily-log', safe((req, res) => {
  const { date, content } = req.body;
  if (!date || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return err(res, 'Invalid date format (YYYY-MM-DD)');
  write(`06 - Daily Logs/${date}.md`, content || `# ${date}\n\n## What I did\n\n## What I learned\n\n## Tomorrow\n`, A);
  json(res, { ok: true });
}));

app.put('/api/daily-log/:date', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  const rel = `06 - Daily Logs/${req.params.date}.md`;
  backup(rel, A);
  write(rel, req.body.content, A);
  json(res, { ok: true });
}));

app.delete('/api/daily-log/:date', safe((req, res) => {
  const rel = `06 - Daily Logs/${req.params.date}.md`;
  backup(rel, A);
  remove(rel, A) ? json(res, { ok: true }) : err(res, 'Not found', 404);
}));

// ── Conversation Capture (merged from AI-OS Dashboard) ────────────────
app.post('/api/conversations', safe((req, res) => {
  const { tool, domain, question, answer } = req.body;
  if (!question || !tool) return err(res, 'Tool and question required');
  const d = new Date().toISOString().slice(0, 10);
  const t = new Date().toTimeString().slice(0, 5);
  const safeQ = sanitize(String(question)).replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_').slice(0, 50);
  const fn = `${d}_${String(tool).toLowerCase()}_${safeQ}.md`;
  const rel = `04 - AI Conversations/${fn}`;
  const domainTag = String(domain || 'general').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
  write(rel, [
    '---',
    `aliases: [auto-${String(tool).toLowerCase()}]`,
    `tags: [auto-captured, ai-conversation, ${domainTag}]`,
    `tool: ${tool}`,
    `domain: ${domain || ''}`,
    `date: ${d}`,
    `time: ${t}`,
    '---',
    '',
    `# AI Conversation: ${question}`,
    '',
    `**Tool:** ${tool}`,
    `**Domain:** ${domain || 'TBD'}`,
    `**Date:** ${d} ${t}`,
    '',
    '---',
    '',
    '## Question/Topic',
    '',
    question,
    '',
    '## Response',
    '',
    answer || '',
    '',
    '## Key Takeaways',
    '',
    '- [ ] ',
    '- [ ] ',
    '- [ ] ',
    '',
    '---',
    '*Captured via Cyber-Hub*'
  ].join('\n'), A);
  json(res, { ok: true, path: rel });
}));

// ── Learning Session (merged from AI-OS Dashboard) ────────────────────
app.post('/api/learning-session', safe(async (req, res) => {
  const { domain, focus, duration, didWhat, progressUpdate, levelUpdate } = req.body;
  if (!domain || !focus) return err(res, 'Domain and focus required');
  const d = new Date().toISOString().slice(0, 10);
  const t = new Date().toTimeString().slice(0, 5);
  const safeFocus = sanitize(String(focus)).replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_').slice(0, 30);
  const safeDomain = sanitize(String(domain)).replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_');
  const fn = `${d}_session_${safeDomain}_${safeFocus}.md`;
  const rel = `06 - Daily Logs/${fn}`;
  write(rel, [
    '---',
    'aliases: [session-' + String(focus).toLowerCase().replace(/\s+/g, '-') + ']',
    'tags: [learning, session, ' + String(domain).toLowerCase().replace(/\s+/g, '') + ']',
    `date: ${d}`,
    `time: ${t}`,
    '---',
    '',
    `# 📚 Learning Session: ${focus}`,
    '',
    '## 📋 Session Info',
    '',
    `**Date:** ${d}`,
    `**Time:** ${t}`,
    `**Domain:** ${domain}`,
    `**Focus Area:** ${focus}`,
    `**Duration:** ${duration || ''}`,
    '',
    '---',
    '',
    '## 🎯 Learning Objectives',
    '',
    '- [x] Practice and implement ' + focus,
    '- [ ] Document key concepts and takeaways',
    '',
    '## 📚 What I Learned & Did',
    '',
    '1. **Applied Practice:** ' + (didWhat || ''),
    '',
    '## 💻 Practice Done',
    '',
    '- Hands-on implementation of ' + focus + '.',
    '- Tested code and verified outputs.',
    '',
    '---',
    '*Logged via Cyber-Hub*'
  ].join('\n'), A);
  if (progressUpdate !== undefined || levelUpdate !== undefined) {
    const rawDom = String(domain).trim();
    const skillRel = `02 - Skills/${rawDom}.md`;
    const skillRelSlug = `02 - Skills/${safeDomain}.md`;
    const c = read(skillRel, A) || read(skillRelSlug, A);
    const usedRel = read(skillRel, A) ? skillRel : skillRelSlug;
    if (c && usedRel) {
      backup(usedRel, A);
      let updated = c;
      if (levelUpdate !== undefined) {
        updated = updated.replace(/mastery_level:\s*\S+/, `mastery_level: ${Math.min(6, Math.max(1, parseInt(levelUpdate) || 1))}`);
      }
      if (progressUpdate !== undefined) {
        updated = updated.replace(/progress:\s*\S+/, `progress: ${Math.min(100, Math.max(0, parseInt(progressUpdate) || 0))}`);
      }
      updated = updated.replace(/status:\s*[^\n]*/, `status: ${parseInt(progressUpdate || 0) >= 100 ? 'Completed' : 'In Progress'}`);
      write(usedRel, updated, A);
    }
  }
  const boardSync = await syncBoardFromSkills();
  json(res, { ok: true, path: rel, boardSync });
}));

// ── Skills cache ─────────────────────────────────────────────────────────
let skillsCache = null;
let skillsCacheTime = 0;
const SKILLS_TTL = 60000;

// ── Skills ─────────────────────────────────────────────────────────────
app.get('/api/skills', safe(async (_, res) => {
  const now = Date.now();
  if (skillsCache && now - skillsCacheTime < SKILLS_TTL) {
    return json(res, skillsCache);
  }
  const skills = (await walkAsync('02 - Skills', '.md', 0, A)).map(f => {
    const { meta, body } = fm(read(path.join('02 - Skills', f.name), A) || '');
    return { ...f, meta, body: body.slice(0, 500) };
  });
  skillsCache = skills;
  skillsCacheTime = now;
  json(res, skills);
}));

app.get('/api/skill/:name', safe((req, res) => {
  const r = render(`02 - Skills/${req.params.name}.md`, A);
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.put('/api/skill/:name', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  const rel = `02 - Skills/${req.params.name}.md`;
  backup(rel, A);
  write(rel, req.body.content, A);
  skillsCache = null; // Invalidate cache
  json(res, { ok: true });
}));

app.put('/api/skill/:name/mastery', safe(async (req, res) => {
  const { level, progress, status } = req.body;
  const rel = `02 - Skills/${req.params.name}.md`;
  const c = read(rel, A); if (!c) return err(res, 'Not found', 404);
  backup(rel, A);
  let updated = c;
  if (level !== undefined) {
    updated = updated.replace(/mastery_level:\s*\S+/, `mastery_level: ${Math.min(6, Math.max(1, parseInt(level) || 1))}`);
  }
  if (progress !== undefined) {
    updated = updated.replace(/progress:\s*\S+/, `progress: ${Math.min(100, Math.max(0, parseInt(progress) || 0))}`);
  }
  if (status !== undefined) {
    updated = updated.replace(/status:\s*[^\n]*/, `status: ${sanitize(status)}`);
  }
  write(rel, updated, A);
  skillsCache = null; // Invalidate cache
  const boardSync = await syncBoardFromSkills();
  json(res, { ok: true, boardSync });
}));

// ── Sync files ─────────────────────────────────────────────────────────
app.get('/api/persistent-memory', safe((_, res) => {
  const r = render('08 - Cross-Tool Sync/PERSISTENT_MEMORY.md');
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.put('/api/persistent-memory', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  backup('08 - Cross-Tool Sync/PERSISTENT_MEMORY.md');
  write('08 - Cross-Tool Sync/PERSISTENT_MEMORY.md', req.body.content);
  json(res, { ok: true });
}));

app.get('/api/latest-context', safe((_, res) => {
  const r = render('08 - Cross-Tool Sync/LATEST_CONTEXT.md');
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.put('/api/latest-context', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  backup('08 - Cross-Tool Sync/LATEST_CONTEXT.md');
  write('08 - Cross-Tool Sync/LATEST_CONTEXT.md', req.body.content);
  json(res, { ok: true });
}));

// ── Tool Notes ─────────────────────────────────────────────────────────
app.get('/api/tool-notes', safe(async (_, res) => json(res, await walkAsync('06 - Tool Notes'))));

app.get('/api/tool-note/:name', safe((req, res) => {
  const r = render(`06 - Tool Notes/${req.params.name}.md`);
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.put('/api/tool-note/:name', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  const rel = `06 - Tool Notes/${req.params.name}.md`;
  backup(rel); write(rel, req.body.content);
  json(res, { ok: true });
}));

app.delete('/api/tool-note/:name', safe((req, res) => {
  const rel = `06 - Tool Notes/${req.params.name}.md`;
  backup(rel);
  remove(rel) ? json(res, { ok: true }) : err(res, 'Not found', 404);
}));

// ── Learning Paths ─────────────────────────────────────────────────────
// ?full=1 returns every path's rendered content in ONE response, so the
// Learning view no longer fires N+1 requests (one per path) on open.
let learningPathsCache = null;
let learningPathsCacheTime = 0;
const LEARNING_PATHS_TTL = 30000;
app.get('/api/learning-paths', safe(async (req, res) => {
  const files = await walkAsync('01 - Learning Paths', '.md', 0, A);
  if (req.query.full === '1' || req.query.full === 'true') {
    const now = Date.now();
    if (learningPathsCache && now - learningPathsCacheTime < LEARNING_PATHS_TTL) {
      return json(res, learningPathsCache);
    }
    const full = files.map(f => {
      const r = render(path.join('01 - Learning Paths', f.name), A);
      return r ? { ...f, meta: r.meta, raw: r.raw, html: r.html } : { ...f, meta: {}, raw: '', html: '' };
    });
    learningPathsCache = full;
    learningPathsCacheTime = now;
    return json(res, full);
  }
  json(res, files);
}));

app.get('/api/learning-path/:name', safe((req, res) => {
  const r = render(`01 - Learning Paths/${req.params.name}.md`, A);
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.put('/api/learning-path/:name', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  const rel = `01 - Learning Paths/${req.params.name}.md`;
  backup(rel, A);
  write(rel, req.body.content, A);

  // Auto-sync skill progress % if matching skill exists
  const taskMatches = req.body.content.match(/^\s*-\s*\[[ xX]\]/gm) || [];
  const checkedMatches = req.body.content.match(/^\s*-\s*\[[xX]\]/gm) || [];
  if (taskMatches.length > 0) {
    const progressPct = Math.round((checkedMatches.length / taskMatches.length) * 100);
    const skillNameMap = {
      '3D Web Mastery Path': '3D Web & Animation',
      'Agentic AI Mastery Path': 'Agentic AI',
      'App Development Mastery Path': 'App Development',
      'Blockchain Mastery Path': 'Blockchain',
      'Cybersecurity Mastery Path': 'Cybersecurity',
      'Fullstack Mastery Path': 'Fullstack Development',
      'Generative AI Mastery Path': 'Generative AI',
      'Graphic Design Mastery Path': 'Graphic Design',
      'Machine Learning Mastery Path': 'Machine Learning',
      'Motion Graphics Mastery Path': 'Motion Graphics',
      'Parallax & Smooth Scroll Mastery Path': 'Parallax & Smooth Scroll',
      'Web Design Mastery Path': 'Web Design'
    };
    const skillName = skillNameMap[req.params.name];
    if (skillName) {
      const skillRel = `02 - Skills/${skillName}.md`;
      const sc = read(skillRel, A);
      if (sc) {
        let updated = sc.replace(/progress:\s*\S+/, `progress: ${progressPct}`);
        if (progressPct >= 100) {
          updated = updated.replace(/status:\s*[^\n]*/, 'status: Completed');
        }
        write(skillRel, updated, A);
      }
    }
  }
  json(res, { ok: true });
}));

// ── Conversations ──────────────────────────────────────────────────────
app.get('/api/conversations', safe(async (_, res) => {
  json(res, await walkAsync('04 - AI Conversations', '.md', 0, A));
}));

// ── Configs ────────────────────────────────────────────────────────────
app.get('/api/configs', safe(async (_, res) => {
  json(res, await walkAsync('01 - Configs & Settings', '.md', 0, H));
}));

// ── Vault tree ─────────────────────────────────────────────────────────
app.get('/api/vault-tree', safe(async (req, res) => {
  const vkey = req.query.vault === 'ai-os' ? 'ai-os' : 'history';
  const vault = VAULTS[vkey];
  const tree = async (dir, depth = 0) => {
    if (!(await existsAsync(dir)) || depth > 3) return [];
    let entries;
    try { entries = await fsp.readdir(dir, { withFileTypes: true }); } catch { return []; }
    const results = await Promise.all(entries.filter(d => !d.name.startsWith('.')).map(async d => {
      const fp = path.join(dir, d.name);
      try {
        const entry = { name: d.name, isDir: d.isDirectory() };
        if (d.isDirectory()) entry.children = await tree(fp, depth + 1);
        else { const s = await fsp.stat(fp); entry.size = s.size; entry.modified = s.mtime.toISOString(); }
        return entry;
      } catch { return null; }
    }));
    return results.filter(Boolean);
  };
  json(res, await tree(vault));
}));

// ── Backups ────────────────────────────────────────────────────────────
app.get('/api/backups', safe(async (req, res) => {
  const vkey = req.query.vault === 'ai-os' ? 'ai-os' : 'history';
  const dir = vkey === 'ai-os' ? BACKUP_DIR_A : BACKUP_DIR_H;
  if (!(await existsAsync(dir))) return json(res, []);
  const files = (await fsp.readdir(dir)).filter(f => f.endsWith('.md'));
  const results = [];
  for (const f of files) {
    try {
      const s = await fsp.stat(path.join(dir, f));
      results.push({ name: f, size: s.size, modified: s.mtime.toISOString(), vault: vkey });
    } catch {}
  }
  json(res, results.sort((a, b) => b.modified.localeCompare(a.modified)).slice(0, 100));
}));

app.get('/api/backup/:name', safe(async (req, res) => {
  const name = req.params.name;
  // Search both backup dirs, but only after safePath confirms the name cannot
  // escape its directory (blocks ../.. traversal).
  for (const dir of [BACKUP_DIR_H, BACKUP_DIR_A]) {
    if (!safePath(name, dir)) continue;
    const f = path.join(dir, name);
    if (!(await existsAsync(f))) continue;
    const c = await fsp.readFile(f, 'utf-8');
    return json(res, { raw: c, html: marked(c) });
  }
  err(res, 'Not found', 404);
}));

// ── Timeline ───────────────────────────────────────────────────────────
app.get('/api/timeline', safe(async (req, res) => {
  const limit = parseInt(req.query.limit) || 50;
  const all = [];
  const scan = async (dir, vault, vaultKey) => {
    if (!(await existsAsync(dir))) return;
    const walkFn = async (d) => {
      let entries;
      try { entries = await fsp.readdir(d, { withFileTypes: true }); } catch { return; }
      for (const ent of entries) {
        if (ent.name.startsWith('.')) continue;
        const fp = path.join(d, ent.name);
        try {
          if (ent.isDirectory()) { await walkFn(fp); continue; }
          if (!ent.name.endsWith('.md')) continue;
          const s = await fsp.stat(fp);
          // Head-only: timeline cards need frontmatter only, never the body
          const { meta } = fm(await readHeadAsync(fp, 2048));
          all.push({
            name: ent.name, path: path.relative(vault, fp).replace(/\\/g, '/'),
            vault: vaultKey, modified: s.mtime.toISOString(), size: s.size,
            title: meta.title || ent.name.replace('.md', ''),
            tags: meta.tags || [], date: meta.date || s.mtime.toISOString().slice(0, 10)
          });
        } catch { continue; }
      }
    };
    await walkFn(dir);
  };
  await Promise.all([
    scan(path.join(H, '02 - Session History'), H, 'history'),
    scan(path.join(A, '06 - Daily Logs'), A, 'ai-os'),
    scan(path.join(H, '03 - Projects'), H, 'history'),
    scan(path.join(A, '02 - Skills'), A, 'ai-os')
  ]);
  json(res, all.sort((a, b) => b.modified.localeCompare(a.modified)).slice(0, limit));
}));

// ── Recent activity ────────────────────────────────────────────────────
app.get('/api/recent', safe(async (req, res) => {
  const limit = parseInt(req.query.limit) || 20;
  const all = [];
  const scan = async (dir, vault, prefix) => {
    if (!(await existsAsync(dir))) return;
    const walkFn = async (d) => {
      let entries;
      try { entries = await fsp.readdir(d, { withFileTypes: true }); } catch { return; }
      for (const ent of entries) {
        if (ent.name.startsWith('.')) continue;
        const fp = path.join(d, ent.name);
        try {
          if (ent.isDirectory()) { await walkFn(fp); continue; }
          if (!ent.name.endsWith('.md')) continue;
          const s = await fsp.stat(fp);
          all.push({ name: ent.name, path: path.relative(vault, fp).replace(/\\/g, '/'), vault: prefix, modified: s.mtime.toISOString(), size: s.size });
        } catch { continue; }
      }
    };
    await walkFn(dir);
  };
  await Promise.all([scan(H, H, 'history'), scan(A, A, 'ai-os')]);
  json(res, all.sort((a, b) => b.modified.localeCompare(a.modified)).slice(0, limit));
}));

// ── Generic file CRUD ──────────────────────────────────────────────────
app.get('/api/file/*', safe((req, res) => {
  const v = vaultFor(req.query.vault);
  if (!safePath(req.params[0], v)) return err(res, 'Invalid path', 403);
  const r = render(req.params[0], v);
  r ? json(res, r) : err(res, 'Not found', 404);
}));

app.put('/api/file/*', safe((req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  const v = vaultFor(req.body.vault);
  if (!safePath(req.params[0], v)) return err(res, 'Invalid path', 403);
  backup(req.params[0], v);
  write(req.params[0], req.body.content, v);
  json(res, { ok: true });
}));

app.post('/api/file', safe((req, res) => {
  const { path: fp, content, vault } = req.body;
  if (!fp || content === undefined || content === null) return err(res, 'Path and content required');
  const v = vaultFor(vault);
  if (!safePath(fp, v)) return err(res, 'Invalid path', 403);
  write(fp, content, v);
  json(res, { ok: true });
}));

app.delete('/api/file/*', safe((req, res) => {
  const v = vaultFor(req.query.vault);
  if (!safePath(req.params[0], v)) return err(res, 'Invalid path', 403);
  backup(req.params[0], v);
  remove(req.params[0], v) ? json(res, { ok: true }) : err(res, 'Not found', 404);
}));

// ── Search ─────────────────────────────────────────────────────────────
// Async + chunked so one slow disk read never blocks the event loop, plus a
// 5s TTL cache since typing in the search box hammers the same directories.
const SEARCH_CACHE = new Map();
const SEARCH_TTL = 5000;
const SEARCH_MAX_FILE = 512 * 1024; // skip huge transcripts — not worth the block
// Length of a leading frontmatter block (--- ... ---), so search can skip it
const fmLen = c => {
  const m = c.match(/^---\r?\n[\s\S]*?\r?\n---/);
  return m ? m[0].length : 0;
};
app.get('/api/search', safe(async (req, res) => {
  const q = (req.query.q || '').trim();
  if (!q || q.length < 2) return json(res, []);
  const cacheKey = q.toLowerCase();
  const now = Date.now();
  const cached = SEARCH_CACHE.get(cacheKey);
  if (cached && now - cached.t < SEARCH_TTL) return json(res, cached.v);
  const ql = cacheKey;
  const results = [];
  const skipDirs = new Set(['backups', '.backups', 'node_modules']);
  const searchDir = async (dir, vault, vaultKey) => {
    if (!(await existsAsync(dir))) return;
    const walkFn = async (d) => {
      let entries;
      try { entries = await fsp.readdir(d, { withFileTypes: true }); } catch { return; }
      for (const ent of entries) {
        if (ent.name.startsWith('.')) continue;
        const fp = path.join(d, ent.name);
        try {
          if (ent.isDirectory()) {
            if (skipDirs.has(ent.name)) continue;
            await walkFn(fp);
            continue;
          }
          if (!ent.name.endsWith('.md')) continue;
          // Skip huge transcripts — the grep-style snippet isn't worth blocking on
          let sz = 0;
          try { sz = (await fsp.stat(fp)).size; } catch { continue; }
          if (sz > SEARCH_MAX_FILE) continue;
          // Strip frontmatter so metadata like tags/aliases doesn't pollute matches
          const c = await fsp.readFile(fp, 'utf-8');
          const body = fmLen(c) ? c.slice(fmLen(c)) : c;
          const cl = body.toLowerCase();
          if (cl.includes(ql)) {
            const i = cl.indexOf(ql);
            const start = Math.max(0, i - 50);
            const end = Math.min(body.length, i + q.length + 50);
            let snippet = body.slice(start, end).replace(/\n/g, ' ').trim();
            if (start > 0) snippet = '...' + snippet;
            if (end < body.length) snippet = snippet + '...';
            results.push({
              path: path.relative(vault, fp).replace(/\\/g, '/'),
              name: ent.name, snippet, vault: vaultKey,
              score: (cl.match(new RegExp(ql.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'g')) || []).length
            });
          }
          // Yield to the event loop between files so concurrent API calls stay snappy
          if ((results.length & 15) === 0) await new Promise(r => setImmediate(r));
        } catch { continue; }
      }
    };
    await walkFn(dir);
  };
  await Promise.all([searchDir(H, H, 'history'), searchDir(A, A, 'ai-os')]);
  const sorted = results.sort((a, b) => b.score - a.score).slice(0, 50);
  if (SEARCH_CACHE.size > 60) { for (const k of SEARCH_CACHE.keys()) { SEARCH_CACHE.delete(k); if (SEARCH_CACHE.size <= 30) break; } }
  SEARCH_CACHE.set(cacheKey, { t: now, v: sorted });
  json(res, sorted);
}));

// ── Scratch pad ────────────────────────────────────────────────────────
app.get('/api/scratch', safe(async (_, res) => {
  const scratchExists = await existsAsync(SCRATCH);
  json(res, { raw: scratchExists ? await fsp.readFile(SCRATCH, 'utf-8') : '# Scratch Pad\n\nQuick notes that auto-save here.\n' });
}));

app.put('/api/scratch', safe(async (req, res) => {
  if (typeof req.body.content !== 'string') return err(res, 'Content must be a string');
  await fsp.mkdir(path.dirname(SCRATCH), { recursive: true });
  await fsp.writeFile(SCRATCH, req.body.content, 'utf-8');
  json(res, { ok: true });
}));

// ── Batch operations ───────────────────────────────────────────────────
app.post('/api/batch', safe((req, res) => {
  const { operations } = req.body;
  if (!Array.isArray(operations)) return err(res, 'Operations array required');
  const results = [];
  for (const op of operations.slice(0, 10)) {
    try {
      const v = vaultFor(op.vault);
      if (op.action === 'read') {
        const c = read(op.path, v);
        results.push({ path: op.path, ok: !!c, content: c });
      } else if (op.action === 'write') {
        write(op.path, op.content, v);
        results.push({ path: op.path, ok: true });
      } else if (op.action === 'delete') {
        backup(op.path, v);
        results.push({ path: op.path, ok: remove(op.path, v) });
      } else {
        results.push({ path: op.path, ok: false, error: 'Unknown action' });
      }
    } catch (e) {
      results.push({ path: op.path, ok: false, error: e.message });
    }
  }
  json(res, { results });
}));


// ── Learning Progress (aggregated skill stats) ────────────────────────
app.get('/api/learning-progress', safe(async (_, res) => {
  const skillsDir = path.join(A, '02 - Skills');
  if (!(await existsAsync(skillsDir))) return json(res, { skills: [], averageLevel: 0, averageProgress: 0, totalSkills: 0 });
  const skills = (await fsp.readdir(skillsDir)).filter(f => f.endsWith('.md')).map(f => {
    const { meta } = fm(read(`02 - Skills/${f}`, A) || '');
    return {
      name: f.replace('.md', ''),
      level: parseInt(meta.mastery_level) || 0,
      progress: parseInt(meta.progress) || 0,
      status: meta.status || 'Unknown',
      domain: meta.domain || ''
    };
  });
  const total = skills.length;
  const avgLevel = total ? (skills.reduce((s, sk) => s + sk.level, 0) / total).toFixed(1) : 0;
  const avgProgress = total ? Math.round(skills.reduce((s, sk) => s + sk.progress, 0) / total) : 0;
  const completed = skills.filter(s => s.status === 'Completed').length;
  const inProgress = skills.filter(s => s.status === 'In Progress').length;
  json(res, { skills, averageLevel: parseFloat(avgLevel), averageProgress: avgProgress, totalSkills: total, completed, inProgress });
}));

// ── Batch Learning Sessions ───────────────────────────────────────────
app.post('/api/batch-learning', safe((req, res) => {
  const { sessions } = req.body;
  if (!Array.isArray(sessions)) return err(res, 'Sessions array required');
  const results = [];
  for (const s of sessions.slice(0, 5)) {
    try {
      if (!s.domain || !s.focus) { results.push({ ok: false, error: 'Missing domain or focus' }); continue; }
      const d = new Date().toISOString().slice(0, 10);
      const t = new Date().toTimeString().slice(0, 5);
      const safeFocus = sanitize(String(s.focus)).replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_').slice(0, 30);
      const safeDomain = sanitize(String(s.domain)).replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_');
      const fn = `${d}_session_${safeDomain}_${safeFocus}.md`;
      const rel = `06 - Daily Logs/${fn}`;
      write(rel, [
        '---', 'tags: [learning, session, ' + String(s.domain).toLowerCase().replace(/\s+/g, '') + ']',
        `date: ${d}`, `time: ${t}`, '---', '',
        `# Learning Session: ${s.focus}`, '', `**Domain:** ${s.domain}`, `**Focus:** ${s.focus}`,
        `**Duration:** ${s.duration || ''}`, '',
        '## What I Did', '', s.didWhat || '', '', '---', '*Logged via Cyber-Hub batch*'
      ].join('\n'), A);
      results.push({ ok: true, path: rel });
    } catch (e) { results.push({ ok: false, error: e.message }); }
  }
  json(res, { results });
}));

// ── Project Board ↔ Skills sync ───────────────────────────────────────
const BOARD_REL = '07 - Projects/Project Board.md';
const DOMAIN_TAG_TO_SKILL = {
  fullstack: 'Fullstack Development', agentic: 'Agentic AI', ml: 'Machine Learning',
  blockchain: 'Blockchain', cyber: 'Cybersecurity', genai: 'Generative AI',
  webdesign: 'Web Design', appdev: 'App Development', '3dweb': '3D Web & Animation',
  motion: 'Motion Graphics', parallax: 'Parallax & Smooth Scroll', design: 'Graphic Design'
};
const asciiBar = pct => { const f = Math.max(0, Math.min(10, Math.round(pct / 10))); return '▓'.repeat(f) + '░'.repeat(10 - f); };

const skillsIndex = async () => {
  const dir = path.join(A, '02 - Skills');
  const idx = {};
  if (!(await existsAsync(dir))) return idx;
  const files = (await fsp.readdir(dir)).filter(x => x.endsWith('.md'));
  for (const f of files) {
    const { meta } = fm(read(`02 - Skills/${f}`, A) || '');
    idx[f.replace('.md', '').toLowerCase()] = {
      name: f.replace('.md', ''),
      level: parseInt(meta.mastery_level) || 0,
      progress: parseInt(meta.progress) || 0
    };
  }
  return idx;
};

// Rewrites #pN/#LN tags + ASCII bars on board cards from live skill frontmatter.
const syncBoardFromSkills = async () => {
  const report = { changed: false, updated: [] };
  const boardRaw = read(BOARD_REL);
  if (!boardRaw) return report;
  const skills = await skillsIndex();
  const lines = boardRaw.split('\n');
  let skill = null; // skill bound to the current card (for its sub-line bar)
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (line.startsWith('## ')) { skill = null; continue; }
    const card = line.match(/^- \[[ xX]\] (.*)$/);
    if (card) {
      skill = null;
      // Bind a skill: wikilink to a skill note, else domain tag → skill name
      const link = (card[1].match(/\[\[([^\]|]+)/) || [])[1];
      const bound = (link && skills[link.trim().toLowerCase()]) ||
        (DOMAIN_TAG_TO_SKILL[(card[1].match(/#([a-z0-9]+)/g) || []).map(t => t.slice(1)).find(t => DOMAIN_TAG_TO_SKILL[t])] && skills[DOMAIN_TAG_TO_SKILL[(card[1].match(/#([a-z0-9]+)/g) || []).map(t => t.slice(1)).find(t => DOMAIN_TAG_TO_SKILL[t])].toLowerCase()]);
      if (!bound) continue;
      skill = bound;
      const oldP = parseInt((card[1].match(/#p(\d+)/) || [])[1]);
      const oldL = parseInt((card[1].match(/#L(\d+)/) || [])[1]);
      if (oldP === bound.progress && oldL === bound.level) continue;
      let nl = line;
      if (!isNaN(oldP)) nl = nl.replace(/#p\d+/, `#p${bound.progress}`);
      if (!isNaN(oldL)) nl = nl.replace(/#L\d+/, `#L${bound.level}`);
      if (nl !== line) { lines[i] = nl; report.changed = true; report.updated.push({ card: card[1].replace(/\[\[[^\]]+\]\]/, '').replace(/\*\*/g, '').trim().slice(0, 40), skill: bound.name, from: isNaN(oldP) ? null : oldP, to: bound.progress }); }
      continue;
    }
    if (skill && /^\s+-/.test(line)) {
      const sub = line.replace(/[`']+[▓░]+[`']+\s*\d+%/, '`' + asciiBar(skill.progress) + '` ' + skill.progress + '%');
      if (sub !== line) { lines[i] = sub; report.changed = true; }
    }
  }
  if (report.changed) { backup(BOARD_REL); write(BOARD_REL, lines.join('\n')); }
  return report;
};

app.get('/api/board', safe((_, res) => {
  const raw = read(BOARD_REL);
  if (!raw) return err(res, 'Board not found', 404);
  const lanes = [];
  let cur = null;
  for (const line of raw.split('\n')) {
    const h = line.match(/^## (.+)$/);
    if (h) { cur = { lane: h[1].trim(), cards: [] }; lanes.push(cur); continue; }
    const card = line.match(/^- \[[ xX]\] (.*)$/);
    if (card && cur) cur.cards.push(card[1].replace(/\[\[([^|\]]+)\|?[^\]]*\]\]/, '$1').replace(/\*\*/g, '').trim());
  }
  json(res, { lanes, raw });
}));

app.post('/api/board/sync', safe(async (_, res) => {
  json(res, await syncBoardFromSkills());
}));

// ── API 404 ────────────────────────────────────────────────────────────
// NOTE: res.json() ignores extra args, so json(res, {...}, 404) used to emit
// HTTP 200 with an error body - clients could not detect failures by status.
app.use('/api', (_, res) => err(res, 'Not found', 404));

// ── API error handler ──────────────────────────────────────────────────
// Last-resort safety net: anything that throws past route-level try/catch
// returns structured JSON instead of Express's HTML error page.
// eslint-disable-next-line no-unused-vars
app.use('/api', (e, req, res, next) => {
  // A malformed JSON body is a client error, not a server fault.
  if (e && (e.type === 'entity.parse.failed' || e.status === 400 || e.statusCode === 400)) {
    if (!res.headersSent) return err(res, 'Invalid JSON body', 400);
    return;
  }
  console.error('  \x1b[31mUNHANDLED\x1b[0m', req.path, '-', e.message);
  if (!res.headersSent) err(res, 'Internal server error', 500);
});

// ── AI-OS Dashboard Routes (merged into Cyber-Hub on port 7777) ────────
// These routes were previously on port 3000; now served from Cyber-Hub.
// Paths prefixed with /aios/ to avoid conflicts with existing /api/* routes.
const AIOS_BASE = '/aios';

// GET /aios/api/skills — cached skill list (was /api/skills on port 3000)
app.get(`${AIOS_BASE}/api/skills`, safe(async (_, res) => {
  const skillsDir = path.join(A, '02 - Skills');
  if (!(await existsAsync(skillsDir))) return err(res, 'Skills directory not found', 404);
  const files = (await fsp.readdir(skillsDir)).filter(f => f.endsWith('.md'));
  const skills = files.map(f => {
    const { meta } = fm(read(`02 - Skills/${f}`, A) || '');
    return { filename: f, name: f.replace('.md', ''), level: meta.mastery_level || 1,
      progress: meta.progress || 0, status: meta.status || 'In Progress',
      achieved_date: meta.achieved_date || '' };
  });
  json(res, skills);
}));

// GET /aios/api/status — aggregated stats (was /api/status on port 3000)
app.get(`${AIOS_BASE}/api/status`, safe(async (_, res) => {
  const [skillsFiles, convsFiles, logsFiles] = await Promise.all([
    existsAsync(SKILLS_DIR) ? fsp.readdir(SKILLS_DIR).then(f => f.filter(x => x.endsWith('.md'))) : Promise.resolve([]),
    existsAsync(CONVERSATIONS_DIR) ? fsp.readdir(CONVERSATIONS_DIR).then(f => f.filter(x => x.endsWith('.md'))) : Promise.resolve([]),
    existsAsync(LOGS_DIR) ? fsp.readdir(LOGS_DIR).then(f => f.filter(x => x.endsWith('.md'))) : Promise.resolve([])
  ]);
  let totalLevel = 0, completedSkills = 0;
  for (const f of skillsFiles) {
    const { meta } = fm(read(`02 - Skills/${f}`, A) || '');
    totalLevel += (Number(meta.mastery_level) || 1);
    if (meta.status === 'Completed' || Number(meta.progress) >= 100) completedSkills++;
  }
  const avgLevel = skillsFiles.length ? (totalLevel / skillsFiles.length).toFixed(1) : 0;
  json(res, {
    totalSkills: skillsFiles.length, avgLevel: Number(avgLevel),
    activeSkills: skillsFiles.length - completedSkills, completedSkills,
    totalConversations: convsFiles.length, totalLogs: logsFiles.length,
    vaultPath: A, skillsDir: SKILLS_DIR, conversationsDir: CONVERSATIONS_DIR, logsDir: LOGS_DIR
  });
}));

// POST /aios/api/skills/update — update skill mastery (was /api/skills/update)
app.post(`${AIOS_BASE}/api/skills/update`, safe(async (req, res) => {
  const { filename, level, progress, status, criteria } = req.body || {};
  if (!filename) return err(res, 'Filename required', 400);
  const filePath = path.join(SKILLS_DIR, filename);
  if (!exists(filePath)) return err(res, 'Skill file not found', 404);
  const content = read(`02 - Skills/${filename}`, A) || '';
  const { meta } = fm(content);
  const currentLevel = Number(meta.mastery_level) || 1;
  const currentProgress = Number(meta.progress) || 0;
  let updated = content;
  if (level !== undefined) updated = updated.replace(/mastery_level:\s*\S+/, `mastery_level: ${Math.min(6, Math.max(1, parseInt(level) || 1))}`);
  if (progress !== undefined) updated = updated.replace(/progress:\s*\S+/, `progress: ${Math.min(100, Math.max(0, parseInt(progress) || 0))}`);
  const newStatus = parseInt(progress) >= 100 ? 'Completed' : (status || 'In Progress');
  updated = updated.replace(/status:\s*\w+(\s+\w+)*/, `status: ${newStatus}`);
  const dateStr = new Date().toISOString().split('T')[0];
  if (parseInt(level) > currentLevel) updated = updated.replace(/achieved_date:\s*.*(\r?\n)/, `achieved_date: ${dateStr}$1`);
  write(`02 - Skills/${filename}`, updated, A);
  fileCache.delete(filePath);
  // Create progress log
  if (exists(LOGS_DIR)) {
    const ts = new Date().toLocaleTimeString('en-US', { hour12: false }).substring(0, 5).replace(':', '-');
    const logPath = path.join(LOGS_DIR, `${dateStr}_update_${filename}`);
    const bar = pct => '[' + '#'.repeat(Math.floor(pct / 10)) + '.'.repeat(10 - Math.floor(pct / 10)) + ']';
    const skillName = filename.replace('.md', '');
    write(`06 - Daily Logs/${dateStr}_update_${filename}.md`, [
      '---', `aliases: [masteryupdate-${skillName.toLowerCase().replace(/\s+/g, '-')}]`,
      `tags: [mastery, update, ${skillName.toLowerCase().replace(/\s+/g, '')}]`, `date: ${dateStr}`, '---', '',
      `# 📈 Mastery Update: ${skillName}`, '', `**Date:** ${dateStr}`, `**Skill:** [[${skillName}]]`,
      `**Level:** Lv.${currentLevel} → Lv.${level}`, `**Progress:** ${currentProgress}% → ${progress}%`, '',
      '## 🎯 Criteria Met', '', `- [x] ${criteria || 'Completed practice'}`, '',
      '## 📊 Progress', '', '**Before:**', '```', `${bar(currentProgress)} ${currentProgress}%`, '```',
      '**After:**', '```', `${bar(progress)} ${progress}%`, '```', '',
      '*Updated via AI-OS Dashboard (merged)*'
    ].join('\n'), A);
  }
  json(res, { success: true, message: `Updated ${filename}` });
}));

// POST /aios/api/conversations — capture conversation (was /api/conversations)
app.post(`${AIOS_BASE}/api/conversations`, safe(async (req, res) => {
  const { tool, domain, question, answer } = req.body || {};
  if (!question || !tool) return err(res, 'Tool and question required', 400);
  const d = new Date().toISOString().slice(0, 10);
  const t = new Date().toTimeString().slice(0, 5);
  const safeQ = String(question).replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_').slice(0, 50);
  const fn = `${d}_${tool.toLowerCase()}_${safeQ}.md`;
  const fp = path.join(CONVERSATIONS_DIR, fn);
  if (!exists(CONVERSATIONS_DIR)) await fsp.mkdir(CONVERSATIONS_DIR, { recursive: true });
  const domainTag = String(domain || 'general').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
  await writeAsync(`04 - AI Conversations/${fn}`, [
    '---', `aliases: [auto-${tool.toLowerCase()}]`, `tags: [auto-captured, ai-conversation, ${domainTag}]`,
    `tool: ${tool}`, `domain: ${domain || ''}`, `date: ${d}`, `time: ${t}`, '---', '',
    `# AI Conversation: ${question}`, '', `**Tool:** ${tool}`, `**Domain:** ${domain || 'TBD'}`,
    `**Date:** ${d} ${t}`, '', '---', '', '## Question/Topic', '', question, '',
    '## Response', '', answer || '', '', '## Key Takeaways', '', '- [ ] ', '- [ ] ', '- [ ] ', '', '---',
    '*Captured via AI-OS Dashboard (merged into Cyber-Hub)*'
  ].join('\n'), A);
  json(res, { success: true, filename: fn });
}));

// POST /aios/api/sessions — log learning session (was /api/sessions)
app.post(`${AIOS_BASE}/api/sessions`, safe(async (req, res) => {
  const { domain, focus, duration, didWhat, progressUpdate, levelUpdate } = req.body || {};
  if (!domain || !focus) return err(res, 'Domain and focus required', 400);
  const d = new Date().toISOString().slice(0, 10);
  const t = new Date().toTimeString().slice(0, 5);
  const safeFocus = String(focus).replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_').slice(0, 30);
  const safeDomain = String(domain).replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_');
  const fn = `${d}_session_${safeDomain}_${safeFocus}.md`;
  const fp = path.join(LOGS_DIR, fn);
  if (!exists(LOGS_DIR)) await fsp.mkdir(LOGS_DIR, { recursive: true });
  await writeAsync(`06 - Daily Logs/${fn}`, [
    '---', 'aliases: [session-' + String(focus).toLowerCase().replace(/\s+/g, '-') + ']',
    'tags: [learning, session, ' + String(domain).toLowerCase().replace(/\s+/g, '') + ']',
    `date: ${d}`, `time: ${t}`, '---', '',
    `# 📚 Learning Session: ${focus}`, '',
    '## 📋 Session Info', '', `**Date:** ${d}`, `**Time:** ${t}`,
    `**Domain:** ${domain}`, `**Focus Area:** ${focus}`, `**Duration:** ${duration || ''}`, '',
    '---', '', '## 🎯 Learning Objectives', '',
    '- [x] Practice and implement ' + focus, '- [ ] Document key concepts', '',
    '## 📚 What I Learned & Did', '', '1. **Applied Practice:** ' + (didWhat || ''), '',
    '## 💻 Practice Done', '', '- Hands-on implementation of ' + focus + '.',
    '- Tested code and verified outputs.', '', '---', '*Session logged via AI-OS Dashboard (merged)*'
  ].join('\n'), A);
  // Sync skill progress if provided
  if (progressUpdate !== undefined || levelUpdate !== undefined) {
    const skillRel = `02 - Skills/${domain}.md`;
    const skillPath = path.join(A, skillRel);
    if (exists(skillPath)) {
      let sc = read(skillRel, A);
      if (levelUpdate !== undefined) sc = sc.replace(/mastery_level:\s*\S+/, `mastery_level: ${Math.min(6, Math.max(1, parseInt(levelUpdate) || 1))}`);
      if (progressUpdate !== undefined) sc = sc.replace(/progress:\s*\S+/, `progress: ${Math.min(100, Math.max(0, parseInt(progressUpdate) || 0))}`);
      sc = sc.replace(/status:\s*\w+(\s+\w+)*/, `status: ${parseInt(progressUpdate || 0) >= 100 ? 'Completed' : 'In Progress'}`);
      write(skillRel, sc, A);
      fileCache.delete(skillPath);
    }
  }
  json(res, { success: true, filename: fn });
}));

// POST /aios/api/logs — daily log (was /api/logs)
app.post(`${AIOS_BASE}/api/logs`, safe(async (req, res) => {
  const { domain, goal, morning, afternoon, evening, review } = req.body || {};
  const d = new Date().toISOString().slice(0, 10);
  const t = new Date().toTimeString().slice(0, 5);
  const fn = `${d}.md`;
  if (!exists(LOGS_DIR)) await fsp.mkdir(LOGS_DIR, { recursive: true });
  await writeAsync(`06 - Daily Logs/${fn}`, [
    '---', 'aliases: [dailylog, daily]', 'tags: [daily, log]', `date: ${d}`, '---', '',
    `# 📅 Daily Log - ${d}`, '', '---', '',
    '## 🎯 Today\'s Focus', '', `**Primary Domain:** ${domain || 'TBD'}`, `**Goal:** ${goal || ''}`, '',
    '---', '', '## ⏰ Schedule', '',
    '### Morning', `- [ ] ${morning || 'No tasks logged'}`, '',
    '### Afternoon', `- [ ] ${afternoon || 'No tasks logged'}`, '',
    '### Evening', `- [ ] ${evening || 'No tasks logged'}`, '',
    '---', '', '## 📚 Learning Log', '',
    '- Completed practice sessions and learning milestones.', '',
    '---', '', '## 🏆 Achievements', '',
    '- Maintained consistency and documented learnings.', '',
    '---', '', '## 📝 End of Day Review', '',
    `**Review:** ${review || 'Good progress today.'}`, '', '---',
    `*Logged via AI-OS Dashboard (merged into Cyber-Hub) at ${d} ${t}*`
  ].join('\n'), A);
  json(res, { success: true, filename: fn });
}));

// Static files for AI-OS Dashboard (was served from port 3000)
app.use(`${AIOS_BASE}`, express.static(path.join(__dirname, 'AI-OS', 'Tools', 'Dashboard', 'public'), {
  maxAge: '1h',
  setHeaders: (res, filePath) => {
    if (filePath.endsWith('.html')) res.setHeader('Cache-Control', 'no-cache');
  }
}));

// Fallback: serve AI-OS index.html for any unmatched /aios/* route
app.get(`${AIOS_BASE}/*`, safe((_, res) => {
  const indexPath = path.join(__dirname, 'AI-OS', 'Tools', 'Dashboard', 'public', 'index.html');
  if (exists(indexPath)) res.sendFile(indexPath);
  else err(res, 'AI-OS Dashboard not found', 404);
}));

// ── Fallback ───────────────────────────────────────────────────────────
app.get('*', (_, res) => res.sendFile(path.join(__dirname, 'public', 'index.html')));

// -- Start ------------------------------------------------------------------
// Bind BOTH loopback families. On Windows `localhost` resolves to ::1 before
// 127.0.0.1, and a closed ::1 port burns ~2.06s before the client falls back to
// IPv4 -- so an IPv4-only bind silently added 2s to every hub call (session
// hooks, `cyberhub`, context-bundle). Loopback addresses only: never 0.0.0.0 or
// '::', so the hub stays unreachable from the network.
const banner = [
  '',
  '  \x1b[36m╔══════════════════════════════════════╗\x1b[0m',
  '  \x1b[36m║\x1b[0m  \x1b[1mCYBER-HUB\x1b[0m // AI Vault Command Center',
  '  \x1b[36m║\x1b[0m  \x1b[90mhttp://localhost:' + PORT + '\x1b[0m',
  '  \x1b[36m║\x1b[0m  Vaults: ' + (exists(H) ? '\x1b[32m✓\x1b[0m History' : '\x1b[31m✗\x1b[0m History') + ' | ' + (exists(A) ? '\x1b[32m✓\x1b[0m AI-OS' : '\x1b[31m✗\x1b[0m AI-OS'),
  '  \x1b[36m╚══════════════════════════════════════╝\x1b[0m',
  ''
].join('\n');

const loopbackHosts = ['127.0.0.1', '::1'];
const servers = [];
// The banner must print exactly once. Both sockets are already bound by the
// time either 'listening' callback runs, so `servers.every(x => x.listening)`
// is true on BOTH events -- the guard alone logged the banner twice per boot.
let bannerLogged = false;
for (const host of loopbackHosts) {
  const primary = servers.length === 0;
  const s = app.listen(PORT, host);
  s.on('listening', () => {
    if (!bannerLogged && servers.every((x) => x.listening)) {
      bannerLogged = true;
      console.log(banner);
    }
  });
  s.on('error', (e) => {
    if (primary) { console.error(`  \x1b[31m✗\x1b[0m cannot bind ${host}:${PORT} - ${e.message}`); process.exit(1); }
    console.warn(`  \x1b[33m!\x1b[0m IPv6 loopback bind skipped (${e.code || e.message}); use http://127.0.0.1:${PORT}`);
  });
  servers.push(s);
}

// Prime the system-status cache in the background so the first Fleet visit
// doesn't pay for the where.exe scan. Attach a catch: an unhandled rejection
// here would crash future Node versions.
setTimeout(() => scanStatusAsync().catch(() => {}), 50);


// ── Graceful shutdown ──────────────────────────────────────────────────
const shutdown = (sig) => {
  console.log(`\n  \x1b[90m${sig} received. Shutting down...\x1b[0m`);
  // Stop accepting connections and drop keep-alive sockets so close() does not
  // wait on idle clients. A routine Ctrl-C should report success, not failure.
  let done = false;
  const finish = (code) => { if (!done) { done = true; process.exit(code); } };
  let pending = servers.length;
  if (!pending) finish(0);
  for (const s of servers) {
    try { s.closeIdleConnections && s.closeIdleConnections(); } catch {}
    s.close(() => { if (--pending === 0) finish(0); });
  }
  setTimeout(() => finish(0), 3000);
};
process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
