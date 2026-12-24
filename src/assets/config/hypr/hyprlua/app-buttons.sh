#!/bin/sh
state="$HOME/.local/share/lickintosh/extras/app-buttons"
key=/org/gnome/desktop/wm/preferences/button-layout
conf="${XDG_CONFIG_HOME:-$HOME/.config}"

rewrite() {
    tmp="$1.lickintosh.$$"
    awk -v line="$2" '
        /^gtk-decoration-layout *=/ { next }
        { print }
        /^\[Settings\]/ && !done { if (line != "") print line; done = 1 }
        END { if (!done && line != "") print "[Settings]\n" line }
    ' "$1" >"$tmp" && cat "$tmp" >"$1"
    rm -f "$tmp"
}

case "$1" in
off)
    mkdir -p "$state"
    if command -v dconf >/dev/null 2>&1; then
        [ -f "$state/dconf" ] || dconf read "$key" >"$state/dconf"
        dconf write "$key" "':'"
    fi
    for v in gtk-3.0 gtk-4.0; do
        ini="$conf/$v/settings.ini"
        mkdir -p "$conf/$v"
        [ -f "$ini" ] || printf '[Settings]\n' >"$ini"
        [ -f "$state/$v" ] || sed -n '/^gtk-decoration-layout *=/p' "$ini" >"$state/$v"
        rewrite "$ini" 'gtk-decoration-layout=:'
    done
    ;;
on)
    [ -d "$state" ] || exit 0
    if [ -f "$state/dconf" ]; then
        old=$(cat "$state/dconf")
        if [ -n "$old" ]; then dconf write "$key" "$old"; else dconf reset "$key"; fi
    fi
    for v in gtk-3.0 gtk-4.0; do
        ini="$conf/$v/settings.ini"
        [ -f "$ini" ] && [ -f "$state/$v" ] || continue
        rewrite "$ini" "$(cat "$state/$v")"
    done
    rm -rf "$state"
    ;;
esac
