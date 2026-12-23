#!/usr/bin/env bash
set -euo pipefail

echo "Installing My Arc on Fedora Linux..."
INSTALL_DIR="$HOME/.local/share/my_arc"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
ICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"

mkdir -p "$INSTALL_DIR" "$BIN_DIR" "$APP_DIR" "$ICON_DIR"

# Copy built Flutter Linux bundle (expects build/linux/x64/release/bundle/)
cp -r build/linux/x64/release/bundle/* "$INSTALL_DIR/"
ln -sf "$INSTALL_DIR/my_arc" "$BIN_DIR/my_arc"

# Install app icon and .desktop launcher
cp assets/images/my_arc_logo.jpg "$ICON_DIR/my_arc.jpg"
cp linux/packaging/my_arc.desktop "$APP_DIR/my_arc.desktop"
sed -i "s|Exec=my_arc|Exec=$BIN_DIR/my_arc|g" "$APP_DIR/my_arc.desktop"
sed -i "s|Icon=my_arc|Icon=$ICON_DIR/my_arc.jpg|g" "$APP_DIR/my_arc.desktop"

update-desktop-database "$APP_DIR" 2>/dev/null || true
echo "Done! You can now launch 'My Arc' from your Fedora application menu."
