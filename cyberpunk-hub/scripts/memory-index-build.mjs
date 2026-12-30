#!/usr/bin/env node
// memory-index-build.mjs — semantic index over the AI History Vault.
//
// Canonical store stays the markdown vault. This builds a rebuildable
// embedding cache in node:sqlite (zero new npm deps) for /api/search.
//
// Usage: node scripts/memory-index-build.mjs [--vault <dir>] [--db <file>] [--model <id>] [--full] [--fts-only]
//   --fts-only  Build/rebuild only the SQLite FTS5 keyword index (chunks_fts).
//               Runs fully offline without FREELLMAPI_API_KEY or network calls.

import fs from 'fs';
import fsp from 'fs/promises';
import path from 'path';
import os from 'os';
import crypto from 'crypto';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'url';
const __dirname = path.dirname(fileURLToPath(import.meta.url));

// ---- args ----
const ARGS = {};
for (let i = 2; i < process.argv.length; i++) {
  const a = process.argv[i];
  if (a === '--full') ARGS.full = true;
  else if (a === '--fts-only') ARGS.ftsOnly = true;
  else if (a.startsWith('--')) {
    const key = a.slice(2);
    const next = process.argv[i + 1];
    if (next && !next.startsWith('--')) { ARGS[key] = next; i++; }
    else ARGS[key] = true;
  }
}
const HOME = process.env.USERPROFILE || process.env.HOME || os.homedir();
const VAULT = ARGS.vault || path.join(HOME, 'AI History Vault');
const DB = ARGS.db || path.join(__dirname, '..', 'data', 'memory-index.sqlite');
const MODEL = ARGS.model || 'nvidia/nemotron-3-embed-1b:free';
const KEY = process.env.FREELLMAPI_API_KEY;
if (!KEY && !ARGS.ftsOnly) { console.error('FREELLMAPI_API_KEY not set'); process.exit(1); }

const BATCH = 32;
const CHUNK_CHARS = 1600;   // ~400 tokens
const OVERLAP = 160;
const SKIP_DIRS = new Set(['.git', '.obsidian', 'node_modules', '09 - Tools/Logs']);

const sha = s => crypto.createHash('sha1').update(s).digest('hex');

function* chunk(text) {
  const t = text.replace(/\r\n/g, '\n').trim();
  if (!t) return;
  // split on headings first, then pack into ~CHUNK_CHARS windows
  const sections = t.split(/(?=^#{1,3} )/m);
  let buf = '';
  for (const sec of sections) {
    if ((buf + '\n' + sec).length > CHUNK_CHARS && buf) { yield buf.trim(); buf = buf.slice(-OVERLAP); }
    buf = buf ? buf + '\n' + sec : sec;
  }
  if (buf.trim()) yield buf.trim();
}

function looksSecret(t) {
  return /(sk-[A-Za-z0-9_\-]{16,}|Bearer\s+[A-Za-z0-9\._\-]{20,}|api[_-]?key["']?\s*[:=]\s*["'][^"']{12,}|BEGIN [A-Z ]*PRIVATE KEY)/i.test(t);
}

async function embed(inputs) {
  const truncated = inputs.map(t => t.slice(0, 8000));
  const r = await fetch('http://127.0.0.1:3001/v1/embeddings', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${KEY}` },
    body: JSON.stringify({ model: MODEL, input: truncated }),
  });
  if (r.ok) { const j = await r.json(); return j.data.map(d => d.embedding); }
  // batch failed — fall back to per-item, skipping poisoned chunks
  const out = [];
  for (const t of truncated) {
    try {
      const rr = await fetch('http://127.0.0.1:3001/v1/embeddings', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${KEY}` },
        body: JSON.stringify({ model: MODEL, input: t }),
      });
      if (!rr.ok) { out.push(null); continue; }
      const j = await rr.json();
      out.push(j.data[0].embedding);
    } catch { out.push(null); }
  }
  return out;
}

async function* walk(dir) {
  for (const e of await fsp.readdir(dir, { withFileTypes: true })) {
    if (SKIP_DIRS.has(e.name) || e.name === 'Logs' && dir.endsWith('09 - Tools')) continue;
    const full = path.join(dir, e.name);
    try {
      if (e.isDirectory()) yield* walk(full);
      else if (e.name.endsWith('.md')) yield full;
    } catch { /* unreadable */ }
  }
}

const t0 = Date.now();
fs.mkdirSync(path.dirname(DB), { recursive: true });
const db = new DatabaseSync(DB);
db.exec(`CREATE TABLE IF NOT EXISTS chunks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  rel TEXT NOT NULL, chunk_idx INTEGER NOT NULL,
  text TEXT NOT NULL, hash TEXT NOT NULL,
  dims INTEGER NOT NULL, embedding BLOB NOT NULL,
  updated TEXT NOT NULL, UNIQUE(rel, chunk_idx))`);
