#!/usr/bin/env bash
set -euo pipefail

HISTORY_FILE="${1:-$HOME/.local/share/quickshell/battery-history.csv}"
HISTORY_DIR="$(dirname "$HISTORY_FILE")"
mkdir -p "$HISTORY_DIR"

HEADER="timestamp,percent,state,screen_on"

BAT_PATH="$(upower -e 2>/dev/null | grep -E '/battery_BAT' | head -1 || true)"
if [ -z "$BAT_PATH" ]; then
    BAT_PATH="$(upower -e 2>/dev/null | grep -E 'DisplayDevice' | head -1 || true)"
fi
if [ -z "$BAT_PATH" ]; then
    exit 0
fi

INFO="$(upower -i "$BAT_PATH" 2>/dev/null || true)"
PERCENT="$(printf '%s\n' "$INFO" | grep -i 'percentage:' | head -1 | grep -oE '[0-9]+' | head -1 || true)"
STATE="$(printf '%s\n' "$INFO" | grep -i 'state:' | head -1 | awk '{print $2}' || true)"

if [ -z "$PERCENT" ]; then
    exit 0
fi

SCREEN_ON=1
if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    DPMS="$(hyprctl monitors -j 2>/dev/null | jq -r '[.[].dpmsStatus] | any' 2>/dev/null || true)"
    if [ "$DPMS" = "false" ]; then
        SCREEN_ON=0
    fi
fi

TIMESTAMP="$(date +%s)"

if [ ! -s "$HISTORY_FILE" ]; then
    echo "$HEADER" > "$HISTORY_FILE"
else
    IFS= read -r first_line < "$HISTORY_FILE" || first_line=""
    if [[ "$first_line" != *screen_on* ]]; then
        TMP_MIGRATE="$(mktemp "$HISTORY_DIR/.battery-history.XXXXXX")"
        trap 'rm -f "$TMP_MIGRATE"' EXIT
        {
            echo "$HEADER"
            tail -n +2 "$HISTORY_FILE" | awk -F',' 'BEGIN{OFS=","} {print $1,$2,$3,1}'
        } > "$TMP_MIGRATE"
        mv -f "$TMP_MIGRATE" "$HISTORY_FILE"
        trap - EXIT
    fi
fi

echo "${TIMESTAMP},${PERCENT},${STATE:-unknown},${SCREEN_ON}" >> "$HISTORY_FILE"

CUTOFF=$((TIMESTAMP - 10 * 24 * 3600))
TMP_FILE="$(mktemp "$HISTORY_DIR/.battery-history.XXXXXX")"
trap 'rm -f "$TMP_FILE"' EXIT
{
    head -1 "$HISTORY_FILE"
    tail -n +2 "$HISTORY_FILE" | awk -F',' -v cutoff="$CUTOFF" '$1 >= cutoff'
} > "$TMP_FILE"
mv -f "$TMP_FILE" "$HISTORY_FILE"
trap - EXIT
