#!/bin/bash
# ╔═══════════════════════════════════════════════════════════╗
# ║  Arch Linux Dotfiles — Intelligent Installer             ║
# ║  Catppuccin Mocha Glassmorphic Setup                     ║
# ║  Auto-detects hardware · Adapts theme · Blazing fast     ║
# ╚═══════════════════════════════════════════════════════════╝
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_DIR="$HOME/.config"

# ── Colors ────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAUVE='\033[0;35m'
TEAL='\033[0;36m'
NC='\033[0m'
BOLD='\033[1m'

header() {
  clear
  echo -e "${MAUVE}"
  cat << 'EOF'
  ╔═══════════════════════════════════════════════════════════╗
  ║                                                           ║
  ║     ██╗███╗   ██╗██╗   ██╗ ██████╗ ██╗ ██████╗███████╗   ║
  ║     ██║████╗  ██║██║   ██║██╔═══██╗██║██╔════╝██╔════╝   ║
  ║     ██║██╔██╗ ██║██║   ██║██║   ██║██║██║     █████╗     ║
  ║     ██║██║╚██╗██║╚██╗ ██╔╝██║   ██║██║██║     ██╔══╝     ║
  ║     ██║██║ ╚████║ ╚████╔╝ ╚██████╔╝██║╚██████╗███████╗   ║
  ║     ╚═╝╚═╝  ╚═══╝  ╚═══╝   ╚═════╝ ╚═╝ ╚═════╝╚══════╝ ║
  ║                                                           ║
  ║        Catppuccin Mocha · Glassmorphic · Blazing Fast     ║
  ║                                                           ║
  ╚═══════════════════════════════════════════════════════════╝
EOF
  echo -e "${NC}"
}

