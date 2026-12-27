#!/usr/bin/env bash
# Minimal GUI launcher — Neovide only. Minimal is a GUI-only editor.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Detect libc
detect_libc() {
  if [ -f /lib/ld-musl-x86_64.so.1 ] || [ -f /lib/ld-musl-aarch64.so.1 ] || \
     [ -f /lib/ld-musl-armhf.so.1 ]; then echo musl; return; fi
  if command -v ldd >/dev/null 2>&1 && ldd --version 2>&1 | grep -qi musl; then echo musl; return; fi
  echo glibc
}
LIBC="$(detect_libc)"

# Set VIMRUNTIME so bundled nvim finds its runtime files and parsers
for cand in "$ROOT_DIR/bin/$LIBC/share/nvim/runtime" "$ROOT_DIR/bin/glibc/share/nvim/runtime"; do
  if [ -d "$cand" ]; then export VIMRUNTIME="$cand"; break; fi
done

NEOVIDE=""
for cand in "$ROOT_DIR/bin/neovide" "$ROOT_DIR/bin/neovide-linux-x86_64/neovide"; do
  if [ -x "$cand" ]; then NEOVIDE="$cand"; break; fi
done
if [ -z "$NEOVIDE" ]; then
  echo "Error: Neovide is missing from this bundle. Reinstall Minimal." >&2
  exit 1
fi

NVIM_BIN=""
for cand in "$ROOT_DIR/bin/$LIBC/nvim" "$ROOT_DIR/bin/glibc/nvim" "$ROOT_DIR/bin/nvim"; do
  if [ -x "$cand" ]; then NVIM_BIN="$cand"; break; fi
done
if [ -z "$NVIM_BIN" ]; then
  echo "Error: the bundled Neovim is missing. Reinstall Minimal." >&2
  exit 1
fi

export NVIM_APPNAME=minimal
export MINIMAL_ROOT="$ROOT_DIR"
exec "$NEOVIDE" --neovim-bin "$NVIM_BIN" -- -u "$ROOT_DIR/config/init.lua" "$@"
