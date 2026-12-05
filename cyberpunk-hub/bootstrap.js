#!/usr/bin/env node
'use strict';
// ── AI CLI System Bootstrap ──────────────────────────────────────────────
// Launches Cyber-Hub (now includes merged AI-OS Dashboard) on port 7777.
// The AI-OS Dashboard routes are now served from Cyber-Hub at /aios/*.
//
// Usage:
//   node bootstrap.js              # Start Cyber-Hub (includes AI-OS Dashboard)
//   node bootstrap.js --status    # Check if services are running
//   node bootstrap.js --stop      # Stop all AI services gracefully
//
// Access points:
//   Cyber-Hub Dashboard: http://localhost:7777
//   AI-OS Dashboard:     http://localhost:7777/aios
//
// Environment:
//   CYBER_HUB_PORT=7777          # Cyber-Hub port (also serves AI-OS)

const { spawn, execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');
const net = require('net');

const CYBER_HUB_DIR = __dirname;
const CYBER_HUB_PORT = parseInt(process.env.CYBER_HUB_PORT) || 7777;

// ── Helpers ────────────────────────────────────────────────────────────────
function checkPort(port) {
  return new Promise(resolve => {
    const s = net.createConnection(port, '127.0.0.1');
    s.on('connect', () => { s.destroy(); resolve(true); });
    s.on('error', () => resolve(false));
    setTimeout(() => resolve(false), 1000);
  });
}

function isProcessRunning(pidFile) {
  try {
    const pid = parseInt(fs.readFileSync(pidFile, 'utf8'));
    try { process.kill(pid, 0); return true; } catch { return false; }
  } catch { return false; }
}

async function waitForHealth(url, timeout = 10000) {
  const start = Date.now();
  while (Date.now() - start < timeout) {
    try {
      const res = await fetch(url);
      if (res.ok) return true;
    } catch {}
    await new Promise(r => setTimeout(r, 500));
  }
  return false;
}

// ── Start Cyber-Hub ───────────────────────────────────────────────────────
async function startCyberHub() {
  const running = await checkPort(CYBER_HUB_PORT);
  if (running) {
    console.log(`✓ Cyber-Hub already running on port ${CYBER_HUB_PORT}`);
    return true;
  }
  
  console.log(`→ Starting Cyber-Hub on port ${CYBER_HUB_PORT}...`);
  
  const proc = spawn(process.execPath, ['server.js'], {
    cwd: CYBER_HUB_DIR,
    detached: false,
    stdio: ['inherit', 'inherit', 'inherit']
  });
  
  // Wait for health check
  const ready = await waitForHealth(`http://127.0.0.1:${CYBER_HUB_PORT}/api/health`, 15000);
  
  if (ready) {
    console.log(`✓ Cyber-Hub ready at http://localhost:${CYBER_HUB_PORT}`);
    return true;
  } else {
    console.error('✗ Cyber-Hub failed to start (health check timed out)');
    return false;
  }
}

// ── Start AI-OS Dashboard ─────────────────────────────────────────────────
// AI-OS Dashboard is now merged into Cyber-Hub — no separate process needed.
// Access at: http://localhost:${CYBER_HUB_PORT}/aios

// ── Stop Services ─────────────────────────────────────────────────────────
function stopServices() {
  console.log('→ Stopping AI services...');

  // Only one port to free: the AI-OS Dashboard is merged into Cyber-Hub and no
  // longer runs as its own process. This used to interpolate an undefined
  // `AIOS_PORT`, which raised a ReferenceError on every call. The surrounding
  // catch swallowed it and the function still printed success, so `--stop`
  // reported "Services stopped" without having touched a single process.
  try {
    // argv, not a command string: the port is coerced to a number first, so it can only
    // ever be a number in the script, and no shell tokenises the result.
    const port = Number(CYBER_HUB_PORT);
    if (!Number.isInteger(port) || port <= 0 || port > 65535) throw new Error('invalid port');
    const psl = execFileSync('powershell.exe', [
      '-NoProfile', '-Command',
      `(Get-NetTCPConnection -State Listen -LocalPort ${port} | Select-Object -ExpandProperty OwningProcess)`,
    ], { encoding: 'utf8', windowsHide: true }).trim();
    const pids = psl.split(/\r?\n/).filter(Boolean).map(p => parseInt(p));
    for (const pid of pids) {
      try {
        process.kill(pid);
        console.log(`  Stopped process ${pid}`);
      } catch {}
    }
  } catch { console.log('  No matching processes found'); }
  
  console.log('✓ Services stopped');
}

// ── Status Check ──────────────────────────────────────────────────────────
async function checkStatus() {
  const hub = await checkPort(CYBER_HUB_PORT);
  
  console.log('\n╔══════════════════════════════════════╗');
  console.log('║       AI CLI System Status          ║');
  console.log('╚══════════════════════════════════════╝');
  console.log('');
  console.log(`Cyber-Hub (port ${CYBER_HUB_PORT}): ${hub ? '🟢 Running' : '🔴 Stopped'}`);
  console.log(`AI-OS Dashboard: ${hub ? '🟢 Merged at /aios' : '🔴 Not available'}`);
  console.log('');
  
  if (hub) {
    try {
      const res = await fetch(`http://127.0.0.1:${CYBER_HUB_PORT}/api/health`);
      const data = await res.json();
      console.log(`Uptime: ${Math.floor(data.uptime / 60)}m`);
      console.log(`Vaults: History ${data.vaults.history ? '✓' : '✗'} | AI-OS ${data.vaults['ai-os'] ? '✓' : '✗'}`);
    } catch {}
  }
  console.log('');
}

// ── Main ──────────────────────────────────────────────────────────────────
async function main() {
  const args = process.argv.slice(2);
  
  if (args.includes('--status')) {
    await checkStatus();
    return;
  }
  
  if (args.includes('--stop')) {
    stopServices();
    return;
  }
  
  console.log('');
  console.log('╔══════════════════════════════════════╗');
  console.log('║   AI CLI System Bootstrap           ║');
  console.log('╚══════════════════════════════════════╝');
  console.log('');
  
  const hubOk = await startCyberHub();
  
  if (hubOk) {
    console.log('');
    console.log('✓ Cyber-Hub running at http://localhost:' + CYBER_HUB_PORT);
    console.log('  AI-OS Dashboard: http://localhost:' + CYBER_HUB_PORT + '/aios');
    console.log('  (AI-OS Dashboard is now merged into Cyber-Hub)');
  }
}

main().catch(e => {
  console.error('Bootstrap failed:', e.message);
  process.exit(1);
});
