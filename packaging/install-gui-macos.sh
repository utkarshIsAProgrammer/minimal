#!/usr/bin/env bash
# Minimal GUI — macOS One-Command Installer (bundled Neovim + Neovide)
set -euo pipefail
VERSION="1.0.0"
INSTALL_DIR="${MINIMAL_INSTALL_DIR:-$HOME/.local/share/minimal-gui}"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/Applications"
CACHE_DIR="${HOME}/.cache/minimal-gui-build"
BOLD="\033[1m"; GREEN="\033[1;32m"; CYAN="\033[1;36m"; YELLOW="\033[1;33m"; RED="\033[1;31m"; DIM="\033[2m"; RESET="\033[0m"
log()  { echo -e "${GREEN}▸${RESET} $*"; }
ok()   { echo -e "${GREEN}✔${RESET} $*"; }
warn() { echo -e "${YELLOW}⚠${RESET} $*"; }
err()  { echo -e "${RED}✖${RESET} $*" >&2; }
step() { echo -e "\n${CYAN}${BOLD}── $* ──${RESET}"; }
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
  echo -e "        ${DIM}The Fluent Code Editor — macOS GUI Bundle Installer${RESET}"
  echo -e "                   ${DIM}crafted by indiedev${RESET}"
  echo ""
}
banner
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64) NVIM_ARCH="x86_64"; NEOVIDE_ARCH="x86_64-apple-darwin" ;;
  arm64)  NVIM_ARCH="arm64";  NEOVIDE_ARCH="aarch64-apple-darwin" ;;
  *) err "Unsupported arch: $ARCH"; exit 1 ;;
esac
step "Detecting platform"; log "Platform: macOS / $ARCH"
for cmd in curl tar git; do command -v "$cmd" >/dev/null 2>&1 || { err "Missing: $cmd"; exit 1; }; done
mkdir -p "$CACHE_DIR" "$INSTALL_DIR" "$BIN_DIR" "$APP_DIR"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
STAGE="$TMP/minimal-gui-$VERSION"; mkdir -p "$STAGE/bin" "$STAGE/config" "$STAGE/site/pack/plugins/start" "$STAGE/site/pack/plugins/opt"

step "Downloading Neovim (latest)"
NVIM_TAR="$CACHE_DIR/nvim-macos-${NVIM_ARCH}.tar.gz"
NVIM_URL="https://github.com/neovim/neovim/releases/latest/download/nvim-macos-${NVIM_ARCH}.tar.gz"
[ -f "$NVIM_TAR" ] || { log "Fetching Neovim..."; curl -fL --progress-bar "$NVIM_URL" -o "$NVIM_TAR"; }
log "Extracting..."
tar -xzf "$NVIM_TAR" -C "$STAGE/bin"
NVIM_DIR="$(find "$STAGE/bin" -maxdepth 1 -type d -name 'nvim-*' | head -1)"
[ -n "$NVIM_DIR" ] && mv "$NVIM_DIR" "$STAGE/bin/nvim-macos"
NVIM_BIN="$STAGE/bin/nvim-macos/bin/nvim"
[ -x "$NVIM_BIN" ] || NVIM_BIN="$STAGE/bin/nvim-macos/nvim"
ok "Neovim ready"

step "Downloading Neovide (latest)"
NEOVIDE_DMG="$CACHE_DIR/neovide-macos-${ARCH}.dmg"
NEOVIDE_URL="https://github.com/neovide/neovide/releases/latest/download/Neovide.dmg"
[ -f "$NEOVIDE_DMG" ] || { log "Fetching Neovide..."; curl -fL --progress-bar "$NEOVIDE_URL" -o "$NEOVIDE_DMG" 2>/dev/null || true; }
if [ -f "$NEOVIDE_DMG" ]; then
  MNT="$TMP/neovide-mnt"; mkdir -p "$MNT"
  if hdiutil attach "$NEOVIDE_DMG" -mountpoint "$MNT" -nobrowse -quiet 2>/dev/null; then
    [ -d "$MNT/Neovide.app" ] && cp -R "$MNT/Neovide.app" "$STAGE/bin/Neovide.app" && ok "Neovide ready"
    hdiutil detach "$MNT" -quiet 2>/dev/null || true
  else
    warn "Could not mount Neovide DMG; terminal fallback will be used."
  fi
