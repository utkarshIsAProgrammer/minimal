#!/usr/bin/env bash
# ==============================================================================
# MINIMAL GUI — One-Command Installer (bundled Neovim + Neovide)
# Usage: bash install-gui.sh   (or: curl -fsSL <url> | bash)
# Supports: Linux x86_64 (glibc or musl). Auto-detects arch/libc.
# ==============================================================================
set -euo pipefail

VERSION="1.0.0"
INSTALL_DIR="${MINIMAL_INSTALL_DIR:-$HOME/.local/share/minimal-gui}"
BIN_DIR="$HOME/.local/bin"
DESKTOP_DIR="$HOME/.local/share/applications"
ICON_DIR="$HOME/.local/share/icons"

# Colors
BOLD="\033[1m"
GREEN="\033[1;32m"
CYAN="\033[1;36m"
YELLOW="\033[1;33m"
RED="\033[1;31m"
DIM="\033[2m"
RESET="\033[0m"

log() { echo -e "${GREEN}▸${RESET} $*"; }
ok()  { echo -e "${GREEN}✔${RESET} $*"; }
warn(){ echo -e "${YELLOW}⚠${RESET} $*"; }
err() { echo -e "${RED}✖${RESET} $*" >&2; }
step(){ echo -e "\n${CYAN}${BOLD}── $* ──${RESET}"; }

banner() {
  echo -e "${CYAN}${BOLD}"
  cat <<'ASCII'
  ███╗   ███╗██╗███╗   ██╗██╗███╗   ███╗ █████╗ ██╗
  ████╗ ████║██║████╗  ██║██║████╗ ████║██╔══██╗██║
  ██╔████╔██║██║██╔██╗ ██║██║██╔████╔██║███████║██║
  ██║╚██╔╝██║██║██║╚██╗██║██║██║╚██╔╝██║██╔══██║██║
  ██║ ╚═╝ ██║██║██║ ╚████║██║██║ ╚═╝ ██║██║  ██║███████╗
  ╚═╝     ╚═╝╚═╝╚═╝  ╚═══╝╚═╝╚═╝     ╚═╝╚═╝  ╚═╝╚══════╝
ASCII
  echo -e "${RESET}"
  echo -e "        ${DIM}The Fluent Code Editor — GUI Bundle Installer${RESET}"
  echo -e "                   ${DIM}crafted by indiedev${RESET}"
  echo ""
}

banner

# --- Platform detection ---
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64) NVIM_ARCH="x86_64"; NEOVIDE_ARCH="x86_64" ;;
  aarch64|arm64) NVIM_ARCH="arm64"; NEOVIDE_ARCH="aarch64" ;;
  *) err "Unsupported arch: $ARCH (supported: x86_64, aarch64)"; exit 1 ;;
esac

detect_libc() {
  if [ -f /lib/ld-musl-x86_64.so.1 ] || [ -f /lib/ld-musl-aarch64.so.1 ]; then echo musl; return; fi
  if command -v ldd >/dev/null 2>&1 && ldd --version 2>&1 | grep -qi musl; then echo musl; return; fi
  echo glibc
}
LIBC="$(detect_libc)"
SUFFIX=""; [ "$LIBC" = "musl" ] && SUFFIX="-musl"

# --- Dependency check ---
for cmd in curl tar; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    err "Missing required command: $cmd"; exit 1
  fi
done

CACHE_DIR="${HOME}/.cache/minimal-gui-build"
mkdir -p "$CACHE_DIR" "$INSTALL_DIR" "$BIN_DIR" "$DESKTOP_DIR" "$ICON_DIR"

step "Detecting platform"
log "Platform: $ARCH / $LIBC"
log "Install dir: $INSTALL_DIR"

# --- Download Neovim (latest) ---
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/minimal-gui"
mkdir -p "$STAGE/bin" "$STAGE/config"