info()    { echo -e "${BLUE}[INFO]${NC}  $1"; }
ok()      { echo -e "${GREEN}[OK]${NC}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
err()     { echo -e "${RED}[ERR]${NC}   $1"; }
step()    { echo -e "\n${MAUVE}${BOLD}═══ $1 ═══${NC}"; }
header2() { echo -e "\n${TEAL}${BOLD}─── $1 ───${NC}"; }

link() {
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    warn "Backing up $dst → ${dst}.bak"
    mv "$dst" "${dst}.bak"
  fi
  ln -sf "$src" "$dst"
  ok "Linked $(basename "$dst")"
}

confirm() {
  local msg="$1" default="${2:-y}"
  local prompt
  if [ "$default" = "y" ]; then
    prompt="${msg} [Y/n]: "
  else
    prompt="${msg} [y/N]: "
  fi
  read -rp "$(echo -e "${TEAL}$prompt${NC}")" choice
  choice="${choice:-$default}"
  [[ "$choice" =~ ^[Yy] ]]
}

# ══════════════════════════════════════════════════════════
#  HARDWARE DETECTION
# ══════════════════════════════════════════════════════════
detect_hardware() {
  step "Scanning Hardware"

  # CPU
  CPU_MODEL=$(lscpu | grep "Model name" | sed 's/.*:\s*//' | head -1)
  CPU_CORES=$(lscpu | grep "^CPU(s):" | awk '{print $2}')
  CPU_VENDOR=$(lscpu | grep "Vendor ID" | awk '{print $3}')
  ok "CPU: $CPU_MODEL ($CPU_CORES cores)"

  # RAM
  RAM_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
  RAM_GB=$((RAM_KB / 1024 / 1024))
  ok "RAM: ${RAM_GB}GB"

  # GPU
  GPU_INFO=$(lspci | grep -iE "VGA|3D|Display" | head -1)
  if grep -qi "intel" <<<"$GPU_INFO"; then
    GPU_TYPE="intel"
    GPU_NAME=$(echo "$GPU_INFO" | sed 's/.*: //')
  elif grep -qi "nvidia" <<<"$GPU_INFO"; then
    GPU_TYPE="nvidia"
    GPU_NAME=$(echo "$GPU_INFO" | sed 's/.*: //')
  elif grep -qi "amd\|radeon" <<<"$GPU_INFO"; then
    GPU_TYPE="amd"
    GPU_NAME=$(echo "$GPU_INFO" | sed 's/.*: //')
  else
    GPU_TYPE="unknown"
    GPU_NAME=$(echo "$GPU_INFO" | sed 's/.*: //')
  fi
  ok "GPU: $GPU_NAME ($GPU_TYPE)"

  # Storage
  STORAGE_TYPE="unknown"
  STORAGE_SIZE="unknown"
  if [ -f /sys/block/sda/queue/rotational ]; then
    ROT=$(cat /sys/block/sda/queue/rotational 2>/dev/null || echo "0")
    if [ "$ROT" = "0" ]; then
      STORAGE_TYPE="SSD"
    else
      STORAGE_TYPE="HDD"
    fi
  elif [ -f /sys/block/nvme0n1/queue/rotational ]; then
    STORAGE_TYPE="NVMe"
  fi
  STORAGE_SIZE=$(lsblk -dno SIZE /dev/sda 2>/dev/null | head -1 | xargs || echo "unknown")
  ok "Storage: $STORAGE_TYPE ($STORAGE_SIZE)"

  # Screen Resolution
  SCREEN_RES="1920x1080"
  if command -v xrandr &>/dev/null; then
    SCREEN_RES=$(xrandr 2>/dev/null | grep " connected" | grep -oP '\d+x\d+' | head -1 || echo "1920x1080")
  elif [ -d /sys/class/drm ]; then
    for conn in /sys/class/drm/card*-*; do
      if [ -f "$conn/status" ] && grep -q "connected" "$conn/status" 2>/dev/null; then
        if [ -f "$conn/modes" ]; then
          SCREEN_RES=$(head -1 "$conn/modes" 2>/dev/null | xargs || echo "1920x1080")
          break
        fi
      fi
    done
  fi
  ok "Resolution: $SCREEN_RES"

  # Laptop Detection
  IS_LAPTOP=false
  if [ -d /sys/class/power_supply/BAT0 ] || [ -d /sys/class/power_supply/BAT1 ]; then
    IS_LAPTOP=true
    ok "Form factor: Laptop (battery detected)"
  elif grep -qi "laptop\|notebook" /sys/class/dmi/id/product-name 2>/dev/null; then
    IS_LAPTOP=true
    ok "Form factor: Laptop (DMI match)"
  else
    ok "Form factor: Desktop"
  fi

  # Bootloader
  BOOTLOADER="unknown"
  if [ -d /boot/EFI/visor ]; then
    BOOTLOADER="visor"
  elif [ -d /boot/loader ]; then
    BOOTLOADER="systemd-boot"
  elif [ -f /boot/grub/grub.cfg ]; then
    BOOTLOADER="grub"
  fi
  ok "Bootloader: $BOOTLOADER"

  # Internet
  NET_INTERFACE=$(ip route show default 2>/dev/null | awk '/dev/{print $5}' | head -1 || echo "unknown")
  ok "Network: $NET_INTERFACE"

  echo ""
}

# ══════════════════════════════════════════════════════════
#  INTELLIGENT CONFIGURATION
# ══════════════════════════════════════════════════════════
configure_intelligently() {
  step "Intelligent Configuration"

  # ── Opacity based on RAM (more RAM = more blur allowed) ──
  if [ "$RAM_GB" -ge 32 ]; then
    OPACITY_ACTIVE="0.98"
    OPACITY_INACTIVE="0.95"
    BLUR_SIZE="14"
    BLUR_PASSES="5"
    BLUR_BRIGHTNESS="1.35"
  elif [ "$RAM_GB" -ge 16 ]; then
    OPACITY_ACTIVE="0.96"
    OPACITY_INACTIVE="0.92"
    BLUR_SIZE="12"
    BLUR_PASSES="4"
    BLUR_BRIGHTNESS="1.25"
  elif [ "$RAM_GB" -ge 8 ]; then
    OPACITY_ACTIVE="0.94"
    OPACITY_INACTIVE="0.88"
    BLUR_SIZE="10"
    BLUR_PASSES="3"
    BLUR_BRIGHTNESS="1.15"
  else
    OPACITY_ACTIVE="0.92"
    OPACITY_INACTIVE="0.85"
    BLUR_SIZE="8"
    BLUR_PASSES="2"
    BLUR_BRIGHTNESS="1.0"
  fi
  ok "Opacity: active=$OPACITY_ACTIVE inactive=$OPACITY_INACTIVE (based on ${RAM_GB}GB RAM)"

  # ── Shadows based on GPU ──
  case "$GPU_TYPE" in
    nvidia)
      SHADOW_ENABLED="true"
      SHADOW_RANGE="10"
      ok "Shadows: Enhanced (dedicated GPU)"
      ;;
    amd)
      SHADOW_ENABLED="true"
      SHADOW_RANGE="8"
      ok "Shadows: Standard (AMD GPU)"
      ;;
    intel)
      SHADOW_ENABLED="true"
      SHADOW_RANGE="6"
      ok "Shadows: Lightweight (integrated GPU)"
      ;;
    *)
      SHADOW_ENABLED="true"
      SHADOW_RANGE="6"
      ok "Shadows: Lightweight (unknown GPU)"
      ;;
  esac

  # ── Gaps based on screen resolution ──
  RES_X=$(echo "$SCREEN_RES" | cut -d'x' -f1)
  if [ "${RES_X:-1920}" -ge 2560 ]; then
    GAPS_IN="8"
    GAPS_OUT="14"
    ok "Gaps: Large (HiDPI/ultrawide)"
  elif [ "${RES_X:-1920}" -ge 1920 ]; then
    GAPS_IN="6"
    GAPS_OUT="10"
    ok "Gaps: Standard (1080p+)"
  else
    GAPS_IN="4"
    GAPS_OUT="8"
    ok "Gaps: Compact (low resolution)"
  fi

  # ── Swappiness based on storage type ──
  case "$STORAGE_TYPE" in
    NVMe)
      SWAPPINESS="120"
      ok "Swappiness: $SWAPPINESS (NVMe fast)"
      ;;
    SSD)
      SWAPPINESS="180"
      ok "Swappiness: $SWAPPINESS (SATA SSD, zram preferred)"
      ;;
    HDD)
      SWAPPINESS="10"
      ok "Swappiness: $SWAPPINESS (HDD, avoid swap)"
      ;;
    *)
      SWAPPINESS="100"
      ok "Swappiness: $SWAPPINESS (default)"
      ;;
  esac

  # ── Laptop-specific settings ──
  if $IS_LAPTOP; then
    ok "Laptop mode: battery optimization, touchpad, brightness keys enabled"
  else
    ok "Desktop mode: performance-first, no battery management"
  fi

  # ── Microcode ──
  MICROCODE="intel-ucode"
  if grep -qi "amd" <<<"$CPU_VENDOR"; then
    MICROCODE="amd-ucode"
  fi
  ok "Microcode: $MICROCODE"
}