else
  warn "Neovide download failed; terminal fallback will be used."
fi

step "Installing Minimal config"
REPO_DIR="$CACHE_DIR/minimal-repo"
if [ -d "$REPO_DIR/.git" ]; then git -C "$REPO_DIR" pull --quiet || true; else git clone --depth 1 https://github.com/utkarshIsAProgrammer/minimal.git "$REPO_DIR"; fi
cp -r "$REPO_DIR/config/." "$STAGE/config/"

step "Cloning plugins"
mkdir -p "$STAGE/site/pack/plugins/start" "$STAGE/site/pack/plugins/opt"
for p in "akinsho/bufferline.nvim" "nvim-tree/nvim-tree.lua" "nvim-tree/nvim-web-devicons"; do
  git clone --depth 1 "https://github.com/$p.git" "$STAGE/site/pack/plugins/start/${p##*/}" 2>/dev/null || true
done
for p in "L3MON4D3/LuaSnip" "rafamadriz/friendly-snippets" "hrsh7th/nvim-cmp" "hrsh7th/cmp-buffer" "saadparwaiz1/cmp_luasnip" "hrsh7th/cmp-nvim-lsp" "hrsh7th/cmp-nvim-lua" "hrsh7th/cmp-path" "windwp/nvim-autopairs" "mattn/emmet-vim" "stevearc/conform.nvim" "NvChad/nvim-colorizer.lua" "lukas-reineke/indent-blankline.nvim" "brenton-leighton/multiple-cursors.nvim" "neovim/nvim-lspconfig" "nvim-treesitter/nvim-treesitter" "lewis6991/gitsigns.nvim" "HiPhish/rainbow-delimiters.nvim"; do
  git clone --depth 1 "https://github.com/$p.git" "$STAGE/site/pack/plugins/opt/${p##*/}" 2>/dev/null || true
done

cat > "$STAGE/minimal" <<'LAUNCHER'
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_PATH="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
ROOT_DIR="$SCRIPT_DIR"
export NVIM_APPNAME=minimal
export MINIMAL_ROOT="$ROOT_DIR"
for cand in "$ROOT_DIR/bin/nvim-macos/share/nvim/runtime" "$ROOT_DIR/bin/nvim-macos/lib/nvim"; do
  if [ -d "$cand" ]; then export VIMRUNTIME="$cand"; break; fi
done
NVIM_BIN=""
for cand in "$ROOT_DIR/bin/nvim-macos/bin/nvim" "$ROOT_DIR/bin/nvim"; do
  if [ -x "$cand" ]; then NVIM_BIN="$cand"; break; fi
done
[ -z "$NVIM_BIN" ] && command -v nvim >/dev/null 2>&1 && NVIM_BIN="$(command -v nvim)"
if [ "${MINIMAL_TERMINAL:-0}" != "1" ] && [ -x "$ROOT_DIR/bin/Neovide.app/Contents/MacOS/neovide" ]; then
  ARGS=(); for a in "$@"; do [ "$a" != "--gui" ] && ARGS+=("$a"); done
  exec "$ROOT_DIR/bin/Neovide.app/Contents/MacOS/neovide" --neovim-bin "$NVIM_BIN" "${ARGS[@]}" -- -u "$ROOT_DIR/config/init.lua"
fi
[ -z "$NVIM_BIN" ] && { echo "[Minimal] Neovim not found." >&2; exit 1; }
exec "$NVIM_BIN" -u "$ROOT_DIR/config/init.lua" "$@"
LAUNCHER
chmod +x "$STAGE/minimal"

step "Installing"
rm -rf "$INSTALL_DIR"
mv "$STAGE" "$INSTALL_DIR"
ln -sf "$INSTALL_DIR/minimal" "$BIN_DIR/minimal"
ok "Launcher: $BIN_DIR/minimal"

echo ""
echo -e "${GREEN}${BOLD}  ✅ Installation complete!${RESET}"
echo ""
echo -e "  ${BOLD}Run:${RESET} ${CYAN}minimal${RESET}"
echo -e "  ${DIM}(GUI via Neovide, or terminal fallback)${RESET}"
echo -e "  ${DIM}Ensure ~/.local/bin is on your PATH.${RESET}"
echo ""
