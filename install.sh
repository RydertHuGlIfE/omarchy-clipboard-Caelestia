#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="$HOME/.local/share/omarchy-clipboard"
BIN_DIR="$HOME/.local/bin"
SYSTEMD_USER_DIR="$HOME/.config/systemd/user"
HYPR_DIR="$HOME/.config/hypr"

if [[ ! -d "$SCRIPT_DIR/shell/plugins/clipboard" ]]; then
  echo "Error: Run this script from inside the extracted folder containing 'shell/' and 'bin/'."
  exit 1
fi

echo "[1/6] Installing runtime dependencies (wl-clipboard, jq, wtype, python)..."
sudo pacman -S --needed --noconfirm wl-clipboard jq wtype python

echo "[2/6] Installing Omarchy clipboard files to $TARGET_DIR..."
rm -rf "$TARGET_DIR"
mkdir -p "$TARGET_DIR/bin" "$BIN_DIR" "$SYSTEMD_USER_DIR" "$HOME/.local/state/omarchy/current/theme"
cp -r "$SCRIPT_DIR/shell" "$TARGET_DIR/"
chmod +x "$TARGET_DIR/shell/plugins/clipboard/"*.sh

python3 -c 'from pathlib import Path
p = Path.home() / ".local/share/omarchy-clipboard/shell/Commons/Color.qml"
txt = p.read_text()
old = "  property FileView colorsFile: FileView {
    id: colorsFile
    path: root.currentThemePath + "/colors.toml"
    watchChanges: false"
new = "  property FileView colorsFile: FileView {
    id: colorsFile
    path: root.currentThemePath + "/colors.toml"
    watchChanges: true
    onFileChanged: this.reload()"
if old in txt:
p.write_text(txt.replace(old, new, 1))
'

echo "[3/6] Writing clipboard helper scripts..."
cat << 'EOF' > "$TARGET_DIR/bin/omarchy-clipboard-paste-text"
#!/usr/bin/env bash
set -euo pipefail

copy_only=0
shift_insert=0
index=""

while (( $# > 0 )); do
  case "$1" in
    --copy-only) copy_only=1; shift ;;
    --shift-insert) shift_insert=1; shift ;;
    --history-index) index="$2"; shift 2 ;;
    *) shift ;;
  esac
done

hist="$HOME/.local/state/omarchy/clipboard-history.json"
[[ -n "$index" && -f "$hist" ]] || exit 1

jq -rj --argjson i "$index" '.[$i].text // empty' "$hist" | wl-copy --type text/plain

if (( ! copy_only )); then
  sleep 0.08
  if (( shift_insert )); then
    wtype -M shift -k Insert -m shift 2>/dev/null || wtype -M ctrl -k v -m ctrl
  else
    wtype -M ctrl -k v -m ctrl
  fi
fi
EOF

cat << 'EOF' > "$TARGET_DIR/bin/omarchy-clipboard-paste-file"
#!/usr/bin/env bash
set -euo pipefail

copy_only=0
if [[ "${1:-}" == "--copy-only" ]]; then
  copy_only=1
  shift
fi

mime="${1:-image/png}"
path="${2:-}"
[[ -r "$path" ]] || exit 1

wl-copy --type "$mime" < "$path"

if (( ! copy_only )); then
  sleep 0.08
  wtype -M ctrl -k v -m ctrl
fi
EOF

cat << 'EOF' > "$TARGET_DIR/bin/omarchy-clipboard-open"
#!/usr/bin/env bash
set -euo pipefail

index=""
while (( $# > 0 )); do
  case "$1" in
    --history-index) index="$2"; shift 2 ;;
    *) shift ;;
  esac
done

hist="$HOME/.local/state/omarchy/clipboard-history.json"
[[ -n "$index" && -f "$hist" ]] || exit 1

entry_type=$(jq -r --argjson i "$index" '.[$i].type // empty' "$hist")
if [[ "$entry_type" == "image" ]]; then
  path=$(jq -r --argjson i "$index" '.[$i].path // empty' "$hist")
  [[ -n "$path" ]] && setsid -f xdg-open "$path" >/dev/null 2>&1