# ══════════════════════════════════════════════════════════
#  PREFLIGHT CHECKS
# ══════════════════════════════════════════════════════════
preflight() {
  step "Preflight Checks"

  if ! grep -qi "arch" /etc/os-release 2>/dev/null; then
    err "This installer is for Arch Linux only."
    exit 1
  fi
  ok "Arch Linux detected"

  if [ -d /sys/firmware/efi ]; then
    ok "UEFI system detected"
  else
    # BIOS/legacy boot still works; only the bootloader step is skipped later.
    warn "Legacy BIOS boot — bootloader configuration will be skipped"
  fi

  if ! ping -c1 archlinux.org &>/dev/null; then
    err "No internet connection."
    exit 1
  fi
  ok "Internet connected"

  if command -v yay &>/dev/null; then
    AUR_HELPER="yay"
  elif command -v paru &>/dev/null; then
    AUR_HELPER="paru"
  else
    AUR_HELPER=""
    warn "No AUR helper found (will install yay)"
  fi
}

# ══════════════════════════════════════════════════════════
#  COMPONENT SELECTION
# ══════════════════════════════════════════════════════════
select_components() {
  step "What would you like to install?"

  INSTALL_DESKTOP=false
  INSTALL_TERMINAL=false
  INSTALL_SHELL=false
  INSTALL_DEV=false
  INSTALL_APPS=false
  INSTALL_SYSTEM=false
  INSTALL_CYBER=false
  INSTALL_ALL=false

  choice=$(select_menu "Installation Scope" \
    "🎯 Everything (Recommended — full setup)" \
    "🖥  Desktop (Hyprland + Waybar + Rofi + Dunst)" \
    "💻 Terminal (Kitty + Alacritty + Neovim + Tmux)" \
    "🐚 Shell (Zsh + Fish + Starship + Oh My Posh)" \
    "⌨  Dev Tools (Git + Lazygit + Bat + Fastfetch)" \
    "📦 Apps (Obsidian + Kvantum + GTK themes)" \
    "⚡ System Tuning (Sysctl + Cpupower + Microcode)" \
    "🛡  Cyber range (cyberlab + libvirt/QEMU/podman)" \
    "🔧 Custom (pick each component)")

  case "$choice" in
    1) INSTALL_ALL=true ;;
    2) INSTALL_DESKTOP=true ;;
    3) INSTALL_TERMINAL=true ;;
    4) INSTALL_SHELL=true ;;
    5) INSTALL_DEV=true ;;
    6) INSTALL_APPS=true ;;
    7) INSTALL_SYSTEM=true ;;
    8) INSTALL_CYBER=true ;;
    9)
      echo ""
      confirm "  Install Desktop (Hyprland/Waybar/Rofi)?" y && INSTALL_DESKTOP=true
      confirm "  Install Terminals (Kitty/Alacritty)?" y && INSTALL_TERMINAL=true
      confirm "  Install Shell (Zsh/Fish/Starship)?" y && INSTALL_SHELL=true
      confirm "  Install Dev Tools (Git/Lazygit/Bat)?" y && INSTALL_DEV=true
      confirm "  Install Apps (Obsidian/Kvantum/GTK)?" y && INSTALL_APPS=true
      confirm "  Apply System Tuning?" y && INSTALL_SYSTEM=true
      confirm "  Install the Cyber range (cyberlab + VM tooling)?" y && INSTALL_CYBER=true
      ;;
    *) err "Invalid choice"; exit 1 ;;
  esac

  if $INSTALL_ALL; then
    INSTALL_DESKTOP=true
    INSTALL_TERMINAL=true
    INSTALL_SHELL=true
    INSTALL_DEV=true
    INSTALL_APPS=true
    INSTALL_SYSTEM=true
    INSTALL_CYBER=true
  fi

  echo ""
  info "Components selected:"
  $INSTALL_DESKTOP   && echo -e "  ${GREEN}✓${NC} Desktop"
  $INSTALL_TERMINAL  && echo -e "  ${GREEN}✓${NC} Terminals"
  $INSTALL_SHELL     && echo -e "  ${GREEN}✓${NC} Shell"
  $INSTALL_DEV       && echo -e "  ${GREEN}✓${NC} Dev Tools"
  $INSTALL_APPS      && echo -e "  ${GREEN}✓${NC} Apps"
  $INSTALL_SYSTEM    && echo -e "  ${GREEN}✓${NC} System Tuning"
  $INSTALL_CYBER     && echo -e "  ${GREEN}✓${NC} Cyber range"
  echo ""
}

