# dotfiles-archsetup

Arch Linux + Hyprland dotfiles — Catppuccin Mocha Glassmorphic theme.

One command to set up a blazing fast system from bare metal. Every setting is
tracked: shell, terminal, Hyprland (Lua config), Waybar, Rofi, Dunst, GTK/Qt,
SDDM, sysctl, systemd units, the air-gapped cyber range (`cyberlab`) and the
opencode/pi AI-CLI config. `./install.sh` uses the full Arch pipeline on Arch-based systems and a portable `pkexec`/`sudo` pipeline on Ubuntu, Debian, Fedora, openSUSE, Alpine, and other distributions. Package names are translated per distribution; unavailable optional components are reported and skipped without discarding tracked Catppuccin Mocha configuration.

## Quick Start

```bash
git clone https://github.com/shaheerahmed-khan/dotfiles-archsetup.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

Nothing here is tied to a username, a home directory or a machine spec: clone to
any path, on any account, on any of the supported distributions. `link.sh` relinks
from wherever the clone lives, `scripts/relocate-home.sh` rewrites the handful of
configs that must name an absolute path, and hardware (GPU, laptop/desktop, RAM,
microcode) is detected at install time.

The interactive installer lets you pick exactly what to install:
- **Everything** — Full setup in one go
- **Desktop** — Hyprland + Waybar + Rofi + Dunst
- **Terminals** — Kitty + Alacritty + Neovim + Tmux
- **Shell** — Zsh + Fish + Starship + Oh My Posh
- **Dev Tools** — Git + Lazygit + Bat + Fastfetch
- **Apps** — Obsidian + Kvantum + GTK themes
- **System Tuning** — Sysctl + Cpupower + Intel ucode
- **Cyber Range** — `cyberlab` + libvirt/QEMU/podman (air-gapped VMs, container attack shell)

The whole system — both the dotfiles and the cyber range — is this one repo.
Nothing lives in a second checkout, so a fresh machine is a single clone.

## What's Included

### Cyber Range

The VM range lives in `cyber/` (CLI: `cyber/bin/cyberlab`, linked to
`~/.local/bin/cyberlab` by `link.sh`). It is deliberately air-gapped: the libvirt
network `cyber-range` has no `<forward>` element and egress is opt-in per session.

```bash
pkexec ./cyber/bootstrap.sh                      # once: root setup (bridges, groups, packages)
cyberlab doctor                                  # 17-point health check
cyberlab up && cyberlab spawn target1            # offline Debian target
cyberlab build-kali-vm                           # optional ~3.9 GB Kali base
```

Details: `cyber/LAB-SETUP.md` and `cyber/WORKFLOW.md`.

### Desktop
| App | Config |
|-----|--------|
| Hyprland | `config/hypr/hyprland.lua` — WM (Lua config), lock, idle, wallpaper, scripts |
| Waybar | `config/waybar/` — Glassmorphic top bar with 7 custom scripts |
| Rofi | `config/rofi/` — 9 menu themes (wifi, bluetooth, power, etc.) |
| Dunst | `config/dunst/` — Notifications |
| Thunar | `config/Thunar/`, `config/xfce4/` — File manager + custom actions |
| Dolphin / Qt | `config/dolphinrc`, `config/QtProject.conf` — File manager + file dialog state |

### Terminal
| App | Config |
|-----|--------|
| Kitty | `config/kitty/` — Catppuccin glassmorphic |
| Alacritty | `config/alacritty/` |
| Neovim | `config/nvim/` — custom `lazy.nvim` setup |
| Tmux | `.tmux.conf` — Status bar + keybindings |

### Shell
| App | Config |
|-----|--------|
| Zsh | `.zshrc` |
| Fish | `config/fish/` |
| Starship | `.config/starship.toml` — Catppuccin powerline |
| Tools | zoxide, fzf, fd, bat, eza |

### Dev Tools
| App | Config |
|-----|--------|
| Git | `.gitconfig` — Catppuccin delta + aliases |
| Lazygit | `config/lazygit/` |
| Bat | `config/bat/` |
| Fastfetch | `config/fastfetch/` — Catppuccin ASCII |
| htop | `config/htop/htoprc` |
| opencode | `config/opencode/opencode.jsonc` — AI CLI config (lab kernel is generated) |

### System Tuning
| Component | Config |
|-----------|--------|
| Sysctl | `system/sysctl.d/99-performance.conf` → `/etc/sysctl.d/99-performance.conf` — swappiness=180, zram optimized. **One** authoritative file and one value set: `install.sh`, `root-setup.sh`, `scripts/sysfix.sh` and `scripts/portable-install.sh` all copy it |
| Cpupower | `system/cpupower/` — the packaged default; the governor is owned by **tuned**, so `cpupower.service` stays disabled (two managers setting the governor is what makes it look random per boot) |
| Bootloader | GRUB here, with Intel microcode via `GRUB_EARLY_INITRD_LINUX_CUSTOM`; `system/visor/` is kept for Visor installs |
| Services | enabled: ananicy-cpp, earlyoom, irqbalance, tuned. Installed but **disabled** on this machine: `thermald`, `tuned-ppd` |
| Learning engine | `bin/lab`, `config/lab/`, `systemd/user/lab-*.{service,timer}` |

### Packages
- 145 packages declared by `install.sh` (the machine runs 235 explicit — see `packages/`)
- 4 AUR packages (`yay`, `opencode-bin`, `rr-bin`, `sfml2`)
- Full list in `packages/`

## System Specs Tuned For

The reference machine (the one these dotfiles are maintained on):

- **CPU**: Intel Core i7-11850H (8C/16T) — TigerLake-H
- **RAM**: 31 GiB DDR4
- **Storage**: 96 GB NVMe partition, **ext4** root (`/dev/nvme0n1p5`)
- **Swap**: 4 GiB zram, no disk swap
- **GPU**: Intel TigerLake-H UHD (display) + NVIDIA T1200 via `nvidia-open-dkms`/PRIME
- **Display**: 1920×1200 eDP-1 @ 1.25 scale
- **Bootloader**: GRUB (UEFI, `GRUB_TIMEOUT=2`)
- **Login**: SDDM with the tracked `catppuccin-mocha` theme
- **Power**: `tuned`, profile `balanced` (not TLP; `throughput-performance` for max clocks). `tuned-ppd` exposes the power-profiles API and is **disabled** here — `systemctl enable --now tuned-ppd` if you want a profile switcher

`install.sh` detects the real hardware and adapts (opacity/blur/gaps by RAM
and GPU class, btrfs-only packages, Intel vs AMD microcode), so other machines
work too — the list above is just what the checks were verified against.

## Post-Install

```bash
# Reboot for microcode + sysctl + governor
sudo reboot