elif [[ "$entry_type" == "text" ]]; then
  text=$(jq -r --argjson i "$index" '.[$i].text // empty' "$hist")
  if [[ "$text" =~ ^https?:// ]]; then
    setsid -f xdg-open "$text" >/dev/null 2>&1
  else
    tmp=$(mktemp /tmp/clipboard-XXXXXX.txt)
    printf '%s' "$text" > "$tmp"
    setsid -f xdg-open "$tmp" >/dev/null 2>&1
  fi
fi
EOF

chmod +x "$TARGET_DIR/bin/omarchy-clipboard-"*

echo "[4/6] Setting up Caelestia live theme sync (colors.toml + systemd path)..."
cat << 'EOF' > "$BIN_DIR/caelestia-to-folio.py"
#!/usr/bin/env python3
import json
import os
from pathlib import Path

home = Path.home()
scheme_path = home / ".local/state/caelestia/scheme.json"
out_path = home / ".local/state/omarchy/current/theme/colors.toml"
out_path.parent.mkdir(parents=True, exist_ok=True)

def norm(val, fallback):
    if not isinstance(val, str) or not val.strip():
        return fallback
    s = val.strip()
    return s if s.startswith("#") else f"#{s}"

c = {}
if scheme_path.exists():
    try:
        data = json.loads(scheme_path.read_text(encoding="utf-8"))
        c = data.get("colours", data.get("colors", data)) if isinstance(data, dict) else {}
    except Exception:
        c = {}

bg = norm(c.get("surface") or c.get("background") or c.get("base"), "#121317")
fg = norm(c.get("onSurface") or c.get("foreground") or c.get("text"), "#e3e2e8")
accent = norm(c.get("primary") or c.get("accent"), "#a8c8ff")
sel_bg = norm(c.get("secondaryContainer") or c.get("surfaceContainerHigh") or accent, "#264777")
sel_fg = norm(c.get("onSecondaryContainer") or c.get("onPrimary") or fg, "#d6e3ff")
border = norm(c.get("outlineVariant") or c.get("outline") or accent, "#434750")

toml = f"""accent = "{accent}"
cursor = "{accent}"
foreground = "{fg}"
background = "{bg}"
selection_foreground = "{sel_fg}"
selection_background = "{sel_bg}"

color0 = "{norm(c.get('term0'), bg)}"
color1 = "{norm(c.get('term1') or c.get('error'), '#ffb4ab')}"
color2 = "{norm(c.get('term2'), '#a6d396')}"
color3 = "{norm(c.get('term3'), '#e5c18d')}"
color4 = "{norm(c.get('term4'), accent)}"
color5 = "{norm(c.get('term5'), '#d2bcfd')}"
color6 = "{norm(c.get('term6'), '#8ad3d6')}"
color7 = "{norm(c.get('term7'), fg)}"
color8 = "{norm(c.get('term8'), border)}"
color9 = "{norm(c.get('term9') or c.get('error'), '#ffb4ab')}"
color10 = "{norm(c.get('term10'), '#a6d396')}"
color11 = "{norm(c.get('term11'), '#e5c18d')}"
color12 = "{norm(c.get('term12'), accent)}"
color13 = "{norm(c.get('term13'), '#d2bcfd')}"
color14 = "{norm(c.get('term14'), '#8ad3d6')}"
color15 = "{norm(c.get('term15'), fg)}"

[menu]
border = "{accent}"
selected-border = "{accent}"
"""

out_path.write_text(toml, encoding="utf-8")
EOF
chmod +x "$BIN_DIR/caelestia-to-folio.py"
"$BIN_DIR/caelestia-to-folio.py"

cat << 'EOF' > "$SYSTEMD_USER_DIR/folio-caelestia-sync.service"
[Unit]
Description=Sync Caelestia color scheme to Omarchy colors.toml

[Service]
Type=oneshot
ExecStart=%h/.local/bin/caelestia-to-folio.py
EOF

cat << 'EOF' > "$SYSTEMD_USER_DIR/folio-caelestia-sync.path"
[Unit]
Description=Watch Caelestia scheme.json for theme changes

[Path]
PathChanged=%h/.local/state/caelestia/scheme.json
PathModified=%h/.local/state/caelestia/scheme.json

[Install]
WantedBy=default.target
EOF

systemctl --user daemon-reload
systemctl --user enable --now folio-caelestia-sync.path

echo "[5/6] Generating standalone Quickshell entry point..."
cat << 'EOF' > "$TARGET_DIR/shell/clipboard-standalone.qml"
import Quickshell
import Quickshell.Io
import "plugins/clipboard"

ShellRoot {
  Clipboard {
    id: clip
    omarchyPath: Quickshell.env("HOME") + "/.local/share/omarchy-clipboard"
  }

  IpcHandler {
    target: "clipboard"
    function toggle(): void { clip.toggle() }
    function open(): void { clip.open("{}") }
    function close(): void { clip.close() }
  }
}
EOF

echo "[6/6] Wiring Caelestia/Hyprland autostart & SUPER+V keybind..."
EXEC_CMD="env OMARCHY_PATH=$TARGET_DIR quickshell -p $TARGET_DIR/shell/clipboard-standalone.qml"
TOGGLE_CMD="quickshell ipc -p $TARGET_DIR/shell/clipboard-standalone.qml call clipboard toggle"

if [[ -f "$HYPR_DIR/hyprland/execs.lua" ]]; then
  if ! grep -Fq "clipboard-standalone.qml" "$HYPR_DIR/hyprland/execs.lua"; then
    sed -i -E 's|^([[:space:]]*)(["''"]wl-paste .*cliphist store["''"],?)|\1-- \2|' "$HYPR_DIR/hyprland/execs.lua"
    sed -i -E '0,/^\}/s|^\}|  "'"$EXEC_CMD"',\n\}|' "$HYPR_DIR/hyprland/execs.lua"
    echo "  -> Updated $HYPR_DIR/hyprland/execs.lua"
  fi
elif [[ -f "$HYPR_DIR/hyprland/execs.conf" ]]; then
  if ! grep -Fq "clipboard-standalone.qml" "$HYPR_DIR/hyprland/execs.conf"; then
    sed -i -E 's|^([[:space:]]*)(exec-once[[:space:]]*=[[:space:]]*wl-paste .*cliphist store.*)|\1# \2|' "$HYPR_DIR/hyprland/execs.conf"
    printf '\nexec-once = %s\n' "$EXEC_CMD" >> "$HYPR_DIR/hyprland/execs.conf"
    echo "  -> Updated $HYPR_DIR/hyprland/execs.conf"
  fi
fi

if [[ -f "$HYPR_DIR/hyprland/keybinds.lua" ]]; then
  if ! grep -Fq "clipboard-standalone.qml" "$HYPR_DIR/hyprland/keybinds.lua"; then
    sed -i -E 's|^([[:space:]]*)(.*["''"]V["''"].*cliphist.*)|\1-- \2|' "$HYPR_DIR/hyprland/keybinds.lua"
    sed -i -E '0,/^\}/s|^\}|  { "SUPER", "V", "exec", "'"$TOGGLE_CMD"'" },\n\}|' "$HYPR_DIR/hyprland/keybinds.lua"
    echo "  -> Updated $HYPR_DIR/hyprland/keybinds.lua"
  fi
elif [[ -f "$HYPR_DIR/hyprland/keybinds.conf" ]]; then
  if ! grep -Fq "clipboard-standalone.qml" "$HYPR_DIR/hyprland/keybinds.conf"; then
    sed -i -E 's|^([[:space:]]*)(bind.*[[:space:]]V,[[:space:]]*exec,.*cliphist.*)|\1# \2|' "$HYPR_DIR/hyprland/keybinds.conf"
    printf '\nbind = SUPER, V, exec, %s\n' "$TOGGLE_CMD" >> "$HYPR_DIR/hyprland/keybinds.conf"
    echo "  -> Updated $HYPR_DIR/hyprland/keybinds.conf"
  fi
fi

pkill -f "clipboard-standalone.qml" 2>/dev/null || true
nohup env OMARCHY_PATH="$TARGET_DIR" quickshell -p "$TARGET_DIR/shell/clipboard-standalone.qml" >/dev/null 2>&1 &
disown
command -v hyprctl >/dev/null 2>&1 && hyprctl reload >/dev/null 2>&1 || true

echo "Done! Clipboard manager and Caelestia theme sync are active."
