#!/usr/bin/env bash
# Build a portable tarball: minimal-<version>-linux-<arch>.tar.gz
# Contains: bin/nvim (bundled), config/, minimal launcher.
set -euo pipefail

VERSION="${1:-0.1.0}"
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64) NVIM_ARCH="x86_64" ;;
  aarch64|arm64) NVIM_ARCH="arm64" ;;
  *) echo "Unsupported arch: $ARCH" >&2; exit 1 ;;
esac

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/minimal-$VERSION-linux-$ARCH"
mkdir -p "$STAGE/bin" "$STAGE/config" "$STAGE/site"

# 1. Download pinned Neovim binary (if not already cached)
NVIM_URL="https://github.com/neovim/neovim/releases/download/v0.10.4/nvim-linux-${NVIM_ARCH}.tar.gz"
CACHE_DIR="${HOME}/.cache/minimal-build"
mkdir -p "$CACHE_DIR"
TAR="$CACHE_DIR/nvim-linux-${NVIM_ARCH}.tar.gz"
if [ ! -f "$TAR" ]; then
  echo "Downloading Neovim..."
  curl -fsSL "$NVIM_URL" -o "$TAR"
fi
tar -xzf "$TAR" -C "$STAGE/bin" --strip-components=1
# nvim-linux tarball extracts to bin/nvim etc; ensure binary present
if [ ! -x "$STAGE/bin/bin/nvim" ] && [ -x "$STAGE/bin/nvim" ]; then
  : # already flat
fi
# Normalize: move bin/nvim up if nested
if [ -x "$STAGE/bin/bin/nvim" ]; then
  mv "$STAGE/bin/bin"/* "$STAGE/bin/" 2>/dev/null || true
  rmdir "$STAGE/bin/bin" 2>/dev/null || true
fi

# 2. Copy Minimal config
cp -r config "$STAGE/"
cp -r lua 2>/dev/null "$STAGE/config/" 2>/dev/null || true
# The repo stores config under config/lua; ensure init.lua exists at config/init.lua
if [ ! -f "$STAGE/config/init.lua" ] && [ -f "$STAGE/config/lua/minimal_runtime.lua" ]; then
  # create a shim init.lua that bootstraps minimal_runtime
  cat > "$STAGE/config/init.lua" <<'EOF'
vim.opt.runtimepath:prepend(vim.fn.stdpath("config"))
require("minimal_runtime").boot_after_paint()
EOF
fi

# 3. Launcher
cp packaging/minimal-launcher.sh "$STAGE/minimal"
chmod +x "$STAGE/minimal"

# 4. Package
OUTDIR="${OUTDIR:-$(pwd)/dist}"
mkdir -p "$OUTDIR"
cd "$WORK"
tar -czf "$OUTDIR/minimal-$VERSION-linux-$ARCH.tar.gz" "minimal-$VERSION-linux-$ARCH"
echo "Built: $OUTDIR/minimal-$VERSION-linux-$ARCH.tar.gz"
EOF
chmod +x ~/.local/share/minimal/repo/packaging/build-portable.sh
echo done