import { readFileSync, existsSync, appendFileSync, mkdirSync } from "fs";
import { join } from "path";
import { execFile } from "child_process";
import { homedir } from "os";

// Resolve the vault from the environment. The previous version of this file
// hardcoded a different machine's username, so the plugin silently pointed at a
// vault that did not exist and injected no context at all. `AI_VAULT_DIR` lets
// the vault live outside the home directory without editing this file.
const USERPROFILE = process.env.USERPROFILE || homedir();
const VAULT = process.env.AI_VAULT_DIR || join(USERPROFILE, "AI History Vault");
const LATEST = join(VAULT, "08 - Cross-Tool Sync", "LATEST_CONTEXT.md");
const MEMORY = join(VAULT, "08 - Cross-Tool Sync", "PERSISTENT_MEMORY.md");
const HOOKS = join(VAULT, "09 - Tools", "Scripts", "hooks");
const LOG = join(VAULT, "09 - Tools", "Logs", "opencode-plugin.log");

function log(msg) {
  try {
    mkdirSync(join(VAULT, "09 - Tools", "Logs"), { recursive: true });
    const ts = new Date().toISOString().slice(0, 19).replace("T", " ");
    appendFileSync(LOG, `${ts} ${msg}\n`);
  } catch {}
}

function readSafe(path, max = 2000) {
  try {
    if (!existsSync(path)) return "";
    const raw = readFileSync(path, "utf-8");
    return raw.length > max ? raw.slice(0, max) + "..." : raw;
  } catch {
    return "";
  }
}

// Runs a vault hook without blocking opencode's event loop.
//
// spawnSync() here was a real bug: it froze the plugin host's event loop, so the
// hook process was starved while opencode was busy (workspace scan, session
// restore). That produced `spawnSync powershell.exe ETIMEDOUT` in
// 09 - Tools/Logs/opencode-plugin.log, which meant NO session file was created
// and NO pointer was written - so those sessions went unlogged entirely and left
// orphans behind. The hook itself is fast (measured 1.47s standalone, versus a
// 20s timeout), which is why the fix is concurrency, not a longer timeout.
// Dual-boot note: the vault ships two hook families. Windows has
// `<cli>-session-*.ps1` for every CLI; the Arch side only has `.sh` for `ai`
// and `claude`. So on Linux we map any missing `opencode-session-*.ps1` to the
// generic `ai-session-*.sh`, otherwise the plugin would log "hook missing" and
// leave Arch sessions unlogged - installed-looking but dead, which is the
// failure mode this fleet has been bitten by before.
const IS_WIN = process.platform === "win32";

function resolveHook(scriptName) {
  const base = scriptName.replace(/\.ps1$/, "");
  if (IS_WIN) {
    const win = join(HOOKS, base + ".ps1");
    return existsSync(win) ? { file: win, shell: false } : null;
  }
  // Never execute a .ps1 off Windows - the .ps1 sibling exists in the vault on
  // both boots, so "prefer what is there" would pick PowerShell and fail. Try
  // the CLI-specific shell hook, then the generic ai-session-*.sh one.
  for (const name of [
    base + ".sh",
    base.replace(/^opencode-session-/, "ai-session-") + ".sh",
  ]) {
    const p = join(HOOKS, name);
    if (existsSync(p)) return { file: p, shell: true };
  }
  return null;
}

function runHook(scriptName) {
  const hook = resolveHook(scriptName);
  if (!hook) {
    log(`hook missing: ${join(HOOKS, scriptName)}`);
    return Promise.resolve();
  }
  const cmd = hook.shell ? "bash" : "powershell.exe";
  // The Linux hook reads the tool from $1 and files the session under
  // 02 - Session History/by-tool/<tool>/; without it every Arch session would
  // land under by-tool/unknown.
  const tool = scriptName.split("-")[0];
  const args = hook.shell
    ? [hook.file, tool]
    : ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", hook.file];
  return new Promise((resolve) => {
    execFile(
      cmd,
      args,
      { windowsHide: true, timeout: 20000, stdio: "ignore" },
      (err) => {
        if (!err) log(`${scriptName} exit=0`);
        else if (err.killed) log(`${scriptName} exit=timeout after 20000ms`);
        else log(`${scriptName} exit=${err.message}`);
        resolve();
      }
    );
  });
}

