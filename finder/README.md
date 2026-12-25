# lickintosh-finder

A Finder window for Wayland/Hyprland, written in Rust. It runs without the Lickintosh shell and without any plugin.

The code comes from [LiquidNix](https://github.com/LiquidNix/liquidnix) (GPL-3.0, see `LICENSE`). Changes for Lickintosh: names and settings paths, dark mode read from `color-scheme`, icon theme read from `icon-theme`. No Apple file is included.

Build (needs cairo, pango, libxkbcommon; `rsvg-convert` at run time):

    cargo build --release

Settings: `~/.config/lickintosh/finder-settings.json`.
