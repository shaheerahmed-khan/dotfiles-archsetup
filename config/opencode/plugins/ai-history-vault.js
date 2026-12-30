// opencode 1.19+ server plugin: AI History Vault integration.
//   - loads with `export default { id, server }` (verified against opencode 1.19.6)
//   - logs top-level sessions via the vault's native ai-session-*.sh hooks
//     (serialized, non-blocking for the agent loop, stdin closed promptly)
//   - pushes one short vault-orientation string into system.transform
//   - exposes `memory_search` backed by Cyber-Hub offline FTS5 search
//   - never reads PERSISTENT_MEMORY.md into prompts

import { readFileSync, statSync, existsSync, appendFileSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { spawn } from "node:child_process";
import { homedir } from "node:os";
import { pathToFileURL } from "node:url";

const IS_WIN = process.platform === "win32";

function resolveVaultDir() {
  const dir = process.env.AI_VAULT_DIR || process.env.AI_HISTORY_VAULT || join(homedir(), "AI History Vault");
  return dir.replace(/\\/g, "/");
}

async function loadToolBuilder() {
  try {
    return (await import("@opencode-ai/plugin")).tool;
  } catch {
    const fallback = join(homedir(), ".config", "opencode", "node_modules", "@opencode-ai", "plugin", "dist", "index.js");
    return (await import(pathToFileURL(fallback).href)).tool;
  }
}

export default {
  id: "ai-history-vault",
  async server(input) {
    const VAULT = resolveVaultDir();
    const SYNC_DIR = join(VAULT, "08 - Cross-Tool Sync");
    const MEMORY_INDEX = join(SYNC_DIR, "MEMORY_INDEX.md");
    const LOGS_DIR = join(VAULT, "09 - Tools", "Logs");
    const LOG = join(LOGS_DIR, "opencode-plugin.log");
    const HUB = (process.env.CYBER_HUB_URL || "http://127.0.0.1:7777").replace(/\/+$/, "");

    function log(msg) {
      try {
        mkdirSync(LOGS_DIR, { recursive: true });
        appendFileSync(LOG, `${new Date().toISOString()} ${msg}\n`);
      } catch {}
    }

    function resolveHook(kind) {
      const hooksDir = process.env.AI_VAULT_HOOKS_DIR || join(VAULT, "09 - Tools", "Scripts", "hooks");
      if (IS_WIN) {
        const names = kind === "start"
          ? ["opencode-session-start.ps1", "ai-session-start.ps1"]
          : ["opencode-session-end.ps1", "ai-session-end.ps1"];
        for (const n of names) {
          const file = join(hooksDir, n);
          if (existsSync(file)) return { file, cmd: "powershell.exe", args: ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", file] };
        }
        return null;
      }
      const candidates = [
        join(hooksDir, kind === "start" ? "opencode-session-start.sh" : "opencode-session-end.sh"),
        join(hooksDir, kind === "start" ? "ai-session-start.sh" : "ai-session-end.sh"),
      ];
      for (const file of candidates) {
        if (existsSync(file)) return { file, cmd: "bash", args: [file, "opencode"] };
      }
      return null;
    }

    const pending = new Set();
    const track = (p) => {
      const wrapped = p.catch(() => {}).finally(() => pending.delete(wrapped));
      pending.add(wrapped);
      return wrapped;
    };

    // One serial chain so start -> end order can never invert between sessions.
    let chain = Promise.resolve();
    function runHook(kind, cwd, sid) {
      const h = resolveHook(kind);
      if (!h) {
        log(`hook missing for ${kind} in ${VAULT}`);
        return Promise.resolve();
      }
      const p = new Promise((resolve) => {
        let settled = false;
        const finish = (note) => {
          if (settled) return;
          settled = true;
          clearTimeout(timer);
          if (note) log(`${kind} ${note}`);
          resolve();
        };
        let child;
        try {
          child = spawn(h.cmd, h.args, {
            env: { ...process.env, AI_HISTORY_VAULT: VAULT, AI_VAULT_DIR: VAULT },
            stdio: ["pipe", "ignore", "ignore"],
            windowsHide: true,
          });
        } catch (err) {
          finish(`spawn failed: ${err?.message || err}`);
          return;
        }
        const timer = setTimeout(() => {
          try { child.kill("SIGKILL"); } catch {}
          finish("timeout after 8000ms");
        }, 8000);
        timer.unref?.();
        child.on("error", (err) => finish(`error: ${err?.message || err}`));
        child.on("close", (code) => finish(code === 0 ? "" : `exit=${code}`));
        try {
          child.stdin.end(JSON.stringify({ cwd: cwd || process.cwd(), session_id: sid || "" }));
        } catch {}
      });
      const next = chain.then(() => p, () => p);
      chain = next;
      return track(next);
    }

    // Compact orientation block for every model call (plain string into output.system).
    let ctxCache = { mtime: 0, checkedAt: 0, text: "" };
    function orientationText() {
      const now = Date.now();
      let raw = "";
      try {
        const st = statSync(MEMORY_INDEX);
        if (now - ctxCache.checkedAt < 60000 && st.mtimeMs === ctxCache.mtime) return ctxCache.text;
        raw = readFileSync(MEMORY_INDEX, "utf8").slice(0, 650).trim();
        const lines = [
          `[AI History Vault] Persistent cross-tool memory directory: ${VAULT}`,
          `- Read order when prior context helps: 08 - Cross-Tool Sync/MEMORY_INDEX.md first, then 08 - Cross-Tool Sync/LATEST_CONTEXT.md.`,
          `- Never read PERSISTENT_MEMORY.md by default. For older decisions, use the memory_search tool or: curl -s "${HUB}/api/search?mode=fts&q=<keywords>&k=5"`,
          `- Never write secrets/API keys to the vault. Session history is auto-logged by this plugin.`,
        ];
        if (raw) lines.push("", "MEMORY_INDEX.md (excerpt):", raw);
        ctxCache = { mtime: st.mtimeMs, checkedAt: now, text: lines.join("\n") };
        return ctxCache.text;
      } catch {
        ctxCache.checkedAt = now;
      }
      const lines = [
        `[AI History Vault] Persistent cross-tool memory directory: ${VAULT}`,
        `- Read order when prior context helps: 08 - Cross-Tool Sync/MEMORY_INDEX.md first, then 08 - Cross-Tool Sync/LATEST_CONTEXT.md.`,
        `- Never read PERSISTENT_MEMORY.md by default. For older decisions, use the memory_search tool or: curl -s "${HUB}/api/search?mode=fts&q=<keywords>&k=5"`,
      ];
      return lines.join("\n");
    }

    const tool = await loadToolBuilder();
    const z = tool.schema;

    const started = new Set();
    const ended = new Set();
    let disposed = false;
    log(`plugin server started vault=${VAULT}`);

    const closeSession = (sid) => {
      if (!sid || ended.has(sid)) return;
      ended.add(sid);
      started.delete(sid);
      return runHook("end", input?.directory, sid);
    };

    return {
      event: async ({ event }) => {
        const type = event?.type;
        if (type !== "session.created" && type !== "session.deleted") return;
        const info = event?.properties?.info;
        const sid = info?.id || event?.properties?.sessionID;
        if (!sid) return;
        if (type === "session.created") {
          if (disposed || info?.parentID || started.has(sid)) return;
          started.add(sid);
          runHook("start", input?.directory || info?.directory, sid);
        } else {
          if (!started.has(sid)) return;
          closeSession(sid);
        }
      },

      "experimental.chat.system.transform": async (_input, output) => {
        if (output && Array.isArray(output.system)) {
          output.system.push(orientationText());
        }
      },

      tool: {
        memory_search: tool({
          description:
            "Search AI History Vault decisions and past fixes with offline FTS5 keyword search (Cyber-Hub on 127.0.0.1:7777). Returns short snippets with vault-relative paths; never dumps PERSISTENT_MEMORY.md in full. Use plain keywords (OR supported).",
          args: {
            query: z.string().min(1).max(300).describe("Keywords to search, e.g. 'dotfiles zsh' or 'cyber range VPN'"),
            k: z.number().int().min(1).max(10).default(5).describe("Maximum results (1-10, default 5)"),
            path_prefix: z.string().max(120).optional().describe("Optional vault-relative folder prefix, e.g. '08 - Cross-Tool Sync/'"),
          },
          async execute(args, context) {
            const q = (args.query || "").trim();
            if (!q) return { output: "Empty query." };
            const k = Math.max(1, Math.min(Number(args.k) || 5, 10));
            const params = new URLSearchParams({ q, mode: "fts", k: String(k) });
            if (args.path_prefix) params.set("path_prefix", args.path_prefix);
            const signal = context?.abort
              ? AbortSignal.any([context.abort, AbortSignal.timeout(3000)])
              : AbortSignal.timeout(3000);
            try {
              const res = await fetch(`${HUB}/api/search?${params.toString()}`, { signal });
              const body = await res.json();
              if (!res.ok) {
                return { output: `Cyber-Hub search error (HTTP ${res.status}): ${body?.error || "unavailable"}. Try MEMORY_INDEX.md.` };
              }
              const items = Array.isArray(body.results) ? body.results : [];
              if (!items.length) return { output: `No vault matches for ${JSON.stringify(q)}. Try broader keywords.` };
              const chunks = [];
              let budget = 5500;
              for (const r of items) {
                const rel = String(r.rel || "").slice(0, 140);
                const snip = String(r.snippet || "").replace(/\s+/g, " ").slice(0, 420);
                const block = `### ${rel} (chunk ${r.chunk_idx})\n${snip}`;
                if (budget - block.length < 0) break;
                chunks.push(block);
                budget -= block.length;
              }
              return { output: chunks.join("\n\n") || "No matches." };
            } catch (err) {
              return { output: `Cyber-Hub unreachable (${err?.name === "TimeoutError" ? "timeout" : err?.message || err}). Read ${VAULT}/08 - Cross-Tool Sync/MEMORY_INDEX.md directly.` };
            }
          },
        }),
      },

      dispose: async () => {
        disposed = true;
        for (const sid of [...started]) closeSession(sid);
        await Promise.race([
          (async () => { await chain; await Promise.allSettled([...pending]); })(),
          new Promise((r) => { const t = setTimeout(r, 2500); t.unref?.(); }),
        ]);
        log("plugin disposed");
      },
    };
  },
};