NVIM_TAR="$CACHE_DIR/nvim-linux-${NVIM_ARCH}${SUFFIX}.tar.gz"
NVIM_URL="https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${NVIM_ARCH}${SUFFIX}.tar.gz"
if [ ! -f "$NVIM_TAR" ]; then
  step "Downloading Neovim (latest)"
log "Fetching Neovim ($LIBC)..."
  curl -fsSL "$NVIM_URL" -o "$NVIM_TAR" || { err "Failed to download Neovim"; exit 1; }
fi
log "Extracting..."
mkdir -p "$STAGE/bin/$LIBC"
tar -xzf "$NVIM_TAR" -C "$STAGE/bin/$LIBC" --strip-components=1
if [ -x "$STAGE/bin/$LIBC/bin/nvim" ]; then
  mv "$STAGE/bin/$LIBC/bin"/* "$STAGE/bin/$LIBC/" 2>/dev/null || true
  rmdir "$STAGE/bin/$LIBC/bin" 2>/dev/null || true
fi
# Also copy glibc binary as default
if [ "$LIBC" = "glibc" ] && [ -x "$STAGE/bin/glibc/nvim" ]; then
  cp "$STAGE/bin/glibc/nvim" "$STAGE/bin/nvim"
elif [ -x "$STAGE/bin/$LIBC/nvim" ]; then
  cp "$STAGE/bin/$LIBC/nvim" "$STAGE/bin/nvim"
fi

# --- Download Neovide (latest) ---
if [ -n "$NEOVIDE_ARCH" ]; then
  NEOVIDE_TAR="$CACHE_DIR/neovide-linux-${NEOVIDE_ARCH}.tar.gz"
  NEOVIDE_URL="https://github.com/neovide/neovide/releases/latest/download/neovide-linux-${NEOVIDE_ARCH}.tar.gz"
  if [ ! -f "$NEOVIDE_TAR" ]; then
    step "Downloading Neovide (latest)"
log "Fetching Neovide..."
    if curl -fsSL "$NEOVIDE_URL" -o "$NEOVIDE_TAR" 2>/dev/null; then
      :
    else
      # Try alternative URL format
      NEOVIDE_URL="https://github.com/neovide/neovide/releases/latest/download/neovide"
      curl -fsSL "$NEOVIDE_URL" -o "$NEOVIDE_TAR" 2>/dev/null || true
    fi
  fi
  if [ -f "$NEOVIDE_TAR" ]; then
    mkdir -p "$STAGE/bin/neovide-extract"
    tar -xzf "$NEOVIDE_TAR" -C "$STAGE/bin/neovide-extract" 2>/dev/null || true
    NEOVIDE_BIN="$(find "$STAGE/bin/neovide-extract" -name neovide -type f 2>/dev/null | head -1)"
    if [ -n "$NEOVIDE_BIN" ]; then
      cp "$NEOVIDE_BIN" "$STAGE/bin/neovide"
      chmod +x "$STAGE/bin/neovide"
      ok "Neovide ready"
    else
      # Maybe it's a raw binary
      if file "$NEOVIDE_TAR" 2>/dev/null | grep -qi "executable\|ELF"; then
        cp "$NEOVIDE_TAR" "$STAGE/bin/neovide"
        chmod +x "$STAGE/bin/neovide"
        ok "Neovide ready"
      else
        log "Neovide download failed — will use terminal fallback."
      fi
    fi
    rm -rf "$STAGE/bin/neovide-extract"
  fi
fi

# --- Copy Minimal config ---
step "Installing Minimal config"
# Find the repo (either cwd or clone)
REPO_DIR=""
for cand in "$(pwd)" "$HOME/minimal" "/tmp/minimal" "/tmp/minimal-test/minimal"; do
  if [ -f "$cand/config/init.lua" ] || [ -f "$cand/lua/minimal_runtime.lua" ]; then
    REPO_DIR="$cand"; break
  fi
done

if [ -n "$REPO_DIR" ] && [ -d "$REPO_DIR/config" ]; then
  cp -r "$REPO_DIR/config" "$STAGE/"
elif [ -n "$REPO_DIR" ] && [ -d "$REPO_DIR/lua" ]; then
  mkdir -p "$STAGE/config"
  cp -r "$REPO_DIR"/*.lua "$STAGE/config/" 2>/dev/null || true
  cp -r "$REPO_DIR/lua" "$STAGE/config/" 2>/dev/null || true
else
  # Download config from GitHub
  log "Downloading Minimal config from GitHub..."
  CONFIG_TAR="$CACHE_DIR/minimal-config.tar.gz"
  if [ ! -f "$CONFIG_TAR" ]; then
    curl -fsSL "https://github.com/utkarshIsAProgrammer/minimal/archive/refs/heads/main.tar.gz" -o "$CONFIG_TAR"
  fi
  mkdir -p "$STAGE/config-extract"
  tar -xzf "$CONFIG_TAR" -C "$STAGE/config-extract" --strip-components=1
  if [ -d "$STAGE/config-extract/config" ]; then
    cp -r "$STAGE/config-extract/config" "$STAGE/"
  fi
  rm -rf "$STAGE/config-extract"
fi

# --- Clone plugins into bundle ---
step "Cloning plugins"
SITE_DIR="$STAGE/site"
mkdir -p "$SITE_DIR/pack/plugins/start" "$SITE_DIR/pack/plugins/opt"
PLUGINS_DIR="$SITE_DIR/pack/plugins/start"
OPT_PLUGINS_DIR="$SITE_DIR/pack/plugins/opt"
clone_plugin() {
  local repo="$1" lazy="$2" dest_base="$PLUGINS_DIR"
  [ "$lazy" = "true" ] && dest_base="$OPT_PLUGINS_DIR"
  local pname="${repo##*/}"
  [ -d "$dest_base/$pname" ] && return 0
  git clone --depth 1 "https://github.com/$repo.git" "$dest_base/$pname" 2>/dev/null || true
}
for p in "akinsho/bufferline.nvim" "nvim-tree/nvim-tree.lua" "nvim-tree/nvim-web-devicons"; do clone_plugin "$p" true; done
for p in "L3MON4D3/LuaSnip" "rafamadriz/friendly-snippets" "hrsh7th/nvim-cmp" "hrsh7th/cmp-buffer" "saadparwaiz1/cmp_luasnip" "hrsh7th/cmp-nvim-lsp" "hrsh7th/cmp-nvim-lua" "hrsh7th/cmp-path" "windwp/nvim-autopairs" "mattn/emmet-vim" "stevearc/conform.nvim" "NvChad/nvim-colorizer.lua" "lukas-reineke/indent-blankline.nvim" "brenton-leighton/multiple-cursors.nvim" "neovim/nvim-lspconfig" "nvim-treesitter/nvim-treesitter" "lewis6991/gitsigns.nvim" "HiPhish/rainbow-delimiters.nvim"; do clone_plugin "$p" true; done

