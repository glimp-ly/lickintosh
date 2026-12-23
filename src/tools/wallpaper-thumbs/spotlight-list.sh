#!/usr/bin/env bash
set -euo pipefail

dir="$1"
cache="$2"
mode="${3:-}"

# shellcheck disable=SC2088
case "$dir" in
    "~") dir="$HOME" ;;
    "~/"*) dir="$HOME/${dir#\~/}" ;;
esac

mkdir -p "$cache"

list() {
    find "$dir" -maxdepth 2 -type f \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \) 2>/dev/null | sort | head -60 || true
}

thumb_of() {
    printf '%s/%s.jpg' "$cache" "$(printf '%s' "$1" | md5sum | cut -c1-32)"
}

if [ "$mode" = "--generate" ]; then
    if command -v magick >/dev/null 2>&1; then conv=magick
    elif command -v convert >/dev/null 2>&1; then conv=convert
    else exit 42
    fi
    list | while IFS= read -r p; do
        case "${p,,}" in
            *.mp4|*.webm|*.mkv|*.mov) continue ;;
        esac
        t=$(thumb_of "$p")
        if [ -f "$t" ] && [ ! "$p" -nt "$t" ]; then continue; fi
        tmp=$(mktemp "$cache/.thumb.XXXXXX")
        src_path="$p"
        case "$src_path" in
            /*) ;;
            *) src_path="./$src_path" ;;
        esac
        if "$conv" "${src_path}[0]" -thumbnail 224x224^ -gravity center -extent 224x224 -quality 82 "jpg:$tmp" 2>/dev/null; then
            mv -f "$tmp" "$t"
        else
            rm -f "$tmp"
        fi
    done
    exit 0
fi

list | while IFS= read -r p; do
    t=$(thumb_of "$p")
    if [ -f "$t" ] && [ ! "$p" -nt "$t" ]; then
        printf '%s\t%s\n' "$p" "$t"
    else
        printf '%s\t\n' "$p"
    fi
done
