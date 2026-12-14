#!/usr/bin/env bash
# ==============================================================================
# Minimal GUI — macOS One-Command Installer & Updater (bundled Neovim + Neovide)
# Usage: bash install-gui-macos.sh [--clean] [--update-deps]
#        curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui-macos.sh | bash
# ==============================================================================
set -euo pipefail

VERSION="1.0.0"
INSTALL_DIR="${MINIMAL_INSTALL_DIR:-$HOME/.local/share/minimal-gui}"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/Applications"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/minimal-gui-build"

CLEAN_INSTALL=false
UPDATE_DEPS="${MINIMAL_UPDATE_DEPS:-0}"
for arg in "$@"; do
  case "$arg" in
    --clean|-c) CLEAN_INSTALL=true ;;
    --update-deps|-u) UPDATE_DEPS=1 ;;
    --help|-h)
      echo "Minimal GUI macOS Installer & Updater"
      echo "Usage: install-gui-macos.sh [options]"
      echo ""
      echo "Options:"
      echo "  --clean, -c        Re-download binaries, repo, and plugins from scratch"
      echo "  --update-deps, -u  Re-download cached Neovim and Neovide binaries"
      echo "  --help, -h         Show this help message"
      exit 0
      ;;
  esac
done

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

if [ "$CLEAN_INSTALL" = true ]; then
  rm -rf "$CACHE_DIR"
fi
mkdir -p "$CACHE_DIR" "$BIN_DIR" "$APP_DIR"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
STAGE="$TMP/minimal-gui-$VERSION"
mkdir -p "$STAGE/bin" "$STAGE/config" "$STAGE/site/pack/plugins/start" "$STAGE/site/pack/plugins/opt"

step "Downloading Neovim (latest)"
NVIM_TAR="$CACHE_DIR/nvim-macos-${NVIM_ARCH}.tar.gz"
NVIM_URL="https://github.com/neovim/neovim/releases/latest/download/nvim-macos-${NVIM_ARCH}.tar.gz"
if [ "$UPDATE_DEPS" = "1" ] || [ ! -f "$NVIM_TAR" ]; then
  log "Fetching Neovim..."
  curl -fsSL --progress-bar "$NVIM_URL" -o "$NVIM_TAR.tmp" || { rm -f "$NVIM_TAR.tmp"; err "Failed to download Neovim"; exit 1; }
  mv "$NVIM_TAR.tmp" "$NVIM_TAR"
fi
log "Extracting..."
tar -xzf "$NVIM_TAR" -C "$STAGE/bin"
NVIM_DIR="$(find "$STAGE/bin" -maxdepth 1 -type d -name 'nvim-*' | head -1)"
[ -n "$NVIM_DIR" ] && mv "$NVIM_DIR" "$STAGE/bin/nvim-macos"
ok "Neovim ready"

step "Downloading Neovide (latest)"
NEOVIDE_DMG="$CACHE_DIR/neovide-macos-${ARCH}.dmg"
NEOVIDE_URL="https://github.com/neovide/neovide/releases/latest/download/Neovide-${NEOVIDE_ARCH}.dmg"
if [ "$UPDATE_DEPS" = "1" ] || [ ! -f "$NEOVIDE_DMG" ]; then
  log "Fetching Neovide..."
  if curl -fsSL --progress-bar "$NEOVIDE_URL" -o "$NEOVIDE_DMG.tmp" 2>/dev/null; then
    mv "$NEOVIDE_DMG.tmp" "$NEOVIDE_DMG"
  elif curl -fsSL --progress-bar "https://github.com/neovide/neovide/releases/latest/download/Neovide.dmg" -o "$NEOVIDE_DMG.tmp" 2>/dev/null; then
    mv "$NEOVIDE_DMG.tmp" "$NEOVIDE_DMG"
  else
    rm -f "$NEOVIDE_DMG.tmp"
  fi
fi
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
if [ -f "$(pwd)/config/init.lua" ] && [ -f "$(pwd)/packaging/install-gui-macos.sh" ]; then
  SRC_ROOT="$(pwd)"
  log "Using local repository ($SRC_ROOT)..."