function compactContext() {
  const parts = [];
  parts.push(`Vault: ${VAULT}`);
  parts.push("Read at start: 08 - Cross-Tool Sync\\LATEST_CONTEXT.md + PERSISTENT_MEMORY.md");
  parts.push("After decisions: update PERSISTENT_MEMORY.md. Sessions auto-logged.");

  const latest = readSafe(LATEST, 800);
  if (latest) {
    const rows = [];
    for (const line of latest.split("\n")) {
      if (/^\| [0-9]{2}-[0-9]{2} [0-9]{2}/.test(line)) {
        rows.push(line.trim());
      }
    }
    if (rows.length > 0) {
      parts.push("");
      parts.push(rows.slice(0, 6).join("\n"));
    }
  }

  const mem = readSafe(MEMORY, 600);
  if (mem) {
    const keep = [];
    let capture = false;
    for (const line of mem.split("\n")) {
      if (/^## (Preferences|Standing Decisions)/.test(line)) capture = true;
      else if (/^## /.test(line)) capture = false;
      else if (capture && line.trim() && !/^\|[-:\s|]+\|/.test(line.trim())) {
        keep.push(line.trim());
      }
    }
    if (keep.length > 0) {
      parts.push("");
      parts.push(keep.slice(0, 6).join("\n"));
    }
  }

  return parts.join("\n");
}

// OpenCode v2 plugin shape: the default export is a definition object with an
// `id` and a `setup(ctx)` function (plain object === Plugin.define(...) output).
// The previous V1 form - `export default async ({ project }) => ({ hooks })` -
// was rejected at load with `SchemaError(Expected object at ["default"])`
// (ref err_5e1a64ef): v2 schema-validates the default export as an object, and
// a function fails that check. V1 extension points are also gone:
//   experimental.chat.system.transform -> ctx.session.hook("context", ...)
//   event                              -> ctx.event.subscribe()
//   dispose                            -> cleanup function returned by setup
export default {
  id: "ai-history-vault",

  async setup(ctx) {
    log(`Plugin loaded directory=${ctx.location?.directory || "unknown"}`);

    const started = new Set();
    const ended = new Set();
    // Hooks are fire-and-forget so opencode never waits on vault bookkeeping, but
    // every in-flight hook is tracked so cleanup can flush them before exit -
    // otherwise a session closed during shutdown loses its end block.
    const pending = new Set();
    const track = (p) => {
      pending.add(p);
      p.finally(() => pending.delete(p));
      return p;
    };
    // Hooks are queued, not just detached. A detached pair can execute out of
    // order - an end hook that beats its start hook finds no open session and
    // closes nothing (or opens a second file). The chain guarantees start
    // completes before end, while still leaving opencode's event loop free.
    let chain = Promise.resolve();
    const enqueue = (scriptName) => {
      chain = chain.then(() => runHook(scriptName));
      return track(chain);
    };

    // Inject the compact vault context into the system prompt for agent-loop
    // model calls (V1 `experimental.chat.system.transform`). In v2, system
    // entries are objects, not raw strings.
    await ctx.session.hook("context", (event) => {
      const snippet = compactContext();
      if (snippet && Array.isArray(event.system)) {
        event.system.push({ type: "text", text: `[AI History Vault]\n${snippet}` });
      }
    });

    // Session lifecycle (V1 `event` hook) -> async subscription to the server's
    // public event stream. Aborted from the cleanup function below.
    const controller = new AbortController();
    const subscription = (async () => {
      try {
        for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
          const type = event?.type;
          // V2 events carry `data` (older/HTTP shapes used `properties`).
          const sid =
            event?.data?.sessionID ?? event?.properties?.sessionID ?? "?";
          if (type === "session.created") {
            started.add(sid);
            log(`Session created: ${sid}`);
            enqueue("opencode-session-start.ps1");
          } else if (type === "session.deleted") {
            if (started.has(sid) && !ended.has(sid)) {
              ended.add(sid);
              enqueue("opencode-session-end.ps1");
            }
          }
        }
      } catch (err) {
        if (!controller.signal.aborted) {
          log(`event subscription error: ${err?.message || err}`);
        }
      }
    })();

    // Cleanup (V1 `dispose` hook): stop the subscription and flush queued
    // hooks so a session closed during shutdown still gets its end block.
    return async () => {
      controller.abort();
      const open = [...started].filter((sid) => !ended.has(sid));
      if (open.length > 0) {
        log(`Disposing with ${open.length} open session(s)`);
        enqueue("opencode-session-end.ps1");
        open.forEach((sid) => ended.add(sid));
      }
      await Promise.allSettled([...pending]);
      await chain;
      await subscription;
      log("Plugin disposed");
    };
  },
};