# Ensure init.lua exists
if [ ! -f "$STAGE/config/init.lua" ]; then
  cat > "$STAGE/config/init.lua" <<'EOF'
vim.opt.runtimepath:prepend(vim.fn.stdpath("config"))
require("minimal_runtime").boot_after_paint()
EOF
fi

# --- Create launcher ---
cp -r /dev/null /dev/null 2>/dev/null || true
cat > "$STAGE/minimal" <<'LAUNCHER'
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
ROOT_DIR="$SCRIPT_DIR"
export NVIM_APPNAME=minimal
export MINIMAL_ROOT="$ROOT_DIR"

# Detect libc
detect_libc() {
  if [ -f /lib/ld-musl-x86_64.so.1 ] || [ -f /lib/ld-musl-aarch64.so.1 ]; then echo musl; return; fi
  if command -v ldd >/dev/null 2>&1 && ldd --version 2>&1 | grep -qi musl; then echo musl; return; fi
  echo glibc
}
LIBC="$(detect_libc)"

# Set VIMRUNTIME so bundled nvim finds its runtime files
for cand in "$ROOT_DIR/bin/$LIBC/share/nvim/runtime" "$ROOT_DIR/bin/glibc/share/nvim/runtime"; do
  if [ -d "$cand" ]; then export VIMRUNTIME="$cand"; break; fi
