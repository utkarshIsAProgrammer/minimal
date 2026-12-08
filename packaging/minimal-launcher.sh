#!/usr/bin/env bash
# Minimal portable launcher — runs the bundled Neovim with Minimal's config.
# Usage: ./minimal [nvim args...]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Prefer bundled nvim; fall back to system nvim
if [ -x "$ROOT_DIR/bin/nvim" ]; then
  NVIM_BIN="$ROOT_DIR/bin/nvim"
elif command -v nvim >/dev/null 2>&1; then
  NVIM_BIN="$(command -v nvim)"
else
  echo "Neovim not found. Install neovim or use the bundled binary." >&2
  exit 1
fi

export NVIM_APPNAME=minimal
export MINIMAL_ROOT="$ROOT_DIR"
for cand in "$ROOT_DIR/bin/glibc/share/nvim/runtime" "$ROOT_DIR/bin/musl/share/nvim/runtime"; do
  if [ -d "$cand" ]; then export VIMRUNTIME="$cand"; break; fi
done
exec "$NVIM_BIN" -u "$ROOT_DIR/config/init.lua" "$@"