select_menu() {
  local title="$1"
  shift
  local options=("$@")
  echo -e "\n${MAUVE}${BOLD}  $title${NC}\n"
  for i in "${!options[@]}"; do
    echo -e "  ${TEAL}$((i+1)))${NC} ${options[$i]}"
  done
  echo ""
  read -rp "$(echo -e "${TEAL}  Select [1-${#options[@]}]: ${NC}")" choice
  echo "$choice"
}

# ══════════════════════════════════════════════════════════
#  PACKAGE INSTALLATION
# ══════════════════════════════════════════════════════════
install_packages() {
  step "Installing Packages"

  CORE_PKGS=(
    base-devel git curl wget sudo
    networkmanager network-manager-applet
    bash-completion man-db man-pages
  )

  DESKTOP_PKGS=(
    hyprland hyprlock hyprpaper hypridle hyprpolkitagent
    # `rofi-wayland` was merged back into `rofi`; `wofi` is not used by these
    # configs, and `nm-applet` is only a binary name (provided by
    # network-manager-applet, listed in CORE_PKGS).
    waybar rofi dunst
    wl-clipboard cliphist grim slurp
    xdg-desktop-portal-hyprland
    polkit-gnome blueman
    pipewire pipewire-pulse pipewire-alsa wireplumber
    brightnessctl upower
    papirus-icon-theme
    qt6ct kvantum
  )

  TERMINAL_PKGS=(
    kitty alacritty neovim tmux
  )

  SHELL_PKGS=(
    zsh fish starship
    zoxide fzf fd bat eza
    the_silver_searcher
    # .zshrc sources these three; without them the shell loses completions,
    # autosuggestions and syntax highlighting.
    zsh-autosuggestions zsh-syntax-highlighting zsh-completions
  )

  DEV_PKGS=(
    github-cli git-delta lazygit
    python python-pip nodejs npm
    clang lld llvm lldb cmake ninja meson ccache gdb
    rustup rust-analyzer
    go gopls delve golangci-lint
    bun deno pnpm yarn typescript prettier eslint
    typescript-language-server vscode-json-languageserver
    vscode-css-languageserver vscode-html-languageserver
    python-pipx uv python-black ruff mypy python-poetry
    python-pytest python-virtualenv ipython pyright
    php composer
    ruby ruby-bundler
    lua51 luarocks lua51-luarocks lua-language-server
    jdk-openjdk maven gradle kotlin
    dotnet-sdk dart julia
    docker docker-compose docker-buildx
    kubectl helm terraform aws-cli azure-cli google-cloud-cli
    ansible minikube k9s
    shellcheck shfmt tree-sitter-cli
  )

  APP_PKGS=(
    fastfetch obsidian
    qt6-base qt6-wayland gtk3 gtk4
    # Catppuccin Mocha typography
    ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols
  )

  SYSTEM_PKGS=()
  if [ "$MICROCODE" = "intel-ucode" ]; then
    SYSTEM_PKGS+=(intel-ucode)
  else
    SYSTEM_PKGS+=(amd-ucode)
  fi
  # btrfs-progs is only needed on a btrfs root; / is ext4 here, so it is
  # installed conditionally instead of on every machine.
  SYSTEM_PKGS+=(cpupower linux-firmware zram-generator ananicy-cpp earlyoom irqbalance thermald pacman-contrib)
  if [ "$(findmnt -n -o FSTYPE / 2>/dev/null)" = "btrfs" ]; then
    SYSTEM_PKGS+=(btrfs-progs)
  fi

  # Laptop power management. This machine runs tuned + tuned-ppd (power-profiles
  # daemon provider); TLP conflicts with those, so it is only a fallback.
  if $IS_LAPTOP; then
    SYSTEM_PKGS+=(tuned tuned-ppd powertop)
  fi

  # GPU-specific packages
  case "$GPU_TYPE" in
    nvidia)
      # This machine uses the open kernel modules + PRIME offload, with 32-bit
      # libs for Steam/Wine. nvidia-settings is not installed here.
      DESKTOP_PKGS+=(nvidia-open-dkms nvidia-utils nvidia-prime lib32-nvidia-utils)
      ;;
    amd)
      DESKTOP_PKGS+=(mesa vulkan-radeon libva-mesa-driver)
      ;;
    intel)
      DESKTOP_PKGS+=(mesa intel-media-driver libva-intel-driver)
      ;;
  esac

  AUR_PKGS=(
    catppuccin-gtk-theme-mocha
    catppuccin-cursors-mocha
    kvantum-theme-catppuccin-git
  )

  PACKAGES=()
  $INSTALL_DESKTOP  && PACKAGES+=("${DESKTOP_PKGS[@]}")
  $INSTALL_TERMINAL && PACKAGES+=("${TERMINAL_PKGS[@]}")
  $INSTALL_SHELL    && PACKAGES+=("${SHELL_PKGS[@]}")
  $INSTALL_DEV      && PACKAGES+=("${DEV_PKGS[@]}")
  $INSTALL_APPS     && PACKAGES+=("${APP_PKGS[@]}")
  $INSTALL_SYSTEM   && PACKAGES+=("${SYSTEM_PKGS[@]}")
  PACKAGES+=("${CORE_PKGS[@]}")

  mapfile -t PACKAGES < <(printf '%s\n' "${PACKAGES[@]}" | sort -u)

  info "Installing ${#PACKAGES[@]} packages..."
  sudo pacman -S --needed --noconfirm "${PACKAGES[@]}" || {
    warn "Some packages may have failed, continuing..."
  }

  if [ -n "$AUR_HELPER" ] && $INSTALL_APPS; then
    info "Installing AUR packages..."
    $AUR_HELPER -S --needed --noconfirm "${AUR_PKGS[@]}" || true
  elif [ -z "$AUR_HELPER" ] && $INSTALL_APPS; then
    warn "Skipping AUR packages (no AUR helper)."
  fi

  ok "Packages installed"
}