db.exec(`CREATE TABLE IF NOT EXISTS meta (k TEXT PRIMARY KEY, v TEXT)`);
db.exec(`CREATE VIRTUAL TABLE IF NOT EXISTS chunks_fts USING fts5(text, rel UNINDEXED, chunk_idx UNINDEXED)`);
if (ARGS.ftsOnly) {
  const ftsOnlyInsert = db.prepare('INSERT INTO chunks_fts (text, rel, chunk_idx) VALUES (?,?,?)');
  let files = 0, rows = 0, secretSkipped = 0;
  db.exec('BEGIN');
  try {
    db.exec('DELETE FROM chunks_fts');
    for await (const file of walk(VAULT)) {
      let text;
      try { text = await fsp.readFile(file, 'utf8'); } catch { continue; }
      files++;
      const rel = path.relative(VAULT, file);
      const chunks = [...chunk(text)];
      for (let i = 0; i < chunks.length; i++) {
        if (looksSecret(chunks[i])) { secretSkipped++; continue; }
        ftsOnlyInsert.run(chunks[i], rel, i);
        rows++;
      }
    }
    db.prepare(`INSERT OR REPLACE INTO meta (k,v) VALUES ('index_mode','fts-only'), ('built_at',?), ('fts_rows',?)`)
      .run(new Date().toISOString(), String(rows));
    db.exec('COMMIT');
  } catch (e) {
    db.exec('ROLLBACK');
    throw e;
  }
  db.close();
  console.log(`fts5-only done: ${rows} chunks from ${files} files, ${secretSkipped} secret-skipped, ${((Date.now() - t0) / 1000).toFixed(2)}s -> ${DB}`);
  process.exit(0);
}
const getHash = db.prepare('SELECT hash FROM chunks WHERE rel=? AND chunk_idx=?');
const upsert = db.prepare(`INSERT INTO chunks (rel, chunk_idx, text, hash, dims, embedding, updated)
  VALUES (?,?,?,?,?,?,?) ON CONFLICT(rel, chunk_idx) DO UPDATE SET text=excluded.text, hash=excluded.hash, dims=excluded.dims, embedding=excluded.embedding, updated=excluded.updated`);

let scanned = 0, embedded = 0, unchanged = 0, secretSkipped = 0;
const existing = new Set(db.prepare('SELECT rel FROM chunks').all().map(r => r.rel));
const seen = new Set();
let queue = [];

async function flush() {
  if (!queue.length) return;
  const batch = queue; queue = [];
  const vecs = await embed(batch.map(b => b.text));
  const now = new Date().toISOString();
  for (let i = 0; i < batch.length; i++) {
    const v = vecs[i];
    if (!v) continue;
    const f32 = new Float32Array(v);
    upsert.run(batch[i].rel, batch[i].i, batch[i].text, batch[i].h, f32.length, Buffer.from(f32.buffer), now);
    embedded++;
  }
  process.stdout.write(`\rembedded ${embedded}, unchanged ${unchanged}, scanned ${scanned}`);
}

for await (const file of walk(VAULT)) {
  const rel = path.relative(VAULT, file);
  seen.add(rel);
  let text;
  try { text = await fsp.readFile(file, 'utf8'); } catch { continue; }
  scanned++;
  const chunks = [...chunk(text)];
  for (let i = 0; i < chunks.length; i++) {
    const c = chunks[i];
    if (looksSecret(c)) { secretSkipped++; continue; }
    const h = sha(c);
    if (!ARGS.full) {
      const row = getHash.get(rel, i);
      if (row && row.hash === h) { unchanged++; continue; }
    }
    queue.push({ rel, i, text: c, h });
    if (queue.length >= BATCH) await flush();
  }
}
await flush();

for (const rel of existing) if (!seen.has(rel)) db.prepare('DELETE FROM chunks WHERE rel=?').run(rel);
// ---- FTS5 keyword index (BM25 keyword search, rebuilt from chunks) ----
db.exec(`CREATE VIRTUAL TABLE IF NOT EXISTS chunks_fts USING fts5(text, rel UNINDEXED, chunk_idx UNINDEXED)`);
db.exec('DELETE FROM chunks_fts');
const ftsInsert = db.prepare('INSERT INTO chunks_fts (rowid, text, rel, chunk_idx) SELECT id, text, rel, chunk_idx FROM chunks');
ftsInsert.run();
const ftsCount = db.prepare('SELECT count(*) c FROM chunks_fts').get().c;
console.log(`fts5: ${ftsCount} rows`);
const firstDims = db.prepare('SELECT dims FROM chunks LIMIT 1').get()?.dims || 1024;
db.prepare(`INSERT OR REPLACE INTO meta (k,v) VALUES ('model',?), ('dims',?)`).run(MODEL, String(firstDims));
console.log(`\ndone: ${embedded} embedded, ${unchanged} unchanged, ${secretSkipped} secret-skipped, ${scanned} files, ${((Date.now() - t0) / 1000).toFixed(1)}s`);
