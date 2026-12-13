# lab on Arch

This repo ships the **Python** engine at `bin/lab` (linked to `~/.local/bin/lab`) and
its config at `config/lab/config.json` (linked to `~/.config/lab`). It is stdlib-only
so a fresh Arch install runs it with nothing but `python3`.

- Kernel source: `~/.config/ai-kernel/block.md`, injected into each CLI instruction
  file between `<!-- LAB:KERNEL:BEGIN -->` and `<!-- LAB:KERNEL:END -->`.
- Vaults resolve by name (`~/AI-OS`, `~/AI History Vault`) or by env var; no absolute
  `C:\` or `/home/...` path is baked in.
- Scheduling: `lab-sync.timer` every 15 min, `lab-health.timer` every 10 min.

The state contract is shared with the Windows Node engine. Read
`AI-OS/Tools/State/SCHEMA.md` §7 before changing either side, and run
`AI-OS/Tools/Scripts/lab-contract-check.sh` after.