else
  REPO_DIR="$CACHE_DIR/minimal-repo"
  if [ -d "$REPO_DIR/.git" ]; then
    git -C "$REPO_DIR" fetch --depth 1 origin main --quiet 2>/dev/null || true
    git -C "$REPO_DIR" reset --hard origin/main --quiet 2>/dev/null || true
  else
    rm -rf "$REPO_DIR"
    git clone --depth 1 https://github.com/utkarshIsAProgrammer/minimal.git "$REPO_DIR" --quiet
  fi
  SRC_ROOT="$REPO_DIR"
fi

cp -r "$SRC_ROOT/config/." "$STAGE/config/"
if [ -d "$SRC_ROOT/assets" ]; then
  mkdir -p "$STAGE/assets"
  cp -r "$SRC_ROOT/assets/." "$STAGE/assets/"
fi

step "Syncing plugins"
if [ "$CLEAN_INSTALL" = false ] && [ -d "$INSTALL_DIR/site/pack/plugins" ]; then
  cp -a "$INSTALL_DIR/site/pack/plugins/." "$STAGE/site/pack/plugins/" 2>/dev/null || true
fi

PLUGINS=(
  "akinsho/bufferline.nvim"
  "nvim-tree/nvim-tree.lua"
  "nvim-tree/nvim-web-devicons"
  "L3MON4D3/LuaSnip"
  "rafamadriz/friendly-snippets"
  "hrsh7th/nvim-cmp"
  "hrsh7th/cmp-buffer"
  "saadparwaiz1/cmp_luasnip"
  "hrsh7th/cmp-nvim-lsp"
  "hrsh7th/cmp-nvim-lua"
  "hrsh7th/cmp-path"
  "windwp/nvim-autopairs"
  "mattn/emmet-vim"
  "stevearc/conform.nvim"
  "norcalli/nvim-colorizer.lua"
  "ziontee113/color-picker.nvim"
  "lukas-reineke/indent-blankline.nvim"
  "brenton-leighton/multiple-cursors.nvim"
  "neovim/nvim-lspconfig"
  "nvim-treesitter/nvim-treesitter"
  "lewis6991/gitsigns.nvim"
  "HiPhish/rainbow-delimiters.nvim"
  "folke/lazydev.nvim"
  "mfussenegger/nvim-lint"
  "folke/ts-comments.nvim"
  "windwp/nvim-ts-autotag"
  "mfussenegger/nvim-dap"
  "rcarriga/nvim-dap-ui"
  "nvim-neotest/nvim-nio"
  "mfussenegger/nvim-jdtls"
)

for repo in "${PLUGINS[@]}"; do
  pname="${repo##*/}"
  if [ -d "$STAGE/site/pack/plugins/start/$pname" ] && [ ! -d "$STAGE/site/pack/plugins/opt/$pname" ]; then
    mv "$STAGE/site/pack/plugins/start/$pname" "$STAGE/site/pack/plugins/opt/$pname" 2>/dev/null || true
  fi
done

if [ -d "$STAGE/site/pack/plugins/opt/nvim-colorizer.lua/.git" ]; then
  origin_url="$(git -C "$STAGE/site/pack/plugins/opt/nvim-colorizer.lua" remote get-url origin 2>/dev/null || true)"
  if [[ "$origin_url" != *"norcalli/nvim-colorizer.lua"* ]]; then
    rm -rf "$STAGE/site/pack/plugins/opt/nvim-colorizer.lua"
  fi
fi

for repo in "${PLUGINS[@]}"; do
  pname="${repo##*/}"
  dest="$STAGE/site/pack/plugins/opt/$pname"
  (
    if [ -d "$dest/.git" ]; then
      git -C "$dest" pull --ff-only --quiet 2>/dev/null || true
    else
      rm -rf "$dest"
      git clone --depth 1 "https://github.com/$repo.git" "$dest" --quiet 2>/dev/null || true
    fi
  ) &
done
wait
ok "All ${#PLUGINS[@]} plugins ready"

cat > "$STAGE/minimal" <<'LAUNCHER'
#!/usr/bin/env bash
set -euo pipefail

