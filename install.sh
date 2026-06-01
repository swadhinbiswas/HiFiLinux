#!/usr/bin/env bash
# install.sh - Linux Audio Optimizer Main Installer
# Automates PipeWire, WirePlumber, and EasyEffects optimization.

set -euo pipefail

# Determine script directory to support execution from any working directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Define styling tokens for beautiful output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_err() { echo -e "${RED}[ERROR]${NC} $1"; }
log_section() { echo -e "\n${BOLD}${CYAN}=== $1 ===${NC}"; }

# Print Banner
echo -e "${BOLD}${MAGENTA}"
echo "    __    _                     ___             ___       "
echo "   / /   (_)___  __  ___  __   /   | __  ______/ (_)___   "
echo "  / /   / / __ \/ / / / |/_/  / /| |/ / / / __  / / __ \  "
echo " / /___/ / / / / /_/ />  <   / ___ / /_/ / /_/ / / /_/ /  "
echo "/_____/_/_/ /_/\__,_/_/|_|  /_/  |_\__,_/\__,_/_/\____/   "
echo "                                                          "
echo "                  - AUDIO OPTIMIZER -                     "
echo -e "${NC}"
echo -e "${BOLD}Low-Latency, High-Fidelity Audio Tuning Installer for Linux${NC}"
echo "-------------------------------------------------------------"

# 1. Sudo Check: Ensure NOT run as root directly
if [ "$EUID" -eq 0 ]; then
    log_err "Please do NOT run this installer directly as root or with sudo."
    log_err "Running as root will install configs in /root instead of your user directory."
    log_err "The installer will request sudo credentials when installing packages."
    exit 1
fi

# 2. OS Verification (Support Arch, EndeavourOS, Manjaro, CachyOS)
log_section "Verifying System Compatibility"
if [ ! -f /etc/arch-release ]; then
    log_warn "This script is optimized for Arch-based distributions (Arch, CachyOS, EndeavourOS, Manjaro)."
    read -p "Proceed anyway? [y/N]: " -r CONTINUE
    if [[ ! "$CONTINUE" =~ ^[yY](es)?$ ]]; then
        log_info "Installation aborted."
        exit 0
    fi
else
    log_success "Compatible Arch-based distribution detected."
fi

# 3. Check and Install Missing Audio Packages
log_section "Checking Audio Dependencies"

REQUIRED_PKGS=(
    "pipewire"
    "pipewire-pulse"
    "pipewire-alsa"
    "pipewire-jack"
    "wireplumber"
    "easyeffects"
    "pavucontrol"
    "lsp-plugins-lv2" # Required for EasyEffects EQ presets to function
)

MISSING_PKGS=()

for pkg in "${REQUIRED_PKGS[@]}"; do
    if ! pacman -Qi "$pkg" &>/dev/null; then
        MISSING_PKGS+=("$pkg")
    fi
done

