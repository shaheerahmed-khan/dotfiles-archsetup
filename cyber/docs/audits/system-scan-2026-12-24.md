# Full system scan — archlinux — 2026-12-24

Scope: Arch host `archlinux`, kernel 7.3.9, Hyprland/Wayland on logind, 31 GB RAM,
51 GB of 96 GB used. Home userland + systemd units + git repos + shell config.

## Fixed (userland, applied)

| # | Problem | Cause | Fix |
| --- | --- | --- | --- |
| 1 | `lab learn` / `lab review` / `lab render` died with "unknown command" | Two tools named `lab`. `~/dev/personal/cyber/bin` was prepended at the end of `.zshrc`, so it shadowed `~/.local/bin/lab` (the learning engine). The systemd timers call the absolute path, so the breakage was invisible there. | cyber binary renamed `lab` → `cyberlab`; its 6 docs/scripts rewritten; `.zshrc` block comment now explains why |
| 2 | Duplicate `PATH` entries on every nested shell | two raw `export PATH=...:$PATH` (cyber bin, ruby gem dir) instead of the existing `path_add` helper | both go through `path_add` |
| 3 | VPN profiles world-readable (644) — they contain credentials | extracted from a zip | `chmod 600 ~/vpn/*.ovpn` |
| 4 | 86 world-writable files (project sprites at 777) | zip/asset extraction | `chmod o-w` |
| 5 | `~/.ssh/known_hosts.old` at 644 | default umask | 600 |
| 6 | `.zshrc` change uncommitted in the dotfiles repo | — | committed `da13470` |

## Fixed (system) — needs root, NOT run yet

`sudo bash ~/system-fix-2026-12-24.sh`

| # | Problem | Cause | Fix |
| --- | --- | --- | --- |
| 7 | `seatd.service` failed 25× across every boot | packaged unit has `ProtectSystem=strict`, which makes `/run` read-only, so `/run/seatd.sock` cannot be created; restart loop → `start-limit-hit`. Nothing uses it: Hyprland is on the logind session and no socket has ever existed. | `systemctl mask --now seatd.service` |
| 8 | `pkgfile-update.service` failed at every boot (10 boots) | it orders `After=network-online.target`, but `systemd-networkd-wait-online.service` is disabled, so that target is satisfied instantly, before DNS. pkgfile then cannot resolve any mirror. | drop-in `10-wait-for-dns.conf` with a 60 s DNS wait in `ExecStartPre` (no boot delay for anyone else) |
| 9 | 4 orphaned `-debug` packages (feroxbuster, ffuf, steghide, yay) | leftover | `pacman -Rns` |

## Not changed — your call

- **90 pending updates** (`checkupdates`). Run `sudo pacman -Syu`.
- **`/var/cache/pacman/pkg` is 6.0 GB.** `sudo paccache -rk1` (the timer already prunes, it is just behind).
- **`~/dev/personal/cyber` is not under version control.** 24 KB of your own lab tooling, no git, no history, no backup. `git init` + a remote would fix it.
- `~/dev/learning/{scripting,webflyx}` have no remote either; `scripting/bash/getrichquick.sh` is dirty.
- No snapshot tool installed (no timeshift/snapper) on a 96 GB root with 43 GB free. Worth deciding on before the next big upgrade.
- `sudo` needs a password (normal), so nothing system-level could be applied from this session.
- Two `lab doctor` amber items are by design (dashboard + gateway are on-demand, not failures).
- `~/AI-OS/00 - Dashboard/System Health.md` shows as dirty: its "AI CLIs" row changed 3/10 → 4/10 because `pi` became resolvable. Legit change, next autosync commits it.

## Verified after the fixes

- fresh `zsh -i`: `lab` → `~/.local/bin/lab` (learning engine), `cyberlab` → the range
- `lab stats` runs, `cyberlab work` / `cyberlab ls` run, `bash -n cyberlab` clean
- nested shell PATH has no duplicates
- `lab doctor`: 0 red, 2 amber (by design), kernel drift in sync
- `cyberlab doctor`: 16 passed, 0 failed
- `pacman -Dk`: no database errors
