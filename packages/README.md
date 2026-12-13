# Package manifests

Two files, two different jobs — they are not meant to be identical:

| File | Role | Size (2026-12-13) |
|---|---|---|
| `../install.sh` (`*_PKGS` arrays) | **what the installer installs**, split by role | 145 declared |
| `pacman-packages.txt` | exact snapshot of the explicit packages on this machine | 235 |
| `aur-packages.txt` | AUR packages actually installed via `yay`/`paru` | 4 |

`pacman-packages.txt` is a **snapshot**, not an install list: it contains base
packages, firmware, drivers and apps the installer deliberately leaves alone
(`base`, `linux`, `linux-headers`, `grub`, `firefox`, `sddm`, `vim`, `nano`,
`uwsm`, `tuned`, ...). Regenerate it, never hand-edit it:

```bash
pacman -Qqe | sort > packages/pacman-packages.txt
pacman -Qqm | sort > packages/aur-packages.txt   # AUR / foreign only
```

## Drift check (how to re-run it)

```bash
# declared by install.sh vs actually present on this machine
grep -oE '\b[a-z0-9][a-z0-9@._+-]*\b' <(sed -n '/_PKGS=(/,/)/p' install.sh) | sort -u > /tmp/declared
comm -13 <(pacman -Q | awk '{print $1}' | sort -u) /tmp/declared
```

## State as of 2026-12-13 (this machine)

Resolved in this pass:

| Problem | Fix |
|---|---|
| `delta` declared, package is called `git-delta` in current Arch | renamed in `SHELL/DEV_PKGS` |
| `nm-applet` declared as a package (it is only a binary; the package is `network-manager-applet`) | removed |
| `rofi-wayland` declared, but `rofi-wayland` was merged back into `rofi` | now `rofi` |
| `btrfs-progs` installed on every machine although `/` is ext4 | installed only when `findmnt /` reports btrfs |
| `tlp`/`tlp-rdw` declared, but this machine runs `tuned` + `tuned-ppd` (TLP conflicts) | laptop tier now installs `tuned tuned-ppd powertop` |
| nvidia tier installed `nvidia-utils nvidia-settings` while the machine runs `nvidia-open-dkms` + PRIME | tier now declares `nvidia-open-dkms nvidia-utils nvidia-prime lib32-nvidia-utils` |
| `.zshrc` sources `zsh-autosuggestions`, `zsh-syntax-highlighting`, `zsh-completions`, but the installer never installed them | added to `SHELL_PKGS` |
| Catppuccin Mocha uses JetBrainsMono Nerd Font, but no font package was declared | `ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols` added to `APP_PKGS` |
| Snapshot was 48 packages stale (187 vs 235) | regenerated |
| `aur-packages.txt` listed `paru`, `brave-bin`, `google-chrome` and the three `catppuccin-*` AUR themes — none installed | regenerated from `pacman -Qqm`: `opencode-bin rr-bin sfml2 yay` |

Still true and deliberate:

- The three AUR `catppuccin-*` entries in `install.sh` are declared but are **not**
  installed from the AUR on this machine: the theme is deployed from
  `~/.local/share/themes/catppuccin-mocha-blue-standard+default` and
  `~/.local/share/icons/{Catppuccin Mocha Dark,catppuccin-mocha-dark-cursors}`
  (hand-installed). The look is correct; installing the AUR packages would write
  a second, differently named theme into `/usr/share`. Leave as is unless you
  want the AUR versions.
- `install.sh` declares a wide developer toolchain (docker, kubectl, terraform,
  aws-cli, azure-cli, google-cloud-cli, ansible, minikube, k9s, php, ruby,
  kotlin, dotnet, dart, julia, bun/deno/pnpm/yarn). This machine does not have
  those; install them only if you want them:

  ```bash
  sudo bash ~/dotfiles-archsetup/scripts/sysfix.sh --with-vm --with-db
  ```

## The tier-1 set (small, safe, declared)

`cpupower thermald usbutils dmidecode dosfstools ntfs-3g gptfdisk libva-utils stow`

```bash
sudo bash ../scripts/sysfix.sh --dry-run   # review
sudo bash ../scripts/sysfix.sh             # apply
```

## Recovering from an interrupted upgrade (2026-12-13)

A `pacman -Syu` that is killed mid-write leaves entries in
`/var/lib/pacman/local/<pkg>/` with a zero-byte `desc` and/or `files`. Those
packages then "own" nothing, so their own files look unowned and the next
upgrade aborts before installing anything:

```
error: failed to commit transaction (conflicting files)
python-filelock: /usr/lib/python3.14/site-packages/filelock/__init__.py exists in filesystem
```

On this machine that hit 13 packages with hollow entries (`procps-ng`, `tmux`,
`thunar`, `uv`, `ruff`, `yt-dlp`, `shellcheck`, `python-filelock`,
`python-argcomplete`, `python-distlib`, `python-idna`, `python-pbs-installer`,
`python-python-discovery`) and 6 with a lost file list only (`base`,
`base-devel`, `ca-certificates`, `dbus-units`, `gcc-libs`, `linux-firmware`).
`python-filelock`'s payload was also truncated to 70 zero-length files.

```bash
bash scripts/pkgrepair.sh --check     # read-only: list the holes
sudo bash scripts/pkgrepair.sh --fix  # rewrite hollow entries, then -Syu
```

No ext4 or I/O errors appeared in any boot journal, so this was a killed
transaction, not failing storage. `pacman -Qo <file>` reporting "No package
owns" is the fastest tell that the database lost a file list.
