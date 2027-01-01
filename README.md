<div align="center">

**🇬🇧 English** · **🇫🇷 [Français](README.fr.md)**

# 【 lickintosh 】

**A macOS Tahoe-inspired desktop shell for Hyprland, built with [Quickshell](https://quickshell.org).**

![Last commit](https://img.shields.io/github/last-commit/kelian-4/lickintosh/dev?style=for-the-badge&labelColor=1e1e2e)
![Version](https://img.shields.io/github/v/tag/kelian-4/lickintosh?include_prereleases&style=for-the-badge&labelColor=1e1e2e&label=version)
![Stars](https://img.shields.io/github/stars/kelian-4/lickintosh?style=for-the-badge&labelColor=1e1e2e)
![Repo size](https://img.shields.io/github/repo-size/kelian-4/lickintosh?style=for-the-badge&labelColor=1e1e2e)

[Features](#-features-) · [Installation](#-installation-) · [Keybinds](#-keybinds-) · [Configuration](#-configuration-) · [Contributing](#-bugs-and-contributions-) · [FAQ](#-faq-) · [Credits](#-credits-and-licenses-)

</div>

<img width="1366" height="768" alt="2026-11-15_13:12:24" src="https://github.com/user-attachments/assets/bba9e432-9503-44a3-b68d-7e639a09ac38" />

## • what is in this repository •

- **The shell** (`src/`): the Quickshell desktop (menu bar, dock, Control Center, lockscreen, settings), written in QML.
- **The plugin** (`plugin/`): a Hyprland plugin, usable on its own, that gives clients the image of what is behind their windows. The shell uses it for its glass and water effects; its documentation, protocol and a water-glass shader demo are in `plugin/capture/README.md`.
- **The title bars** (`plugin/bars/`): macOS-style buttons and a bar that takes the window's color. This plugin is based on [hyprbars](https://github.com/hyprwm/hyprland-plugins) by Vaxry (BSD-3).

## • features •

<details>
<summary>Show / hide</summary>

**Top bar**
- **Apple menu**: About, System Settings, App Store (opens your distribution's official package page), Recent Items, Force Quit, Sleep, Restart, Shut Down, Log Out, Lock.
- **Global menu**: the active application's menu, with templates per app type (browser, file manager, IDE, messaging, media player, design, etc.).

<img width="344" height="436" alt="2026-11-15_13:15:11" src="https://github.com/user-attachments/assets/8964d9f3-2cb7-4f15-9c22-a10ec5304ab1" />


- **Status area**: Wi-Fi, Bluetooth, volume, battery, Spotlight, AI assistant, Control Center, notification center, system tray, clock.

- **Notch**: a pill that expands for notifications and ongoing activity. It respects Focus mode and can be turned off in the settings.

**Dock**
- **Applications**: pinned apps, running-app indicators, trash and hover magnification.
- **Settings**: icon size, dock scale, icon overflow and icon tint.


<p align="center"><img src="src/assets/readme/dock.gif" width="800" alt="Dock"></p>


**Desktop**
- **File icons**: grid, multi-selection, drag and drop with animated swapping.
- **Widgets**: battery, Bluetooth, calendar, analog and digital clocks, world clock, Focus, image, media, notes, quote, stopwatch, tasks, timer, volume, weather. Three themes: glass, light and dark.
- **Wallpaper**: still pictures, a separate picture for dark mode, and looping video wallpapers (needs the Qt `QtMultimedia` module; paused in Game Mode).

**Control Center**
- **Editable controls**: Wi-Fi, now playing, Bluetooth, KDE Connect, Focus, screenshot, screen sharing, brightness, sound, dark mode, calculator, game mode, timer, alarm, stopwatch, keep awake, Night Shift (needs `hyprsunset`).
<img width="308" height="509" alt="2026-11-15_13:16:52" src="https://github.com/user-attachments/assets/66731d92-1944-42ce-816a-512671c8297e" />


**Spotlight**
- **Sources**: applications, files (including recent files), system actions, calculator, clipboard history (text and images).
- **Settings**: each source can be turned on or off, with prefixes to target a specific mode.


<p align="center"><img src="src/assets/readme/spotlight.gif" width="800" alt="Spotlight"></p>


**Lock screen**
- **Authentication** through PAM, clock styles, media player and notifications.
- **Lock at startup**: the lock screen appears before the interface.
- **`hypridle`**: lock, screen off, suspend.

<img width="1366" height="768" alt="1" src="https://github.com/user-attachments/assets/6c98b03f-9987-4055-88e4-af598535ca06" />

**Glass**
- **Hyprland plugin** (`plugin/`): gives the shell the image of what is behind its windows for a more faithful glass effect. It is installed and loaded automatically with the shell, and can be used on its own in your projects (`plugin/capture/README.md`).
- **Title bars**: installed by default, built from [hyprbars](https://github.com/hyprwm/hyprland-plugins). Turn them off or move the buttons to the right in Settings → Appearance.
- **Water glass**: a real simulated water surface on the glass (Settings → Appearance): Calm, Rain, Cascade, Whirlpool and Lagoon. The waves react to the pointer.
- **Fallback**: without the plugin, the shell uses a classic capture and tells you with a notification.

**Other**
- **On-screen displays** for volume and brightness, notification and battery popups.
- **AI assistant** with four providers: Anthropic, OpenAI, Google (Gemini) and Ollama (local).
- **Profile picture**: read from `~/.face` (or `~/.face.icon`) and shown in the notch, the lock screen and the settings.
- **Settings app**: account, AI, appearance, battery, Bluetooth, Control Center, Dock, general, lock screen, monitors, Spotlight, top bar, wallpaper, Wi-Fi.
<img width="362" height="228" alt="2026-11-06_13:00:26" src="https://github.com/user-attachments/assets/69bf0564-28a9-490e-a93e-dcb4d8228b9d" />

</details>

## • requirements •

<details>
<summary>Show / hide</summary>

| Item | Details |
|---|---|
| **Hyprland** | 0.57 or newer (the bundled configuration uses the Lua config) |
| **Quickshell** | 0.3 or newer, with the Qt 6 modules `QtGraphs`, `QtQuick.VectorImage`, `QtDeclarative` and `QtWayland` |
| **Tools** | Python 3 (terminal calculator), ImageMagick, `brightnessctl`, `playerctl`, `wl-clipboard`, `grim`, `slurp`, `hyprpicker`, `jq`, `curl`, `xdg-utils`, `xdg-user-dirs`, PipeWire (`pw-dump`), WirePlumber (`wpctl`), NetworkManager (`nmcli`) |
| **Services** | NetworkManager, BlueZ, UPower, power-profiles-daemon |
| **Glass plugin** | `hyprpm`, `cmake`, `meson`, `ninja`, `git` and a C++ compiler, installed automatically by the installer (Arch, Debian, Fedora) |
| **Bundled Hyprland config** | `hypridle`, `cliphist`, `hyprpolkitagent`, and the programs from `src/assets/config/hypr/hyprlua/programs.lua` (terminal, file manager, browser, code editor, media player), which you can replace with your own |

</details>

## • installation •

<details>
<summary>Show / hide</summary>

```sh
git clone --depth 1 https://github.com/kelian-4/lickintosh.git
cd lickintosh
./setup.sh
```

`--depth 1` downloads only the latest version, without the history, which is much lighter.

The installer is written for fish. `./setup.sh` works from any shell: if fish is missing it offers to install it with your package manager, then runs `setup.fish` with the same options. If fish is already installed you can run `./setup.fish` directly. Don't run it as root: it asks for `sudo` (or `doas`) itself when needed.

| Option | Effect |
|---|---|
| `--skip-deps` | Doesn't check or install dependencies |
| `--no-launch` | Doesn't try to start the shell at the end |
| `--no-hypr` | Keeps your Hyprland configuration (the plugin is still installed) |
| `--plugin-hyprpm` / `--plugin-local` | Builds the plugin with hyprpm only, or locally only (asked when neither is given) |
| `--reinstall` | Reinstalls everything, even if the version is up to date |
| `--cli` | Terminal flow instead of the graphical installer |
| `--doctor` | Checks the whole setup (session, Hyprland, Quickshell modules, tools, services, installed files, recent errors) and explains each problem |
| `--uninstall` | Removes the shell after saving a backup (your settings, fonts, icons and cursor are kept unless you say otherwise) |

If Quickshell is already running, the installer restarts it at the end. The installer asks before replacing your Hyprland configuration.

The glass plugin is installed without asking, through `hyprpm` when possible and otherwise by a local build. It is reloaded each time the shell starts; after a Hyprland update, use the installer → Tools → Rebuild the plugin.

> [!TIP]
> **Updating**: run `git pull`, then `./setup.fish` again, `./setup.fish` now opens the graphical installer (install, dependencies, update, doctor, uninstall); add `--cli` for the terminal flow. It is also in the Apple menu and in Settings → General → Software Update.

> [!NOTE]
> The shell is started by `src/tools/lickintosh-start`: it waits for Hyprland, never starts a second copy, restarts the shell after a crash and, after repeated quick crashes, tries simpler graphics settings. The log is in `~/.local/state/lickintosh/shell.log`. Your own environment variables go in `~/.config/lickintosh/env`.

</details>

## • keybinds •

<details>
<summary>Show / hide</summary>

The main modifier is `SUPER`.

| Shortcut | Action |
|---|---|
| `SUPER + Space` | Spotlight |
| `CTRL + SUPER + Q` | Lock the screen |
| `SUPER + T` | Terminal |
| `SUPER + D` | File manager |
| `SUPER + B` | Browser |
| `SUPER + C` | Code editor |
| `SUPER + M` | Media player |
| `SUPER + Q` | Close the window |
| `SUPER + F` | Fullscreen |
| `SUPER + H` | Show the desktop |
| `ALT + SUPER + 8` / `=` / `-` | Screen zoom |
| `CTRL + SUPER + Up` | Mission Control (three fingers up) |
| `CTRL + SUPER + Down` | All windows |
| `CTRL + SUPER + S` | Stage Manager |
| `SUPER + V` | Floating window |
| `ALT + Tab` / `ALT + SHIFT + Tab` | Application switcher (hold ALT, tap Tab to cycle, release ALT to switch) |
| `SUPER + Tab` / `SUPER + SHIFT + Tab` | Next / previous window |
| `SUPER + arrows` | Change focus |
| `SUPER + SHIFT + arrows` | Move the window |
| `SUPER + ALT + arrows` | Resize the window |
| `SUPER + 1` to `0` | Go to workspace 1 to 10 |
| `SUPER + SHIFT + 1` to `0` | Send the window to a workspace |
| `CTRL + SUPER + left` / `right` | Previous / next workspace |
| `SUPER + S` | Special workspace |
| `SUPER + Print` | Area screenshot, saved to `~/Pictures/Screenshots` and copied |
| `SUPER + SHIFT + Print` | Area screenshot, copied only |
| `ALT + SUPER + Escape` | Kill a window (`hyprctl kill`) |

Writing Tools (`SUPER + W`, on the selected text), screen context (`SUPER + I`, OCR of a region), Journal (`SUPER + J`, saved in `~/Documents/Journal`), game overlay (`SUPER + G`). Natural-language events in Spotlight: `>rdv demain 15h dentiste`. Automations (time, charger) are in Settings, Shortcuts.

Window snapping: drag a floating window (`SUPER + V` to float it) to a screen edge or corner. Uses [hyprsnapedge](https://github.com/hyprnux/hyprsnapedge) (BSD-3-Clause).

To store secrets in KeePassXC, enable *Secret Service integration* in its settings.

Scripts can show a Live Activity in the notch: `qs -c lickintosh ipc call activity set <id> <title> <percent>`, then `... activity done <id>`.

</details>

## • configuration •

<details>
<summary>Show / hide</summary>

Almost everything is set in the **Settings** app, opened from the Apple menu ("System Settings…") or the dock. Values are saved by the shell in its configuration file.

<p align="center">
<img width="49%" alt="Settings" src="https://github.com/user-attachments/assets/657b6060-fc4f-4797-9326-94cabac4d5cf" />
<img width="49%" alt="Settings" src="https://github.com/user-attachments/assets/ae88562b-6be1-4818-a47e-15a2a8c40081" />
</p>

</details>

## • repository layout •

<details>
<summary>Show / hide</summary>

| Folder | Contents |
|---|---|
| `src/` | Everything Quickshell loads (`qs -p src`): `shell.qml`, `settings.qml`, `installer.qml` and the folders below |
| `src/ui/` | Interface: bar, dock, desktop, lock screen, OSD, settings, widgets |
| `src/components/` | Reusable components (buttons, sliders, glass, etc.) |
| `src/services/` | Shared services and state (network, Bluetooth, theme, configuration, language, etc.) |
| `src/assets/` | Icons, fonts, cursor, wallpapers, shaders, translations (`src/assets/i18n`) and Hyprland configuration |
| `src/tools/` | Helper scripts (battery history, power, calculator, thumbnails, Liquid Glass shaders) |
| `plugin/` | Two Hyprland plugins: title bars (`plugin/bars/`) and, in `plugin/capture/`, the one that exports the rendered scene to clients (used by the glass), its protocol, sample clients and QML module (`plugin/capture/README.md`) |
| `setup.fish` | Installation script |
| `setup.sh` | POSIX launcher: installs fish if needed, then runs `setup.fish` |

The Liquid Glass shaders are rebuilt with `src/tools/liquid-glass/build-shaders.sh`.

</details>

## • bugs and contributions •

Lickintosh is young and 1.2 is a beta: if something breaks, open an [issue](https://github.com/kelian-4/lickintosh/issues) with your distribution, the output of `./setup.fish --doctor` and the file `~/.local/state/lickintosh/shell.log`. Pull requests (code, translations, documentation fixes) are welcome; see `CONTRIBUTING.md`.

## • faq •

<details>
<summary>Show / hide</summary>

### How do I change the language?
The system language is detected at launch (French, English or Spanish, English by default). To force one: **Settings › General › Language & Region**.

### Why don't windows have the macOS Tahoe style?
I'm still working on window themes.

### My distribution isn't Arch, Debian or Fedora, what do I do?
Only those families get automatic dependency installation. On others, install the packages from the [requirements](#-requirements-) section by hand, then run `./setup.fish --skip-deps`.
You can also set things up manually or, even better, contribute to the script.

### Quickshell isn't in my repositories
It isn't available in every Arch, Debian and Fedora release: the script tells you and suggests the matching third-party repository.

### Some texts aren't translated
The English and Spanish translations are recent and may contain mistakes. Some texts remain in French: AI assistant messages and the installation script. Open an issue to report them or, even better, contribute to the project's translation.

</details>

## • credits and licenses •

<details>
<summary>Show / hide</summary>

- **Liquid Glass**: [OverShifted/LiquidGlass](https://github.com/OverShifted/LiquidGlass) (MIT) and MacTahoe Liquid KDE (GPL-3.0) served as study references for the effect. The shaders were modified and improved, and the capture system is ours. Licenses: `THIRD_PARTY_LICENSES/LiquidGlass-MIT.txt` and `THIRD_PARTY_LICENSES/MacTahoeLiquidKDE-GPL-3.0.txt`.
- **MacShell**: music widget and the graphical installer are adapted from [0-ss/MacShell](https://github.com/0-ss/MacShell) (MIT). License: `THIRD_PARTY_LICENSES/MacShell-MIT.txt`.
- **hymission**: Mission Control, Spaces and Stage Manager come from [gfhdhytghd/hymission](https://github.com/gfhdhytghd/hymission) (GPL-3.0), pinned to a fixed revision and built by `setup.fish`.
- **Icons**: [MacTahoe-icon-theme](https://github.com/vinceliuice/MacTahoe-icon-theme) by vinceliuice, "bold" variant.
- **SF fonts, cursor and wallpapers**: shipped in `src/assets/`. Their rights belong to their respective authors (the San Francisco fonts are Apple resources).

lickintosh is an independent project, not affiliated with Apple. macOS and Tahoe are trademarks of Apple Inc.

</details>

## • license •

lickintosh is free software, released under the [GNU General Public License v3.0 or later](LICENSE) (`GPL-3.0-or-later`). The full text is in the `LICENSE` file. Third-party components keep their own licenses, listed in `THIRD_PARTY_LICENSES/`.


[Additional terms](LICENSE-ADDITIONAL-TERMS) under section 7 apply. Based on lickintosh by kelian-4 and contributors: https://github.com/kelian-4/lickintosh

---

<div align="center">

### ⭐ Star history

<a href="https://star-history.com/#kelian-4/lickintosh&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=kelian-4/lickintosh&type=Date&theme=dark" />
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=kelian-4/lickintosh&type=Date" />
    <img alt="Star history" src="https://api.star-history.com/svg?repos=kelian-4/lickintosh&type=Date" width="600" />
  </picture>
</a>

</div>

Icônes teintées (option) : [macos-tahoe-liquid-kde](https://github.com/lestercorderomurillo/macos-tahoe-liquid-kde) de Lester Cordero Murillo, GPL-3.0, icônes Glass réduites à 256 px et livrées dans `src/assets/archives`, installées par `setup.fish`.
