#!/usr/bin/env bash
# benchmark.sh - Linux Audio Optimizer Latency and Sample Rate Benchmark
# Verifies current active audio server state, sample rates, buffer sizes, and calculates latency.

set -euo pipefail

echo "============================================="
echo "   Linux Audio Optimizer - Benchmark Tool    "
echo "============================================="

# Helper to check commands
has_command() {
    command -v "$1" &>/dev/null
}

# 1. Check if PipeWire is active
if ! pgrep -x "pipewire" &>/dev/null; then
    echo "[-] Error: PipeWire daemon is not running."
    exit 1
fi
echo "[+] PipeWire is running."

# 2. Check if WirePlumber is active
if ! pgrep -x "wireplumber" &>/dev/null; then
    echo "[-] Warning: WirePlumber is not running."
else
    echo "[+] WirePlumber is running."
fi

# 3. Retrieve active PipeWire configuration parameters
CLOCK_RATE="Unknown"
ALLOWED_RATES="Unknown"
CURRENT_QUANTUM="Unknown"
MIN_QUANTUM="Unknown"
MAX_QUANTUM="Unknown"

if has_command pw-metadata; then
    METADATA=$(pw-metadata -n settings 2>/dev/null || true)
    if [ -n "$METADATA" ]; then
        CLOCK_RATE=$(echo "$METADATA" | grep "clock.rate" | sed -n "s/.*value:['\"]\([^'\"]*\)['\"].*/\1/p")
        ALLOWED_RATES=$(echo "$METADATA" | grep "clock.allowed-rates" | sed -n "s/.*value:['\"]\([^'\"]*\)['\"].*/\1/p")
        CURRENT_QUANTUM=$(echo "$METADATA" | grep "clock.quantum" | sed -n "s/.*value:['\"]\([^'\"]*\)['\"].*/\1/p")
        MIN_QUANTUM=$(echo "$METADATA" | grep "clock.min-quantum" | sed -n "s/.*value:['\"]\([^'\"]*\)['\"].*/\1/p")
        MAX_QUANTUM=$(echo "$METADATA" | grep "clock.max-quantum" | sed -n "s/.*value:['\"]\([^'\"]*\)['\"].*/\1/p")
    fi
fi

# Fallback using pw-dump if metadata extraction failed or fields are missing
if [ "$CLOCK_RATE" = "Unknown" ] && has_command pw-dump; then
    DUMP=$(pw-dump 2>/dev/null || true)
    if [ -n "$DUMP" ] && has_command jq; then
        CLOCK_RATE=$(echo "$DUMP" | jq -r '.[] | select(.type=="PipeWire:Interface:Metadata" and .info.props."metadata.name"=="settings") | .metadata[] | select(.key=="clock.rate") | .value' 2>/dev/null || echo "Unknown")
        CURRENT_QUANTUM=$(echo "$DUMP" | jq -r '.[] | select(.type=="PipeWire:Interface:Metadata" and .info.props."metadata.name"=="settings") | .metadata[] | select(.key=="clock.quantum") | .value' 2>/dev/null || echo "Unknown")
    fi
fi

echo "---------------------------------------------"
echo "Active Server Parameters:"
echo "  - Clock Rate: ${CLOCK_RATE} Hz"
echo "  - Allowed Sample Rates: ${ALLOWED_RATES}"
echo "  - Buffer Size (Quantum): ${CURRENT_QUANTUM} samples"
echo "  - Min Quantum: ${MIN_QUANTUM}"
echo "  - Max Quantum: ${MAX_QUANTUM}"
echo "---------------------------------------------"

# 4. Latency Calculation
if [[ "$CURRENT_QUANTUM" =~ ^[0-9]+$ ]] && [[ "$CLOCK_RATE" =~ ^[0-9]+$ ]]; then
    # Calculate in ms (Floating point calculation using awk/bc)
    LATENCY_MS=$(awk "BEGIN {print ($CURRENT_QUANTUM / $CLOCK_RATE) * 1000}")
    printf "Calculated Active Buffering Latency: %.2f ms\n" "$LATENCY_MS"
    
    if awk "BEGIN {exit !($LATENCY_MS < 6.0)}"; then
        echo "  [OPTIMAL] Low latency audio path verified (< 6ms)."
    elif awk "BEGIN {exit !($LATENCY_MS < 15.0)}"; then
        echo "  [GOOD] Medium latency audio path. Balanced for general use."
    else
        echo "  [NOTICE] High latency audio path. Good for battery saving, but less optimal for pro-gaming."
    fi
else
    echo "[-] Buffering Latency: Could not calculate (system settings not parsed)."
fi

# 5. Device detection (specifically target EKSA E900 Pro)
echo "---------------------------------------------"
echo "Searching for Audio Hardware..."

EKSA_FOUND=false

if [ -f "/proc/asound/cards" ]; then
    echo "Sound Cards found in /proc/asound/cards:"
    cat /proc/asound/cards | sed 's/^/  /'
    if grep -qi "E900\|EKSA" /proc/asound/cards; then
        EKSA_FOUND=true
    fi
fi

if ! $EKSA_FOUND && has_command aplay; then
    if aplay -l 2>/dev/null | grep -qi "E900\|EKSA"; then
        EKSA_FOUND=true
    fi
fi

if ! $EKSA_FOUND && has_command lsusb; then
    # Check for C-Media chips which EKSA E900 Pro uses for its USB dongle
    if lsusb | grep -qi "C-Media\|EKSA\|E900"; then
        echo "[!] Found matching C-Media / EKSA USB Controller."
        EKSA_FOUND=true
    fi
fi

if $EKSA_FOUND; then
    echo ""
    echo "[SUCCESS] EKSA E900 Pro (or compatible USB Hi-Fi Headset) was DETECTED!"
    echo "          -> Applying the custom profile 'headset/eksa-e900-pro' in EasyEffects"
    echo "             will give you calibrated low-latency, balanced high-fidelity sound."
else
    echo ""
    echo "[INFO] EKSA E900 Pro headset was not explicitly detected by name."
    echo "       (Ensure it's plugged in via USB if using the Pro version with the built-in DAC)."
fi

# 6. Active Nodes & Stream info
echo "---------------------------------------------"
echo "Active Streams & Sample Rates:"
if has_command pw-link; then
    ACTIVE_STREAMS=$(pw-link -io 2>/dev/null | wc -l || echo 0)
    echo "  - Total active audio links: $ACTIVE_STREAMS"
fi

if has_command pactl; then
    echo "Default Audio Device Info:"
    pactl info | grep -E "Default Sink|Default Source|Sample Specification" | sed 's/^/  /'
fi

echo "============================================="
