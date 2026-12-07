#!/usr/bin/env bash
# Build a GUI portable bundle: minimal-gui-<version>-linux-x86_64.tar.gz
# Contains: bin/nvim (glibc+musl), bin/neovide, config/, minimal-gui launcher.
set -euo pipefail

VERSION="${1:-0.1.0}"
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64) NVIM_ARCH="x86_64"; NEOVIDE_ARCH="x86_64" ;;
  *) echo "GUI bundle currently supports x86_64 only (Neovide limitation)" >&2; exit 1 ;;
esac

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/minimal-gui-$VERSION-linux-$ARCH"
mkdir -p "$STAGE/bin" "$STAGE/config" "$STAGE/site"

# 1. Download Neovim (glibc + musl)
CACHE_DIR="${HOME}/.cache/minimal-build"
mkdir -p "$CACHE_DIR"
for LIBC in glibc musl; do
  SUFFIX=""; [ "$LIBC" = "musl" ] && SUFFIX="-musl"
  NVIM_URL="https://github.com/neovim/neovim/releases/download/v0.10.4/nvim-linux-${NVIM_ARCH}${SUFFIX}.tar.gz"
  TAR="$CACHE_DIR/nvim-linux-${NVIM_ARCH}${SUFFIX}.tar.gz"
  if [ ! -f "$TAR" ]; then
    echo "Downloading Neovim ($LIBC)..."
    if curl -fsSL "$NVIM_URL" -o "$TAR" 2>/dev/null; then :; else rm -f "$TAR"; continue; fi
  fi
  mkdir -p "$STAGE/bin/$LIBC"
  tar -xzf "$TAR" -C "$STAGE/bin/$LIBC" --strip-components=1
  if [ -x "$STAGE/bin/$LIBC/bin/nvim" ]; then
    mv "$STAGE/bin/$LIBC/bin"/* "$STAGE/bin/$LIBC/" 2>/dev/null || true
    rmdir "$STAGE/bin/$LIBC/bin" 2>/dev/null || true
  fi
done
if [ -x "$STAGE/bin/glibc/nvim" ]; then cp "$STAGE/bin/glibc/nvim" "$STAGE/bin/nvim"; fi

# 2. Download Neovide
NEOVIDE_URL="https://github.com/neovide/neovide/releases/latest/download/neovide-linux-x86_64.tar.gz"
NEOVIDE_TAR="$CACHE_DIR/neovide-linux-x86_64.tar.gz"
if [ ! -f "$NEOVIDE_TAR" ]; then
  echo "Downloading Neovide..."
  curl -fsSL "$NEOVIDE_URL" -o "$NEOVIDE_TAR"
fi
mkdir -p "$STAGE/bin/neovide-extract"
tar -xzf "$NEOVIDE_TAR" -C "$STAGE/bin/neovide-extract" 2>/dev/null || true
# find the neovide binary
NEOVIDE_BIN="$(find "$STAGE/bin/neovide-extract" -name neovide -type f | head -1)"
if [ -n "$NEOVIDE_BIN" ]; then
  cp "$NEOVIDE_BIN" "$STAGE/bin/neovide"
  chmod +x "$STAGE/bin/neovide"
fi
rm -rf "$STAGE/bin/neovide-extract"

# 3. Copy Minimal config
cp -r config "$STAGE/"
if [ ! -f "$STAGE/config/init.lua" ] && [ -f "$STAGE/config/lua/minimal_runtime.lua" ]; then
  cat > "$STAGE/config/init.lua" <<'EOF'
vim.opt.runtimepath:prepend(vim.fn.stdpath("config"))
require("minimal_runtime").boot_after_paint()
EOF
fi

# 4. Launcher
cp packaging/minimal-gui-launcher.sh "$STAGE/minimal"
chmod +x "$STAGE/minimal"

# 5. Package
OUTDIR="${OUTDIR:-$(pwd)/dist}"
mkdir -p "$OUTDIR"
cd "$WORK"
tar -czf "$OUTDIR/minimal-gui-$VERSION-linux-$ARCH.tar.gz" "minimal-gui-$VERSION-linux-$ARCH"
echo "Built: $OUTDIR/minimal-gui-$VERSION-linux-$ARCH.tar.gz"
EOF
chmod +x ~/.local/share/minimal/repo/packaging/build-gui.sh
echo done