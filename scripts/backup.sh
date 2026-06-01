#!/usr/bin/env bash
# backup.sh - Linux Audio Optimizer Backup Utility
# Backs up existing audio configuration files before changes are made.

set -euo pipefail

BACKUP_DIR="$HOME/.config/linux-audio-optimizer/backup"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
CURRENT_BACKUP_DIR="$BACKUP_DIR/$TIMESTAMP"

echo "============================================="
echo "   Linux Audio Optimizer - Backup Utility     "
echo "============================================="

# Create backup directory
mkdir -p "$CURRENT_BACKUP_DIR"

backup_file() {
    local src="$1"
    local dest_name="$2"
    if [ -f "$src" ]; then
        echo " -> Backing up: $src"
        # Preserve directory structure inside backup for easier debugging if needed
        cp -p "$src" "$CURRENT_BACKUP_DIR/$dest_name"
    else
        echo " -> No existing file at $src (skipping)"
    fi
}

echo "Checking configurations..."

# 1. PipeWire Configs
backup_file "$HOME/.config/pipewire/pipewire.conf.d/99-hifi.conf" "99-hifi.conf"

# 2. WirePlumber Configs
backup_file "$HOME/.config/wireplumber/wireplumber.conf.d/99-audio-performance.conf" "99-audio-performance.conf"

# 3. EasyEffects presets
EE_CONFIG_DIR="$HOME/.config/easyeffects/output"
EE_FLATPAK_DIR="$HOME/.var/app/com.github.wwmm.easyeffects/config/easyeffects/output"

backup_preset() {
    local base_dir="$1"
    local preset_name="$2"
    local prefix="$3"
    if [ -d "$base_dir" ] && [ -f "$base_dir/$preset_name" ]; then
        echo " -> Backing up EasyEffects preset: $preset_name ($prefix)"
        mkdir -p "$CURRENT_BACKUP_DIR/easyeffects_$prefix"
        cp -p "$base_dir/$preset_name" "$CURRENT_BACKUP_DIR/easyeffects_$prefix/$preset_name"
    fi
}

# We also check for nested headset preset
for p in balanced.json music.json gaming.json movie.json voice.json headset/eksa-e900-pro.json; do
    backup_preset "$EE_CONFIG_DIR" "$p" "native"
    backup_preset "$EE_FLATPAK_DIR" "$p" "flatpak"
done

# Save a marker file to locate the latest backup
echo "$TIMESTAMP" > "$BACKUP_DIR/latest"

echo "============================================="
echo " Backup successfully saved at:"
echo " $CURRENT_BACKUP_DIR"
echo "============================================="