if [ ${#MISSING_PKGS[@]} -gt 0 ]; then
    log_info "The following missing packages will be installed: ${MISSING_PKGS[*]}"
    # Trigger package installation
    sudo pacman -S --needed --noconfirm "${MISSING_PKGS[@]}"
    log_success "Dependencies installed successfully."
else
    log_success "All audio dependencies are already installed."
fi

# 4. Trigger Configuration Backup
log_section "Creating Backups"
if [ -f "$SCRIPT_DIR/scripts/backup.sh" ]; then
    bash "$SCRIPT_DIR/scripts/backup.sh"
else
    log_warn "Backup script not found at $SCRIPT_DIR/scripts/backup.sh! Skipping backup."
fi

# 5. Apply PipeWire and WirePlumber Configurations
log_section "Applying Core System Optimization"

PW_CONF_DIR="$HOME/.config/pipewire/pipewire.conf.d"
WP_CONF_DIR="$HOME/.config/wireplumber/wireplumber.conf.d"

mkdir -p "$PW_CONF_DIR"
mkdir -p "$WP_CONF_DIR"

log_info "Configuring PipeWire settings..."
cp -v "$SCRIPT_DIR/pipewire/pipewire.conf.d/99-hifi.conf" "$PW_CONF_DIR/99-hifi.conf"

log_info "Configuring WirePlumber performance rules..."
cp -v "$SCRIPT_DIR/wireplumber/99-audio-performance.conf" "$WP_CONF_DIR/99-audio-performance.conf"

# 6. Apply EasyEffects Presets
log_section "Installing EasyEffects Presets"

EE_NATIVE_DIR="$HOME/.config/easyeffects/output"
EE_FLATPAK_DIR="$HOME/.var/app/com.github.wwmm.easyeffects/config/easyeffects/output"

install_presets_to_dir() {
    local target_dir="$1"
    local type_label="$2"
    
    log_info "Installing presets to $type_label path..."
    mkdir -p "$target_dir"
    mkdir -p "$target_dir/headset"
    
    cp -v "$SCRIPT_DIR/presets/balanced.json" "$target_dir/balanced.json"
    cp -v "$SCRIPT_DIR/presets/music.json" "$target_dir/music.json"
    cp -v "$SCRIPT_DIR/presets/gaming.json" "$target_dir/gaming.json"
    cp -v "$SCRIPT_DIR/presets/movie.json" "$target_dir/movie.json"
    cp -v "$SCRIPT_DIR/presets/voice.json" "$target_dir/voice.json"
    cp -v "$SCRIPT_DIR/presets/headset/eksa-e900-pro.json" "$target_dir/headset/eksa-e900-pro.json"
}

# Always copy to native directory
install_presets_to_dir "$EE_NATIVE_DIR" "Native EasyEffects"

# Check if Flatpak EasyEffects is installed, if yes, copy there too
if command -v flatpak &>/dev/null && flatpak list | grep -q "com.github.wwmm.easyeffects"; then
    install_presets_to_dir "$EE_FLATPAK_DIR" "Flatpak EasyEffects"
fi

# 7. Restart Services
log_section "Restarting Audio Services"

log_info "Reloading systemd user daemon..."
systemctl --user daemon-reload

log_info "Restarting PipeWire..."
systemctl --user restart pipewire.service

log_info "Restarting WirePlumber..."
systemctl --user restart wireplumber.service

# If EasyEffects is active, restart it
if pgrep -x "easyeffects" &>/dev/null; then
    log_info "Restarting EasyEffects application to load new presets..."
    killall easyeffects || true
    # EasyEffects runs in background via systemd/autostart or can be relaunched by user
fi

# 8. Post-Installation Device Auto-Detection
log_section "Hardware Scan & Verification"
if [ -f "$SCRIPT_DIR/scripts/benchmark.sh" ]; then
    # Run the benchmark tool to check latency and verify device presence
    bash "$SCRIPT_DIR/scripts/benchmark.sh"
else
    log_warn "Benchmark script not found. Audio system check skipped."
fi

log_section "Installation Completed"
log_success "Linux Audio Optimizer installed successfully!"
echo -e "\n${BOLD}Next Steps:${NC}"
echo -e " 1. Open ${BOLD}EasyEffects${NC} to select your desired profile:"
echo -e "    - ${CYAN}music${NC} (Warm V-shaped high-fidelity)"
echo -e "    - ${CYAN}gaming${NC} (Footsteps/cues focus, low bass)"
echo -e "    - ${CYAN}movie${NC} (Deep rumble, dialogue boost)"
echo -e "    - ${CYAN}voice${NC} (VoIP clarity, noise gating)"
echo -e "    - ${CYAN}headset/eksa-e900-pro${NC} (Custom calibration profile for EKSA E900 Pro)"
echo -e " 2. If you experience issues, you can restore your original settings using:"
echo -e "    ${BOLD}bash scripts/restore.sh${NC}"
echo -e " 3. Verify real-time status at any time with:"
echo -e "    ${BOLD}bash scripts/benchmark.sh${NC}"
echo "-------------------------------------------------------------"
