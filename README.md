# Caelestia Omarchy Clipboard

A standalone port of Omarchy's split-pane Quickshell clipboard manager for **Arch Linux + Hyprland + Caelestia**, complete with live theme synchronization and automatic Hyprland configuration wiring.

This is taken straight raw from omarchy without any changes, so that is why the folder structure should include omarchy in it..... :D

## Features

- **Split-Pane Overlay UI:** Live search filtering on the left with full text and image previews on the right.
- **Persistent History & Image Capture:** Stores up to 500 entries in `~/.local/state/omarchy/clipboard-history.json` with SHA-256 deduplicated image caching and automatic orphan cleanup.
- **Persistence After App Exit:** Re-offers copied text and images to the Wayland clipboard when the source application closes.
- **Live Caelestia Theme Sync:** Includes a `systemd --user` path watcher (`folio-caelestia-sync.path`) that translates `~/.local/state/caelestia/scheme.json` into `~/.local/state/omarchy/current/theme/colors.toml` whenever your Caelestia color scheme changes.
- **Zero-Config Hyprland Wiring:** Automatically detects Caelestia's `.lua` (`execs.lua` / `keybinds.lua`) or `.conf` (`execs.conf` / `keybinds.conf`) configs, disables conflicting `cliphist` watchers, starts the daemon, and binds `SUPER + V`.

## Prerequisites

- **Arch Linux** (or an Arch-based distribution with `pacman`)
- **Hyprland** & **Caelestia Shell** (`quickshell` installed)

*(The installer automatically installs `wl-clipboard`, `jq`, `wtype`, and `python` via `pacman`.)*

## Installation

1. **Install Instructions ARCH:**
   ```bash
   git clone https://github.com/RydertHuGlIfE/omarchy-clipboard-Caelestia.git
   cd omarchy-clipboard-Caelestia
   ./install.sh


To test You can use 
```bash
   quickshell ipc -p ~/.local/share/omarchy-clipboard/shell/clipboard-standalone.qml call clipboard      toggle
```
to check if the clipboard is working on not
