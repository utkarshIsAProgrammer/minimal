#!/usr/bin/env bash
# Build Minimal.AppImage. Requires: appimagetool (https://github.com/AppImage/appimagetool)
set -euo pipefail

VERSION="${1:-0.1.0}"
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

# Icon placeholder (text-based; replace with real png for polish)
# AppImage requires an icon; use a generated one if none provided
if [ -f "assets/icon.png" ]; then
  cp assets/icon.png "$APPDIR/usr/share/icons/hicolor/256x256/apps/minimal.png"
  cp assets/icon.png "$APPDIR/minimal.png"
else
  # create a minimal 1x1 png placeholder via python
  python3 - <<'PY'
import struct,zlib
def png(w,h):
    raw=b''
    for y in range(h):
        raw+=b'\x00'+b'\x1e\x1e\x2e'*w
    def chunk(t,d):
        return struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d)&0xffffffff)
    ihdr=struct.pack(">IIBBBBB",w,h,8,2,0,0,0)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',ihdr)+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b'')
open("placeholder.png","wb").write(png(256,256))
PY
  cp placeholder.png "$APPDIR/usr/share/icons/hicolor/256x256/apps/minimal.png"
  cp placeholder.png "$APPDIR/minimal.png"
  rm -f placeholder.png
fi

OUTDIR="${OUTDIR:-$(pwd)/dist}"
mkdir -p "$OUTDIR"
if command -v appimagetool >/dev/null 2>&1; then
  ARCH="$APPARCH" appimagetool "$APPDIR" "$OUTDIR/Minimal-$VERSION-$APPARCH.AppImage"
  echo "Built: $OUTDIR/Minimal-$VERSION-$APPARCH.AppImage"
else
  echo "appimagetool not found. AppDir prepared at: $APPDIR"
  echo "Install appimagetool then run: ARCH=$APPARCH appimagetool $APPDIR $OUTDIR/Minimal-$VERSION-$APPARCH.AppImage"
fi
EOF
chmod +x ~/.local/share/minimal/repo/packaging/build-appimage.sh
echo done