# Verify
sudo bash scripts/sysfix.sh --dry-run            # idempotent audit
sysctl vm.swappiness                                        # 180
systemctl --failed                                          # 0 units
grep -R intel-ucode /etc/default/grub /boot/loader/entries/ 2>/dev/null
```

### Hyprland config layout

Hyprland 0.56+ reads `~/.config/hypr/hyprland.lua`, which is the tracked,
canonical config here. `hyprland.conf` is no longer used; if you are on an
older Hyprland, port the Lua config back to `hyprland.conf` first — the old
file is kept in git history at commit `eea7991`.

## Cyberpunk Hub

The `cyberpunk-hub/` directory contains an AI Vault Command Center dashboard.

## Dual-boot contract (with `mySystemConfig`)

This repo owns the **Arch** boot; `mySystemConfig` owns the **Windows** boot; the
two Obsidian vaults (`AI-OS`, `AI History Vault`) are the shared brain, and
`AI-OS/Tools/State/SCHEMA.md` §7 is the shared state contract.

Where things are written down: **machine audits and health reports live in the
AI History Vault** (`09 - Tools/State/`), not in this repo — this repo holds only
config that rebuilds the boot. Learning notes live in `AI-OS`.

Verify the shared half any time:

```bash
bash ~/AI-OS/Tools/Scripts/lab-contract-check.sh   # expect "contract holds on this boot."
lab where                                          # both vaults resolve by name
```

### What is deliberately shared, and how it is kept equal

| Piece | Windows | Arch (this repo) |
|---|---|---|
| Learning state | `~/.local/lib/lab/*.mjs` | `bin/lab` (Python, no deps) |
| AI CLI skills | `opencode/skills` (32) | `config/opencode/skills` (same 32, linked) |
| opencode config | `opencode/opencode.json` | `config/opencode/opencode.jsonc` — same providers (FreeLLMAPI `:3001`, Ollama `:11434`, OpenRouter), permissions, compaction; **no** `shell: pwsh`, no `C:\` MCP binaries, no hardcoded default model |
| Vault session hooks | `<cli>-session-*.ps1` | `ai-session-*.sh` / `claude-session-*.sh` |
| Vault plugin | `opencode/plugins/ai-history-vault.js` | same file, made cross-boot: on Linux it prefers `.sh` hooks, falls back to the generic `ai-session-*.sh`, and passes the tool name so sessions file under `02 - Session History/by-tool/opencode/` instead of `by-tool/unknown/` |
| Cyber-Hub | `cyberpunk-hub/` | identical `server.js`, same `:7777` |

OS-specific by design (do not "fix" these to match): bootloader, package
manager, `bat`/`starship` themes (Arch uses bat's built-in `Catppuccin Mocha`),
`.gitconfig` editor and `autocrlf`, PowerShell, winget/scoop, `ctl`.

### Known gap: the learning gate is Windows-only

`mySystemConfig` enforces a gate (`lab gate` / `lab attempt` / `lab hook`, a
PreToolUse refusal wired into Claude, Codex and opencode) that makes an agent
record an attempt before it may write code. The Arch engine has **no** such
subcommand — its command set is `learn review next queue doctor render where
canon stats forget sync logs mastery`. Consequences here:

- `opencode/plugins/learning-gate.mjs` is **not** installed: it spawns
  `~/.local/lib/lab/lab.mjs`, which does not exist on Arch, and its own error
  handling would swallow that, producing a gate that looks installed and is
  permanently open.
- The learning contract on this boot is honour-system, exactly as the kernel
  text says. Closing it means implementing `hook`/`attempt`/`gate` in `bin/lab`
  (JSON on stdin, exit 2 = refuse, TTY check, budget, protected paths) and then
  wiring the plugin — a feature, not a config change.

### Mastery is no longer Windows-only (2026-12-13)

`lab mastery` was ported into `bin/lab` with the Windows weights unchanged —
concepts 5 each (cap 8), durable concepts 10 each (cap 4, interval ≥ 7 days),
graded reviews 2 each (cap 10). Two rules make two boots safe to write the same
notes:

- **monotonic** — progress is `max(current, computed)`, so a hand-written 50 is
  never replaced by an automated 14, and a level never goes down;
- **durable gate** — a level is awarded only at score 100 *and* at least three
  concepts whose recall interval passed a week, and it stops at L6.

It never ticks the per-level checkboxes. It backs the note up to `AI-OS/.backups`
before writing and replaces one `## 📈 Auto-Evidence` row per day, so reruns are
idempotent. It runs automatically after `lab learn` (for that domain) and
`lab review`, or on demand:

```bash
lab mastery --dry-run          # what would change
lab mastery --domain "CS Core"
```

Verified against the Windows behaviour with pure-function checks: empty
evidence scores 0, maxed evidence scores 100, 100-with-2-durable does **not**
level up, 100-with-3-durable does, L6 is terminal, and a hand-set progress
survives an automated run.

### Code layout (`~/dev`)

One code root, the same shape `mySystemConfig/dev-layout.md` defines for
Windows, so a path mentioned on either boot means the same thing:

```
~/dev/
├─ university/   pf-project, pf-semester-game (VICE: Project Doom), coursework-26I-0890
├─ learning/     cs-core/{drill,shell-cpp}, scripting, webflyx
├─ work/ personal/ tools/ archive/   (empty, waiting for work)
├─ mySystemConfig/    (Windows config repo - exists only on that boot)
└─ dotfiles-archsetup/  ← this repo
```

**Still needs a decision:** `pf-project` is not a git repo, and `shell-cpp`,
`scripting` and `webflyx` are git repos with **no remote** — those four exist
only on this laptop. Creating private remotes is a one-liner each once you say
yes, and vault notes for them already record the risk under `03 - Projects`.

Known gap, not fixed: the `graphify` skill is shipped to both boots but the
CLI is only installed on Windows (`uv tool install "graphifyy[anthropic]"`), so
on Arch the skill self-guards on a missing `graphify-out/` and does nothing.