resolve_path() {
  local target="$1"
  while [ -L "$target" ]; do
    local dir
    dir="$(cd "$(dirname "$target")" && pwd)"
    target="$(readlink "$target")"
    case "$target" in
      /*) ;;
      *) target="$dir/$target" ;;
    esac
  done
  printf '%s\n' "$target"
}

SCRIPT_PATH="$(resolve_path "${BASH_SOURCE[0]}")"
ROOT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"

export NVIM_APPNAME="minimal"
export MINIMAL_ROOT="$ROOT_DIR"

for cand in "$ROOT_DIR/bin/nvim-macos/share/nvim/runtime" "$ROOT_DIR/bin/nvim-macos/lib/nvim"; do
  if [ -d "$cand" ]; then export VIMRUNTIME="$cand"; break; fi
done

NVIM_BIN=""
for cand in "$ROOT_DIR/bin/nvim-macos/bin/nvim" "$ROOT_DIR/bin/nvim"; do
  if [ -x "$cand" ]; then NVIM_BIN="$cand"; break; fi
done
[ -z "$NVIM_BIN" ] && command -v nvim >/dev/null 2>&1 && NVIM_BIN="$(command -v nvim)"
[ -z "$NVIM_BIN" ] && { echo "[Minimal] Neovim not found." >&2; exit 1; }

if [ "${1:-}" = "--version" ] || [ "${1:-}" = "-v" ]; then
  echo "Minimal Code Editor (macOS GUI Bundle) - crafted by indiedev"
  "$NVIM_BIN" --version | head -n1
  exit 0
fi

DIFF_MODE=false
FORCE_TUI=false
ARGS=()
for a in "$@"; do
  case "$a" in
    --gui) ;;
    --tui|--cli) FORCE_TUI=true ;;
    --diff|-d) DIFF_MODE=true ;;
    *) ARGS+=("$a") ;;
  esac
done
set -- "${ARGS[@]}"

if [ -n "${NVIM:-}" ]; then
  if [ "$#" -eq 0 ]; then
    "$NVIM_BIN" --server "$NVIM" --remote-send "<Cmd>lua _G.focus_editor_from_terminal()<CR>" 2>/dev/null || true
    exit 0
  fi
  for target in "$@"; do
    if [ -n "$target" ]; then
      case "$target" in
        /*) abs_path="$target" ;;
        *) abs_path="$(cd "$(dirname "$target")" 2>/dev/null && pwd)/$(basename "$target")" ;;
      esac
      escaped_path="${abs_path//\\/\\\\}"
      escaped_path="${escaped_path//\'/\\\'}"
      "$NVIM_BIN" --server "$NVIM" --remote-send "<Cmd>lua _G.open_file_from_terminal('$escaped_path')<CR>" 2>/dev/null || true
    fi
  done
  exit 0
fi

NORM_ARGS=()
for a in "$@"; do
  if [[ "$a" == file://* ]]; then
    a="${a#file://localhost}"
    a="${a#file://}"
    a="$(printf '%b' "${a//%/\\x}")"
  fi
  if [ "$a" = "~" ]; then
    a="$HOME"
  elif [[ "$a" == "~/"* ]]; then
    a="$HOME/${a#\~/}"
  fi
  NORM_ARGS+=("$a")
done
if [ "${#NORM_ARGS[@]}" -eq 1 ]; then
  if [ -d "${NORM_ARGS[0]}" ]; then
    cd "${NORM_ARGS[0]}"
    set --
  else
    PARENT_DIR="$(dirname "${NORM_ARGS[0]}")"
    while [ -n "$PARENT_DIR" ] && [ "$PARENT_DIR" != "/" ] && [ ! -d "$PARENT_DIR" ]; do
      PARENT_DIR="$(dirname "$PARENT_DIR")"
    done
    [ -d "$PARENT_DIR" ] && cd "$PARENT_DIR"
    set -- "${NORM_ARGS[0]}"
  fi
elif [ "${#NORM_ARGS[@]}" -gt 0 ]; then
  set -- "${NORM_ARGS[@]}"
else
  set --
fi

NVIM_EXTRA_ARGS=()
if [ "$DIFF_MODE" = true ]; then
  NVIM_EXTRA_ARGS+=(-d)
fi

if [ "$FORCE_TUI" = false ] && [ "${MINIMAL_TERMINAL:-0}" != "1" ] && [ -x "$ROOT_DIR/bin/Neovide.app/Contents/MacOS/neovide" ]; then
  exec "$ROOT_DIR/bin/Neovide.app/Contents/MacOS/neovide" --neovim-bin "$NVIM_BIN" -- -u "$ROOT_DIR/config/init.lua" "${NVIM_EXTRA_ARGS[@]}" "$@"
fi

exec "$NVIM_BIN" -u "$ROOT_DIR/config/init.lua" "${NVIM_EXTRA_ARGS[@]}" "$@"
LAUNCHER
chmod +x "$STAGE/minimal"

step "Installing"
rm -rf "$INSTALL_DIR"
mv "$STAGE" "$INSTALL_DIR"

# Clear stale Lua bytecode cache
rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/minimal/luac"

ln -sf "$INSTALL_DIR/minimal" "$BIN_DIR/minimal"
ok "Launcher: $BIN_DIR/minimal"

# --- Create Minimal.app with the Minimal icon (macOS app identity) ---
step "Creating Minimal.app"
APP_BUNDLE="$APP_DIR/Minimal.app"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cat > "$APP_BUNDLE/Contents/MacOS/Minimal" <<APPLAUNCHER
#!/usr/bin/env bash
exec "$INSTALL_DIR/minimal" "\$@"
APPLAUNCHER
chmod +x "$APP_BUNDLE/Contents/MacOS/Minimal"
cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Minimal</string>
  <key>CFBundleDisplayName</key><string>Minimal</string>
  <key>CFBundleIdentifier</key><string>com.indiedev.minimal</string>
  <key>CFBundleVersion</key><string>1.0.0</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>Minimal</string>
  <key>CFBundleIconFile</key><string>minimal</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleDocumentTypes</key>
  <array><dict>
    <key>CFBundleTypeName</key><string>All Files</string>
    <key>CFBundleTypeRole</key><string>Editor</string>
    <key>LSHandlerRank</key><string>Default</string>
    <key>LSItemContentTypes</key><array><string>public.data</string></array>
  </dict></array>
</dict>
</plist>
PLIST
# Icon: prefer the shipped .icns. Fallback: build one from minimal.png
# with iconutil/sips (built into macOS), so the app can never silently
# lose its Minimal icon.
if [ -f "$INSTALL_DIR/assets/minimal.icns" ]; then
  cp -f "$INSTALL_DIR/assets/minimal.icns" "$APP_BUNDLE/Contents/Resources/minimal.icns"
  ok "App icon: $APP_BUNDLE/Contents/Resources/minimal.icns"
elif [ -f "$INSTALL_DIR/assets/minimal.png" ] && command -v iconutil >/dev/null 2>&1 && command -v sips >/dev/null 2>&1; then
  ICONSET="$TMP/minimal.iconset"; mkdir -p "$ICONSET"
  for sz in 16 32 64 128 256 512; do
    sips -z $sz $sz "$INSTALL_DIR/assets/minimal.png" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null 2>&1 || true
  done
  for sz in 32 64 128 256 512; do
    sips -z $sz $sz "$INSTALL_DIR/assets/minimal.png" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null 2>&1 || true
  done
  sips -z 512 512 "$INSTALL_DIR/assets/minimal.png" --out "$ICONSET/icon_512x512@2x.png" >/dev/null 2>&1 || true
  if iconutil -c icns "$ICONSET" -o "$APP_BUNDLE/Contents/Resources/minimal.icns" 2>/dev/null; then
    ok "App icon built from minimal.png"
  else
    warn "Could not build app icon with iconutil."
  fi
else
  warn "No app icon found (assets/minimal.icns or minimal.png). App will use a generic icon."
fi
touch "$APP_BUNDLE"
ok "App: $APP_BUNDLE"

echo ""
echo -e "${GREEN}${BOLD}  ✅ Installation complete!${RESET}"
echo ""
echo -e "  ${BOLD}Run:${RESET} ${CYAN}minimal${RESET} or open ${CYAN}~/Applications/Minimal.app${RESET}"
echo -e "  ${DIM}(GUI via Neovide, or terminal fallback)${RESET}"
echo -e "  ${DIM}Ensure ~/.local/bin is on your PATH.${RESET}"
echo ""
