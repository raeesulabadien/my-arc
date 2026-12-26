#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "Installing My Arc on Linux..."
INSTALL_DIR="$HOME/.local/share/my_arc"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
ICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"

mkdir -p "$INSTALL_DIR" "$BIN_DIR" "$APP_DIR" "$ICON_DIR"

if [ -d "$SCRIPT_DIR/bundle" ]; then
  cp -r "$SCRIPT_DIR/bundle/"* "$INSTALL_DIR/"
  cp "$SCRIPT_DIR/my_arc.png" "$ICON_DIR/my_arc.png"
  cp "$SCRIPT_DIR/my_arc.desktop" "$APP_DIR/my_arc.desktop"
else
  cp -r "$SCRIPT_DIR/../build/linux/x64/release/bundle/"* "$INSTALL_DIR/"
  cp "$SCRIPT_DIR/packaging/my_arc.png" "$ICON_DIR/my_arc.png"
  cp "$SCRIPT_DIR/packaging/my_arc.desktop" "$APP_DIR/my_arc.desktop"
fi

cat > "$BIN_DIR/my_arc" <<EOF
#!/usr/bin/env bash
exec "$INSTALL_DIR/my_arc" "\$@"
EOF
chmod +x "$BIN_DIR/my_arc" "$INSTALL_DIR/my_arc"

sed -i "s|^Exec=.*|Exec=$BIN_DIR/my_arc|g" "$APP_DIR/my_arc.desktop"
sed -i "s|^Icon=.*|Icon=$ICON_DIR/my_arc.png|g" "$APP_DIR/my_arc.desktop"

update-desktop-database "$APP_DIR" 2>/dev/null || true
echo "Done! Launch 'My Arc' from your application launcher or run: $BIN_DIR/my_arc"