# ══════════════════════════════════════════════════════════
#  CYBER RANGE
# ══════════════════════════════════════════════════════════
install_cyber_range() {
  $INSTALL_CYBER || return 0
  step "Cyber Range (cyberlab)"

  if [ ! -x "$DOTFILES_DIR/cyber/bin/cyberlab" ]; then
    warn "cyber/bin/cyberlab missing from this checkout — skipping range setup"
    return 0
  fi

  # VM/QEMU libvirt stack + container attack shell. The range stays air-gapped:
  # nothing here adds a host route or NAT rule (see cyber/bootstrap.sh).
  local -a pkgs=(libvirt qemu-full podman openvpn nmap tmux bridge-utils dnsmasq)
  info "Installing range tooling (${#pkgs[@]} packages)..."
  sudo pacman -S --needed --noconfirm "${pkgs[@]}" || warn "Some range packages failed"

  sudo usermod -aG libvirt,kvm "$USER" 2>/dev/null || true
  sudo systemctl enable --now libvirtd.service 2>/dev/null || warn "Could not enable libvirtd"

  link "$DOTFILES_DIR/cyber/bin/cyberlab" "$HOME/.local/bin/cyberlab"

  ok "Cyber range CLI linked: $HOME/.local/bin/cyberlab"
  info "Next (root, once):    pkexec $DOTFILES_DIR/cyber/bootstrap.sh"
  info "Then (big download):  cyberlab build-kali-vm   # ~3.9 GB Kali base"
  info "Offline instead:      cyberlab up && cyberlab spawn target1"
}

# ══════════════════════════════════════════════════════════
#  DEV TOOLCHAIN INIT
# ══════════════════════════════════════════════════════════
setup_dev_toolchains() {
  $INSTALL_DEV || return 0
  step "Configuring Dev Toolchains"

  if command -v rustup &>/dev/null; then
    rustup default stable &>/dev/null || warn "Could not set default Rust toolchain"
    rustup component add clippy rustfmt rust-analyzer &>/dev/null || true
    ok "Rust toolchain (rustc/cargo/clippy/rustfmt/rust-analyzer)"
  fi

  if command -v docker &>/dev/null; then
    sudo usermod -aG docker "$USER" &>/dev/null || true
    sudo systemctl enable --now docker &>/dev/null || warn "Could not enable Docker"
    ok "Docker enabled — log out/in for group access"
  fi
}