done

# Find nvim binary
NVIM_BIN=""
for cand in "$ROOT_DIR/bin/$LIBC/nvim" "$ROOT_DIR/bin/glibc/nvim" "$ROOT_DIR/bin/nvim"; do
  if [ -x "$cand" ]; then NVIM_BIN="$cand"; break; fi
done
[ -z "$NVIM_BIN" ] && command -v nvim >/dev/null 2>&1 && NVIM_BIN="$(command -v nvim)"

# Try Neovide (GUI) first
if [ "${MINIMAL_TERMINAL:-0}" != "1" ] && [ -x "$ROOT_DIR/bin/neovide" ]; then
  if ldconfig -p 2>/dev/null | grep -qi 'libGL\\|libEGL\\|libvulkan' || ls /usr/lib/libGL.so* >/dev/null 2>&1; then
    # Strip --gui flag (already GUI mode)
    ARGS=()
    for a in "$@"; do [ "$a" != "--gui" ] && ARGS+=("$a"); done
    exec "$ROOT_DIR/bin/neovide" --neovim-bin "$NVIM_BIN" "${ARGS[@]}" -- -u "$ROOT_DIR/config/init.lua"
  fi
fi

# Fallback to terminal
if [ ! -t 0 ] && [ ! -t 1 ]; then
  TERM_CMD=""
  for t in x-terminal-emulator kitty alacritty wezterm gnome-terminal konsole xfce4-terminal foot xterm; do
    if command -v "$t" >/dev/null 2>&1; then TERM_CMD="$t"; break; fi
  done
  if [ -n "$TERM_CMD" ]; then
    case "$TERM_CMD" in
      gnome-terminal) exec gnome-terminal -- "$ROOT_DIR/minimal" "$@" ;;
      konsole) exec konsole -e "$ROOT_DIR/minimal" "$@" ;;
      *) exec "$TERM_CMD" -e "$ROOT_DIR/minimal" "$@" ;;
    esac
  fi
fi

exec "$NVIM_BIN" -u "$ROOT_DIR/config/init.lua" "$@"
LAUNCHER
chmod +x "$STAGE/minimal"

# --- Install ---
step "Installing"
rm -rf "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR"
cp -r "$STAGE"/* "$INSTALL_DIR/"

# Symlink launcher
ln -sf "$INSTALL_DIR/minimal" "$BIN_DIR/minimal"
ok "Launcher: $BIN_DIR/minimal"

# Desktop entry
cat > "$DESKTOP_DIR/minimal.desktop" <<EOF
[Desktop Entry]
Name=Minimal
Comment=The Fluent Code Editor
Exec=$INSTALL_DIR/minimal --gui %F
Icon=minimal
Type=Application
Categories=Development;TextEditor;
Terminal=false
EOF
ok "Desktop entry created"

# Icon (if available)
if [ -f "$INSTALL_DIR/assets/minimal.png" ]; then
  cp "$INSTALL_DIR/assets/minimal.png" "$ICON_DIR/minimal.png" 2>/dev/null || true
fi

echo ""
echo -e "${GREEN}${BOLD}  ✅ Installation complete!${RESET}"
echo ""
echo -e "  ${BOLD}Run:${RESET} ${CYAN}minimal${RESET}"
echo -e "  ${DIM}(GUI mode if GL libs present, else terminal fallback)${RESET}"
echo ""
