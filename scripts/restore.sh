#!/usr/bin/env bash
# restore.sh - Linux Audio Optimizer Restore Utility
# Restores original audio settings from a previous backup.

set -euo pipefail

BACKUP_DIR="$HOME/.config/linux-audio-optimizer/backup"

echo "============================================="
echo "   Linux Audio Optimizer - Restore Utility    "
echo "============================================="

if [ ! -f "$BACKUP_DIR/latest" ]; then
    echo "Error: No backup history found in $BACKUP_DIR."
    echo "Cannot perform restore."
    exit 1
fi

LATEST_TIMESTAMP=$(cat "$BACKUP_DIR/latest")
TARGET_BACKUP_DIR="$BACKUP_DIR/$LATEST_TIMESTAMP"

if [ ! -d "$TARGET_BACKUP_DIR" ]; then
    echo "Error: Backup directory $TARGET_BACKUP_DIR does not exist."
    exit 1
fi

echo "Found latest backup from: $LATEST_TIMESTAMP"
echo "Target backup folder: $TARGET_BACKUP_DIR"
echo "---------------------------------------------"
read -p "Are you sure you want to restore this backup? [y/N]: " -r CONFIRM
if [[ ! "$CONFIRM" =~ ^[yY](es)?$ ]]; then
    echo "Restore cancelled."
    exit 0
fi

restore_or_remove() {
    local backup_src="$1"
    local active_dest="$2"
    
    if [ -f "$backup_src" ]; then
        echo " -> Restoring: $active_dest"
        mkdir -p "$(dirname "$active_dest")"
        cp -p "$backup_src" "$active_dest"
    else
        if [ -f "$active_dest" ]; then
            echo " -> Removing optimizer config (did not exist before backup): $active_dest"
            rm "$active_dest"
        fi
    fi
}

# 1. PipeWire Configs
restore_or_remove "$TARGET_BACKUP_DIR/99-hifi.conf" "$HOME/.config/pipewire/pipewire.conf.d/99-hifi.conf"

# 2. WirePlumber Configs
restore_or_remove "$TARGET_BACKUP_DIR/99-audio-performance.conf" "$HOME/.config/wireplumber/wireplumber.conf.d/99-audio-performance.conf"

# 3. EasyEffects presets
EE_CONFIG_DIR="$HOME/.config/easyeffects/output"
EE_FLATPAK_DIR="$HOME/.var/app/com.github.wwmm.easyeffects/config/easyeffects/output"

restore_preset() {
    local backup_src="$1"
    local active_dest="$2"
    if [ -f "$backup_src" ]; then
        echo " -> Restoring EasyEffects preset: $(basename "$active_dest")"
        mkdir -p "$(dirname "$active_dest")"
        cp -p "$backup_src" "$active_dest"
    else
        if [ -f "$active_dest" ]; then
            echo " -> Removing optimizer preset (did not exist before backup): $(basename "$active_dest")"
            rm "$active_dest"
        fi
    fi
}

for p in balanced.json music.json gaming.json movie.json voice.json headset/eksa-e900-pro.json; do
    restore_preset "$TARGET_BACKUP_DIR/easyeffects_native/$p" "$EE_CONFIG_DIR/$p"
    restore_preset "$TARGET_BACKUP_DIR/easyeffects_flatpak/$p" "$EE_FLATPAK_DIR/$p"
done

# Restart services
echo "---------------------------------------------"
echo "Restarting audio services to apply changes..."

if systemctl --user is-active pipewire.service &>/dev/null; then
    echo " -> Restarting PipeWire..."
    systemctl --user restart pipewire.service
fi

if systemctl --user is-active wireplumber.service &>/dev/null; then
    echo " -> Restarting WirePlumber..."
    systemctl --user restart wireplumber.service
fi

echo "============================================="
echo " Restore completed successfully!"
echo " Original settings have been re-applied."
echo "============================================="