# ══════════════════════════════════════════════════════════
#  APPLY INTELLIGENT CONFIG
# ══════════════════════════════════════════════════════════
apply_intelligent_config() {
  step "Applying Hardware-Optimized Config"

  # ── Hyprland ──
  if $INSTALL_DESKTOP || $INSTALL_ALL; then
    header2 "Hyprland"

    # Whitespace-tolerant: the Lua config aligns keys with padding that may
    # change, so match on "key<spaces>= value" rather than a fixed column.
    HYPR_CFG="$CONFIG_DIR/hypr/hyprland.lua"
    sed -i \
      -e "s/^\(\s*\)active_opacity\s*=\s*[0-9.]*/\1active_opacity    = $OPACITY_ACTIVE/" \
      -e "s/^\(\s*\)inactive_opacity\s*=\s*[0-9.]*/\1inactive_opacity  = $OPACITY_INACTIVE/" \
      -e "s/^\(\s*\)gaps_in\s*=\s*[0-9]*/\1gaps_in              = $GAPS_IN/" \
      -e "s/^\(\s*\)gaps_out\s*=\s*[0-9]*/\1gaps_out             = $GAPS_OUT/" \
      "$HYPR_CFG" 2>/dev/null || true
    # Blur/shadow keys appear more than once in the file, so scope them to the
    # blur { } and shadow { } blocks by rewriting only the first match in each.
    awk -v bs="$BLUR_SIZE" -v bp="$BLUR_PASSES" -v bb="$BLUR_BRIGHTNESS" \
        -v sr="$SHADOW_RANGE" -v se="$SHADOW_ENABLED" '
      /^\s*blur\s*=\s*\{/      { inblur=1 }
      /^\s*shadow\s*=\s*\{/    { inshadow=1 }
      /^\s*\}/                 { inblur=0; inshadow=0 }
      inblur && /^\s*size\s*=/       { sub(/=\s*[0-9]+/, "= " bs); print; next }
      inblur && /^\s*passes\s*=/     { sub(/=\s*[0-9]+/, "= " bp); print; next }
      inblur && /^\s*brightness\s*=/ { sub(/=\s*[0-9.]+/, "= " bb); print; next }
      inshadow && /^\s*enabled\s*=/   { sub(/=\s*(true|false)/, "= " se); print; next }
      inshadow && /^\s*range\s*=/     { sub(/=\s*[0-9]+/, "= " sr); print; next }
      { print }
    ' "$HYPR_CFG" > "$HYPR_CFG.tmp" 2>/dev/null && mv "$HYPR_CFG.tmp" "$HYPR_CFG"

    ok "Hyprland: opacity=$OPACITY_ACTIVE, blur=${BLUR_SIZE}px/${BLUR_PASSES}pass, gaps=${GAPS_IN}/${GAPS_OUT}"

    # Laptop touchpad
    if $IS_LAPTOP; then
      sed -i 's/natural_scroll = false,/natural_scroll = true,/' "$CONFIG_DIR/hypr/hyprland.lua" 2>/dev/null || true
      ok "Hyprland: natural scroll enabled (laptop)"
    fi
  fi

  # ── Sysctl ──
  if $INSTALL_SYSTEM || $INSTALL_ALL; then
    header2 "Sysctl"

    # One authoritative filename AND one authoritative value set, shared with
    # root-setup.sh, scripts/sysfix.sh and scripts/portable-install.sh. The
    # tracked file is the source of truth; the heredoc is only a fallback for
    # installs from a partial checkout.  Competing filenames are removed below
    # so the effective value is deterministic instead of "whichever sorts
    # last" — that drift is what produced swappiness 10 / 150 / 180 in three
    # different files.
    if [ -f "$DOTFILES_DIR/system/sysctl.d/99-performance.conf" ]; then
      sudo install -Dm644 "$DOTFILES_DIR/system/sysctl.d/99-performance.conf" \
        /etc/sysctl.d/99-performance.conf
    else
      cat > /tmp/99-performance.conf << SYSEOF
# Hardware-tuned — installer fallback (no system/sysctl.d/ in this checkout)
# CPU: $CPU_MODEL | RAM: ${RAM_GB}GB | Storage: $STORAGE_TYPE
vm.swappiness = $SWAPPINESS
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5
vm.vfs_cache_pressure = 50
vm.min_free_kbytes = $(( RAM_KB / 128 ))
vm.watermark_scale_factor = 125
vm.watermark_boost_factor = 1
net.core.somaxconn = 4096
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
fs.inotify.max_user_watches = 1048576
SYSEOF
      sudo install -Dm644 /tmp/99-performance.conf /etc/sysctl.d/99-performance.conf
      rm -f /tmp/99-performance.conf
    fi
    sudo rm -f /etc/sysctl.d/99-optimize.conf /etc/sysctl.d/99-desktop-tuning.conf \
               /etc/sysctl.d/99-dotfiles-exquisite.conf
    sudo sysctl --system 2>/dev/null || true
    ok "Sysctl: swappiness=$(sysctl -n vm.swappiness 2>/dev/null || echo "$SWAPPINESS")"

    # CPU governor is owned by tuned on this machine (tuned + tuned-ppd).
    # /etc/default/cpupower-service.conf belongs to the `cpupower` package, so a
    # package upgrade silently reverted a plain `cp` of GOVERNOR there. If a
    # governor must be pinned independently, use a drop-in, not the packaged
    # file:
    #   /etc/systemd/system/cpupower.service.d/governor.conf
    #   [Service]\nExecStart=\nExecStart=/usr/bin/cpupower frequency-set -g performance
    # Leave cpupower.service disabled while tuned is active: two managers
    # setting the governor is how the value ends up random per boot.
    ok "CPU governor: owned by tuned (cpupower.service left disabled)"

    # Enable services
    info "Enabling services..."
    for svc in NetworkManager earlyoom ananicy-cpp irqbalance thermald; do
      sudo systemctl enable --now "$svc.service" 2>/dev/null || true
    done

    # Laptop services — tuned owns power management here (see the package block
    # above: tuned + tuned-ppd + powertop). TLP is never installed, so enabling
    # tlp.service only ever produced a silent "not found"; enabling both would
    # be the classic TLP/tuned fight. Sleep is left working: hypridle locks the
    # screen before suspend, which assumes suspend is allowed.
    if $IS_LAPTOP; then
      sudo systemctl enable --now tuned.service 2>/dev/null || true
      sudo systemctl enable --now tuned-ppd.service 2>/dev/null || true
      ok "tuned + tuned-ppd enabled for battery/power profiles"
    fi

  fi
}

# ══════════════════════════════════════════════════════════
#  TRACKED THEMES
# ══════════════════════════════════════════════════════════
apply_tracked_themes() {
  step "Applying Tracked Catppuccin Mocha Themes"

  if command -v gsettings &>/dev/null; then
    gsettings set org.gnome.desktop.interface gtk-theme 'catppuccin-mocha-blue-standard+default' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface cursor-theme 'Catppuccin Mocha Dark' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface font-name 'JetBrainsMono Nerd Font 10' 2>/dev/null || true
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
  fi

  if command -v fc-cache &>/dev/null; then
    fc-cache -f >/dev/null 2>&1 || true
  fi

  if command -v sddm &>/dev/null; then
    if [ "$(id -u)" -eq 0 ]; then
      bash "$DOTFILES_DIR/sddm/install.sh" || warn "Could not install SDDM theme"
    elif command -v sudo &>/dev/null; then
      sudo bash "$DOTFILES_DIR/sddm/install.sh" || warn "Could not install SDDM theme"
    elif command -v pkexec &>/dev/null; then
      pkexec bash "$DOTFILES_DIR/sddm/install.sh" || warn "Could not install SDDM theme"
    else
      warn "Root privileges required for SDDM theme"
    fi
  fi

  ok "Tracked terminal, shell, desktop, GTK, Kvantum, SDDM, and environment themes restored"
}

# ══════════════════════════════════════════════════════════
#  LINK DOTFILES
# ══════════════════════════════════════════════════════════
link_dotfiles() {
  step "Linking Dotfiles"

  # Make the clone work for this username before anything is linked.
  [ -f "$DOTFILES_DIR/scripts/relocate-home.sh" ] && \
    bash "$DOTFILES_DIR/scripts/relocate-home.sh" || true

  if $INSTALL_SHELL || $INSTALL_ALL; then
    link "$DOTFILES_DIR/.zshrc"        "$HOME/.zshrc"
    link "$DOTFILES_DIR/.bashrc"       "$HOME/.bashrc"
    link "$DOTFILES_DIR/.bash_profile" "$HOME/.bash_profile"
    link "$DOTFILES_DIR/.profile"      "$HOME/.profile"
    link "$DOTFILES_DIR/.tmux.conf"    "$HOME/.tmux.conf"
    link "$DOTFILES_DIR/.gitconfig"    "$HOME/.gitconfig"
  fi

  if $INSTALL_DESKTOP || $INSTALL_ALL; then
    for app in hypr rofi waybar dunst; do
      [ -d "$DOTFILES_DIR/config/$app" ] && link "$DOTFILES_DIR/config/$app" "$CONFIG_DIR/$app" || true
    done
  fi

  if $INSTALL_TERMINAL || $INSTALL_ALL; then
    for app in kitty alacritty nvim htop; do
      [ -d "$DOTFILES_DIR/config/$app" ] && link "$DOTFILES_DIR/config/$app" "$CONFIG_DIR/$app" || true
    done
    # htop/htoprc is a file inside the linked dir on this repo layout, so the
    # dir link above covers it; Qt file-dialog state is a single file.
    [ -f "$DOTFILES_DIR/config/QtProject.conf" ] && \
      link "$DOTFILES_DIR/config/QtProject.conf" "$CONFIG_DIR/QtProject.conf" || true
  fi

  if $INSTALL_SHELL || $INSTALL_ALL; then
    for app in fish lazygit bat fastfetch; do
      [ -d "$DOTFILES_DIR/config/$app" ] && link "$DOTFILES_DIR/config/$app" "$CONFIG_DIR/$app" || true
    done
    [ -f "$DOTFILES_DIR/config/starship/starship.toml" ] && \
      link "$DOTFILES_DIR/config/starship/starship.toml" "$CONFIG_DIR/starship.toml" || true
  fi

  if $INSTALL_APPS || $INSTALL_ALL; then
    for app in oh-my-posh obsidian environment.d Kvantum gtk-3.0 gtk-4.0 \
               Thunar xfce4; do
      [ -d "$DOTFILES_DIR/config/$app" ] && link "$DOTFILES_DIR/config/$app" "$CONFIG_DIR/$app" || true
    done
    # dolphinrc and the AI CLI config are single files inside directories that
    # hold runtime state (node_modules, plugins), so link only the file.
    [ -f "$DOTFILES_DIR/config/dolphinrc" ] && \
      link "$DOTFILES_DIR/config/dolphinrc" "$CONFIG_DIR/dolphinrc" || true
    [ -f "$DOTFILES_DIR/config/opencode/opencode.jsonc" ] && \
      link "$DOTFILES_DIR/config/opencode/opencode.jsonc" "$CONFIG_DIR/opencode/opencode.jsonc" || true
    # Shared AI CLI skill library + vault plugin (same files the Windows boot uses)
    for d in skills plugins; do
      [ -d "$DOTFILES_DIR/config/opencode/$d" ] && \
        link "$DOTFILES_DIR/config/opencode/$d" "$CONFIG_DIR/opencode/$d" || true
    done
    [ -f "$DOTFILES_DIR/config/mimeapps.list/mimeapps.list" ] && \
      link "$DOTFILES_DIR/config/mimeapps.list/mimeapps.list" "$CONFIG_DIR/mimeapps.list" || true

    # VS Code. Arch's `code` is code-oss, which reads "Code - OSS/User".
    for app in "Code" "Code - OSS"; do
      for f in settings.json keybindings.json tasks.json extensions.json; do
        [ -f "$DOTFILES_DIR/config/vscode/$f" ] && \
          link "$DOTFILES_DIR/config/vscode/$f" "$CONFIG_DIR/$app/User/$f" || true
      done
      for f in "$DOTFILES_DIR"/config/vscode/snippets/*.json; do
        [ -e "$f" ] && link "$f" "$CONFIG_DIR/$app/User/snippets/$(basename "$f")"
      done
    done

    # Cyber-Hub user service (dashboard reads both Obsidian vaults).
    [ -f "$DOTFILES_DIR/config/systemd/user/cyberpunk-hub.service" ] && \
      link "$DOTFILES_DIR/config/systemd/user/cyberpunk-hub.service" "$CONFIG_DIR/systemd/user/cyberpunk-hub.service" || true
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    systemctl --user enable cyberpunk-hub.service >/dev/null 2>&1 || true
  fi

  # A full install must end up with exactly the same links as link.sh, so the
  # two entry points can never drift apart again. link.sh is idempotent and
  # also wires the lab CLI/timers, which the per-component blocks above skip.
  if $INSTALL_ALL && [ -f "$DOTFILES_DIR/link.sh" ]; then
    bash "$DOTFILES_DIR/link.sh" >/dev/null 2>&1 || warn "link.sh reported a problem"
  fi

  ok "Dotfiles linked"
}

# ══════════════════════════════════════════════════════════
#  WIRE OBSIDIAN VAULTS
# ══════════════════════════════════════════════════════════
wire_vault() {
  local name="$1" repo="$2" dst="$HOME/$1"
  if [ -d "$dst/.git" ]; then
    ok "Vault already wired: $name"
    return
  fi
  if [ -n "$(ls -A "$dst" 2>/dev/null)" ]; then
    warn "Skipping $name: $dst is not empty and not a git repo"
    return
  fi
  if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
    gh repo clone "$repo" "$dst" >/dev/null 2>&1 && ok "Cloned vault: $name" || warn "Could not clone $name"
  else
    git clone "https://github.com/$repo.git" "$dst" >/dev/null 2>&1 && ok "Cloned vault: $name" || warn "Could not clone $name (auth?)"
  fi
}

wire_vaults() {
  step "Wiring Obsidian Vaults"
  command -v git >/dev/null 2>&1 || { warn "git not found; skipping vaults"; return; }
  wire_vault "AI-OS" "shaheerahmed-khan/AI-OS"
  wire_vault "AI History Vault" "shaheerahmed-khan/AI-History-Vault"
}

# ══════════════════════════════════════════════════════════
#  BOOTLOADER
# ══════════════════════════════════════════════════════════
configure_bootloader() {
  step "Configuring Bootloader"

  case "$BOOTLOADER" in
    visor)
      if ! grep -q "$MICROCODE" /boot/EFI/visor/boot.conf 2>/dev/null; then
        sudo sed -i "/^    kernel  = \\\\vmlinuz-linux$/i\\    initrd  = \\\\${MICROCODE}.img" /boot/EFI/visor/boot.conf
        ok "Added $MICROCODE to Visor"
      else
        ok "$MICROCODE already in Visor"
      fi
      ;;
    systemd-boot)
      for entry in /boot/loader/entries/*.conf; do
        if [ -f "$entry" ] && ! grep -q "$MICROCODE" "$entry"; then
          sudo sed -i "/^initrd /i initrd /${MICROCODE}.img" "$entry"
          ok "Added $MICROCODE to $(basename "$entry")"
        fi
      done
      ;;
    grub)
      # GRUB_EARLY_INITRD_LINUX_CUSTOM is the supported knob; the old
      # `initrd=/intel-ucode.img` injected into GRUB_CMDLINE_LINUX_DEFAULT is a
      # bootloader argument, not a kernel one, so it never loaded microcode on
      # its own.  root-setup.sh already uses this form — keep both identical.
      if ! grep -q "$MICROCODE" /etc/default/grub 2>/dev/null; then
        echo "GRUB_EARLY_INITRD_LINUX_CUSTOM=\"${MICROCODE}.img\"" | sudo tee -a /etc/default/grub >/dev/null
        sudo grub-mkconfig -o /boot/grub/grub.cfg
        ok "Added $MICROCODE to GRUB (GRUB_EARLY_INITRD_LINUX_CUSTOM)"
      elif ! grep -q "intel-ucode\|amd-ucode" /boot/grub/grub.cfg 2>/dev/null; then
        sudo grub-mkconfig -o /boot/grub/grub.cfg
        ok "Regenerated grub.cfg so the microcode initrd is picked up"
      fi
      ;;
    *)
      warn "No supported bootloader detected. Add $MICROCODE manually."
      ;;
  esac
}

# ══════════════════════════════════════════════════════════
#  SHELL
# ══════════════════════════════════════════════════════════
setup_shell() {
  step "Shell Setup"

  if $INSTALL_SHELL || $INSTALL_ALL; then
    if [ "$SHELL" != "$(which zsh)" ]; then
      chsh -s "$(which zsh)"
      ok "Default shell: zsh"
    else
      ok "zsh is already default shell"
    fi
  fi
}

# ══════════════════════════════════════════════════════════
#  FINISH
# ══════════════════════════════════════════════════════════
finish() {
  clear
  echo -e "${MAUVE}"
  cat << 'EOF'
  ╔═══════════════════════════════════════════════════════════╗
  ║                                                           ║
  ║                   ✅ INSTALLATION COMPLETE                ║
  ║                                                           ║
  ╚═══════════════════════════════════════════════════════════╝
EOF
  echo -e "${NC}"

  echo -e "  ${BOLD}Detected System:${NC}"
  echo -e "    CPU:     $CPU_MODEL"
  echo -e "    GPU:     $GPU_NAME"
  echo -e "    RAM:     ${RAM_GB}GB"
  echo -e "    Storage: $STORAGE_TYPE"
  echo -e "    Screen:  $SCREEN_RES"
  echo -e "    Type:    $(if $IS_LAPTOP; then echo 'Laptop'; else echo 'Desktop'; fi)"
  echo ""

  echo -e "  ${GREEN}Applied Settings:${NC}"
  echo -e "    Opacity:   $OPACITY_ACTIVE / $OPACITY_INACTIVE"
  echo -e "    Blur:      ${BLUR_SIZE}px, ${BLUR_PASSES} passes"
  echo -e "    Gaps:      ${GAPS_IN}in / ${GAPS_OUT}out"
  echo -e "    Swappiness: $SWAPPINESS"
  echo -e "    Microcode: $MICROCODE"
  $IS_LAPTOP && echo -e "    Battery:   TLP enabled"
  echo ""

  echo -e "  ${YELLOW}Next steps:${NC}"
  echo -e "    1. ${BOLD}sudo reboot${NC}"
  echo -e "    2. Log back in"
  echo -e "    3. Run ${BOLD}fastfetch${NC} to verify"
  echo ""
}

# ══════════════════════════════════════════════════════════
#  MAIN
# ══════════════════════════════════════════════════════════
main() {
  header
  preflight
  detect_hardware
  configure_intelligently
  select_components

  echo -e "\n${YELLOW}${BOLD}  Ready to install. This will take a few minutes.${NC}"
  confirm "  Proceed?" y || exit 0

  install_packages
  install_cyber_range
  setup_dev_toolchains
  link_dotfiles
  wire_vaults
  apply_tracked_themes
  apply_intelligent_config
  configure_bootloader
  setup_shell
  finish
}

DOTFILES_DISTRO_ID="unknown"
DOTFILES_DISTRO_LIKE=""
if [ -r /etc/os-release ]; then
  . /etc/os-release
  DOTFILES_DISTRO_ID="${ID:-unknown}"
  DOTFILES_DISTRO_LIKE="${ID_LIKE:-}"
fi

if [ "${DOTFILES_PORTABLE:-0}" = "1" ]; then
  bash "$DOTFILES_DIR/scripts/portable-install.sh" "$@"
else
  case "${DOTFILES_DISTRO_ID} ${DOTFILES_DISTRO_LIKE}" in
    *arch*|*manjaro*|*endeavouros*) main "$@" ;;
    *) bash "$DOTFILES_DIR/scripts/portable-install.sh" "$@" ;;
  esac
fi
