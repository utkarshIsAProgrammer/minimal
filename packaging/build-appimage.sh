#!/usr/bin/env bash
# Build Minimal.AppImage. Requires: appimagetool (https://github.com/AppImage/appimagetool)
set -euo pipefail

VERSION="${1:-0.3.0-beta.1}"
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64) APPARCH="x86_64" ;;
  aarch64) APPARCH="aarch64" ;;
  *) echo "Unsupported arch: $ARCH" >&2; exit 1 ;;
esac

# First build portable tree
bash packaging/build-portable.sh "$VERSION"
TARBALL="dist/minimal-$VERSION-linux-$ARCH.tar.gz"
[ -f "$TARBALL" ] || { echo "portable tarball missing"; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
tar -xzf "$TARBALL" -C "$WORK"
SRC="$WORK/minimal-$VERSION-linux-$ARCH"

APPDIR="$WORK/Minimal.AppDir"
mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/share/applications" "$APPDIR/usr/share/icons/hicolor/256x256/apps"

cp -r "$SRC"/* "$APPDIR/usr/"
# AppRun entry point
cat > "$APPDIR/AppRun" <<'EOF'
#!/usr/bin/env bash
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/minimal" "$@"
EOF
chmod +x "$APPDIR/AppRun"

# Desktop file
cat > "$APPDIR/usr/share/applications/minimal.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Minimal
Exec=minimal
Icon=minimal
Categories=Development;TextEditor;
Terminal=true
EOF
cp "$APPDIR/usr/share/applications/minimal.desktop" "$APPDIR/minimal.desktop"

# Icon: use the real Minimal icon. Fallback chain: assets/minimal.png,
# then assets/icon.png (legacy name), then fail with a clear message.
# (The old code looked for assets/icon.png only and generated a 1x1
# placeholder PNG when it was absent.)
ICON_SRC=""
if [ -f "assets/minimal.png" ]; then
  ICON_SRC="assets/minimal.png"
elif [ -f "assets/icon.png" ]; then
  ICON_SRC="assets/icon.png"
else
  echo "error: no app icon found (looked for assets/minimal.png, assets/icon.png)" >&2
  exit 1
fi
cp "$ICON_SRC" "$APPDIR/usr/share/icons/hicolor/256x256/apps/minimal.png"
cp "$ICON_SRC" "$APPDIR/minimal.png"

OUTDIR="${OUTDIR:-$(pwd)/dist}"
mkdir -p "$OUTDIR"
if command -v appimagetool >/dev/null 2>&1; then
  ARCH="$APPARCH" appimagetool "$APPDIR" "$OUTDIR/Minimal-$VERSION-$APPARCH.AppImage"
  echo "Built: $OUTDIR/Minimal-$VERSION-$APPARCH.AppImage"
else
  echo "appimagetool not found. AppDir prepared at: $APPDIR"
  echo "Install appimagetool then run: ARCH=$APPARCH appimagetool $APPDIR $OUTDIR/Minimal-$VERSION-$APPARCH.AppImage"
fi