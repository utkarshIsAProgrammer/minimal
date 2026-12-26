#!/usr/bin/env bash
# ==============================================================================
# MINIMAL GUI — One-Command Installer & Updater (bundled Neovim + Neovide)
# Usage: bash install-gui.sh [--clean] [--update-deps]
#        curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
# Supports: Linux x86_64 & aarch64 (glibc or musl). Auto-detects arch/libc.
# ==============================================================================
set -euo pipefail

VERSION="1.0.0"
INSTALL_DIR="${MINIMAL_INSTALL_DIR:-$HOME/.local/share/minimal-gui}"
BIN_DIR="$HOME/.local/bin"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
DESKTOP_DIR="$DATA_DIR/applications"
ICON_DIR="$DATA_DIR/icons"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/minimal-gui-build"

CLEAN_INSTALL=false
UPDATE_DEPS="${MINIMAL_UPDATE_DEPS:-0}"
for arg in "$@"; do
  case "$arg" in
    --clean|-c) CLEAN_INSTALL=true ;;
    --update-deps|-u) UPDATE_DEPS=1 ;;
    --uninstall)
      INSTALL_DIR="${MINIMAL_INSTALL_DIR:-$HOME/.local/share/minimal-gui}"
      if [ -f "$INSTALL_DIR/uninstall.sh" ]; then
        bash "$INSTALL_DIR/uninstall.sh"
      else
        rm -rf "$INSTALL_DIR"
        rm -f "$HOME/.local/bin/minimal"
        rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/applications/minimal.desktop"
        rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/minimal.svg"
        rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/minimal.png"
        echo "Minimal uninstalled."
      fi
      exit 0
      ;;
    --help|-h)
      echo "Minimal GUI Installer & Updater"
      echo "Usage: install-gui.sh [options]"
      echo ""
      echo "Options:"
      echo "  --clean, -c        Re-download binaries, config, and plugins from scratch"
      echo "  --update-deps, -u  Re-download cached Neovim and Neovide binaries"
      echo "  --uninstall        Remove Minimal and all its data"
      echo "  --help, -h         Show this help message"
      exit 0
      ;;
  esac
done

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
  aarch64|arm64) NVIM_ARCH="arm64"; NEOVIDE_ARCH="" ;;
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
for cmd in curl tar git; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    err "Missing required command: $cmd"; exit 1
  fi
done

if [ "$CLEAN_INSTALL" = true ]; then
  rm -rf "$CACHE_DIR"
fi
mkdir -p "$CACHE_DIR" "$BIN_DIR" "$DESKTOP_DIR" "$ICON_DIR"

# Clean old scattered state/cache locations from previous installs, but keep
# the shared plugin tree (~/.local/share/minimal/site) so updates are fast and
# do not re-download every plugin.
if [ -d "$HOME/.local/state/minimal" ]; then
  log "Cleaning old scattered state data..."
  rm -rf "$HOME/.local/state/minimal" "$HOME/.local/state/minimal-gui" 2>/dev/null || true
fi
if [ -d "$HOME/.local/share/nvim/minimal" ]; then
  log "Cleaning old scattered data..."
  rm -rf "$HOME/.local/share/nvim/minimal" 2>/dev/null || true
fi

step "Detecting platform"
log "Platform: $ARCH / $LIBC"
log "Install dir: $INSTALL_DIR"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/minimal-gui"
mkdir -p "$STAGE/bin" "$STAGE/config"

# --- Download Neovim (latest) ---
NVIM_TAR="$CACHE_DIR/nvim-linux-${NVIM_ARCH}${SUFFIX}.tar.gz"
NVIM_URL="https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${NVIM_ARCH}${SUFFIX}.tar.gz"
if [ "$UPDATE_DEPS" = "1" ] || [ ! -f "$NVIM_TAR" ]; then
  step "Downloading Neovim (latest)"
  log "Fetching Neovim ($LIBC)..."
  curl -fsSL "$NVIM_URL" -o "$NVIM_TAR.tmp" || { rm -f "$NVIM_TAR.tmp"; err "Failed to download Neovim"; exit 1; }
  mv "$NVIM_TAR.tmp" "$NVIM_TAR"
fi
log "Extracting Neovim..."
mkdir -p "$STAGE/bin/$LIBC"
tar -xzf "$NVIM_TAR" -C "$STAGE/bin/$LIBC" --strip-components=1
if [ -x "$STAGE/bin/$LIBC/bin/nvim" ]; then
  mv "$STAGE/bin/$LIBC/bin"/* "$STAGE/bin/$LIBC/" 2>/dev/null || true
  rmdir "$STAGE/bin/$LIBC/bin" 2>/dev/null || true
fi
if [ -x "$STAGE/bin/$LIBC/nvim" ]; then
  cp "$STAGE/bin/$LIBC/nvim" "$STAGE/bin/nvim"
fi

# --- Download Neovide (latest, x86_64 Linux) ---
if [ -n "$NEOVIDE_ARCH" ]; then
  NEOVIDE_TAR="$CACHE_DIR/neovide-linux-${NEOVIDE_ARCH}.tar.gz"
  NEOVIDE_URL="https://github.com/neovide/neovide/releases/latest/download/neovide-linux-${NEOVIDE_ARCH}.tar.gz"
  if [ "$UPDATE_DEPS" = "1" ] || [ ! -f "$NEOVIDE_TAR" ]; then
    step "Downloading Neovide (latest)"
    log "Fetching Neovide..."
    if curl -fsSL "$NEOVIDE_URL" -o "$NEOVIDE_TAR.tmp" 2>/dev/null; then
      mv "$NEOVIDE_TAR.tmp" "$NEOVIDE_TAR"
    else
      rm -f "$NEOVIDE_TAR.tmp"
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
      warn "Neovide binary not found in archive — terminal fallback will be used."
    fi
    rm -rf "$STAGE/bin/neovide-extract"
  fi
else
  log "Neovide Linux prebuilt is x86_64 only — using terminal mode on $ARCH."
fi

# --- Sync Minimal config & assets ---
step "Installing Minimal config"
SRC_ROOT=""
if [ -f "$(pwd)/config/init.lua" ] && [ -f "$(pwd)/packaging/install-gui.sh" ]; then
  SRC_ROOT="$(pwd)"
  log "Using local repository ($SRC_ROOT)..."
else
  log "Downloading latest Minimal config from GitHub (main)..."
  CONFIG_TAR="$WORK/minimal-main.tar.gz"
  curl -fsSL "https://github.com/utkarshIsAProgrammer/minimal/archive/refs/heads/main.tar.gz" -o "$CONFIG_TAR" \
    || { err "Failed to download Minimal source from GitHub"; exit 1; }
  mkdir -p "$STAGE/config-extract"
  tar -xzf "$CONFIG_TAR" -C "$STAGE/config-extract" --strip-components=1
  SRC_ROOT="$STAGE/config-extract"
fi

cp -r "$SRC_ROOT/config/." "$STAGE/config/"
if [ -d "$SRC_ROOT/assets" ]; then
  mkdir -p "$STAGE/assets"
  cp -r "$SRC_ROOT/assets/." "$STAGE/assets/"
fi
if [ -f "$SRC_ROOT/uninstall.sh" ]; then
  cp "$SRC_ROOT/uninstall.sh" "$STAGE/uninstall.sh"
  chmod +x "$STAGE/uninstall.sh"
fi
rm -rf "$STAGE/config-extract"

# --- Clone / update plugins into bundle (all lazy-loaded in opt/) ---
step "Syncing plugins"

# Use unified plugin tree at ~/.local/share/minimal/site
MAIN_MINIMAL_SITE="$HOME/.local/share/minimal/site"
mkdir -p "$MAIN_MINIMAL_SITE/pack/plugins/start" "$MAIN_MINIMAL_SITE/pack/plugins/opt"

# Migration references use the unified main minimal site.
SITE_DIR="$MAIN_MINIMAL_SITE"

OPT_PLUGINS_DIR="$MAIN_MINIMAL_SITE/pack/plugins/opt"

plugin_json="$STAGE/config/plugins.json"
PLUGINS=()
if command -v jq >/dev/null 2>&1 && [ -f "$plugin_json" ]; then
  mapfile -t PLUGINS < <(jq -r '.core_plugins[], .opt_plugins[]' "$plugin_json" 2>/dev/null)
else
  # Fallback if jq not available or JSON missing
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
fi

# Migrate any legacy start/ plugins directly into opt/
for repo in "${PLUGINS[@]}"; do
  pname="${repo##*/}"
  if [ -d "$SITE_DIR/pack/plugins/start/$pname" ] && [ ! -d "$OPT_PLUGINS_DIR/$pname" ]; then
    mv "$SITE_DIR/pack/plugins/start/$pname" "$OPT_PLUGINS_DIR/$pname" 2>/dev/null || true
  fi
done

# Replace legacy NvChad colorizer fork if present (config targets norcalli/nvim-colorizer.lua)
if [ -d "$OPT_PLUGINS_DIR/nvim-colorizer.lua/.git" ]; then
  origin_url="$(git -C "$OPT_PLUGINS_DIR/nvim-colorizer.lua" remote get-url origin 2>/dev/null || true)"
  if [[ "$origin_url" != *"norcalli/nvim-colorizer.lua"* ]]; then
    rm -rf "$OPT_PLUGINS_DIR/nvim-colorizer.lua"
  fi
fi

# Clone/update every plugin and REPORT failures instead of hiding them —
# a silent miss here means features (debug adapter, formatting) vanish later.
FAILED_PLUGINS=()
for repo in "${PLUGINS[@]}"; do
  pname="${repo##*/}"
  dest="$OPT_PLUGINS_DIR/$pname"
  (
    if [ -d "$dest/.git" ]; then
      git -C "$dest" pull --ff-only --quiet 2>/dev/null || exit 1
    else
      rm -rf "$dest"
      git clone --depth 1 "https://github.com/$repo.git" "$dest" --quiet 2>/dev/null || exit 1
    fi
  ) || FAILED_PLUGINS+=("$repo") &
done
wait
if [ "${#FAILED_PLUGINS[@]}" -gt 0 ]; then
  warn "Could not fetch ${#FAILED_PLUGINS[@]} plugin(s): ${FAILED_PLUGINS[*]}"
  warn "Affected features may be unavailable. Re-run the installer to retry."
else
  ok "All ${#PLUGINS[@]} plugins ready"
fi

# --- Create launcher ---
cat > "$STAGE/minimal" <<'LAUNCHER'
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
ROOT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"

export NVIM_APPNAME="minimal"
export MINIMAL_ROOT="$ROOT_DIR"
# Keep all app data inside the install dir so uninstall is clean and simple.
export XDG_DATA_HOME="$ROOT_DIR/xdg/data"
export XDG_STATE_HOME="$ROOT_DIR/xdg/state"
export XDG_CACHE_HOME="$ROOT_DIR/xdg/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME"
export PATH="$HOME/.local/bin:$HOME/go/bin:$PATH"

detect_libc() {
  if [ -f /lib/ld-musl-x86_64.so.1 ] || [ -f /lib/ld-musl-aarch64.so.1 ]; then echo musl; return; fi
  if command -v ldd >/dev/null 2>&1 && ldd --version 2>&1 | grep -qi musl; then echo musl; return; fi
  echo glibc
}
LIBC="$(detect_libc)"

# Set VIMRUNTIME so bundled nvim finds its runtime files and parsers
for cand in "$ROOT_DIR/bin/$LIBC/share/nvim/runtime" "$ROOT_DIR/bin/glibc/share/nvim/runtime"; do
  if [ -d "$cand" ]; then export VIMRUNTIME="$cand"; break; fi
done

# Find nvim binary
NVIM_BIN=""
for cand in "$ROOT_DIR/bin/$LIBC/nvim" "$ROOT_DIR/bin/glibc/nvim" "$ROOT_DIR/bin/nvim"; do
  if [ -x "$cand" ]; then NVIM_BIN="$cand"; break; fi
done
[ -z "$NVIM_BIN" ] && command -v nvim >/dev/null 2>&1 && NVIM_BIN="$(command -v nvim)"
[ -z "$NVIM_BIN" ] && { echo "Error: Neovim binary not found." >&2; exit 1; }

if [ "${1:-}" = "--version" ] || [ "${1:-}" = "-v" ]; then
  echo "Minimal Code Editor (GUI Bundle) - crafted by indiedev"
  "$NVIM_BIN" --version | head -n1
  exit 0
fi

if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ]; then
  echo "Minimal Code Editor - The Fluent, Modeless Code Editor"
  echo ""
  echo "Usage:"
  echo "  minimal                     Launch editor (Homescreen / Current folder)"
  echo "  minimal <file>              Open or create file"
  echo "  minimal <directory>         Open directory in editor"
  echo "  minimal --diff <f1> <f2>    Compare two files side-by-side"
  echo "  minimal --gui [args...]     Launch in Neovide GUI mode (default when available)"
  echo "  minimal --tui [args...]     Launch inside terminal"
  echo "  minimal --version           Show version information"
  echo "  minimal --help              Show this help message"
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

# Forward file opens if called inside Minimal's integrated terminal drawer
if [ -n "${NVIM:-}" ]; then
  if [ "$#" -eq 0 ]; then
    "$NVIM_BIN" --server "$NVIM" --remote-send "<Cmd>lua _G.focus_editor_from_terminal()<CR>" 2>/dev/null || true
    exit 0
  fi
  for target in "$@"; do
    if [ -n "$target" ]; then
      if [[ "$target" = /* ]]; then
        abs_path="$target"
      else
        abs_path="$(realpath -m "$target" 2>/dev/null || readlink -m "$target" 2>/dev/null || echo "$PWD/$target")"
      fi
      escaped_path="${abs_path//\\/\\\\}"
      escaped_path="${escaped_path//\'/\\\'}"
      "$NVIM_BIN" --server "$NVIM" --remote-send "<Cmd>lua _G.open_file_from_terminal('$escaped_path')<CR>" 2>/dev/null || true
    fi
  done
  exit 0
fi

# Single file/folder normalization: handle file:// URIs / ~ and cd cleanly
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

has_gl() {
  if ldconfig -p 2>/dev/null | grep -qiE 'libGL|libEGL|libvulkan'; then return 0; fi
  compgen -G '/usr/lib/libGL.so*' >/dev/null && return 0
  compgen -G '/usr/lib/*/libGL.so*' >/dev/null && return 0
  compgen -G '/usr/lib64/libGL.so*' >/dev/null && return 0
  return 1
}

# Try Neovide (GUI) first unless --tui or MINIMAL_TERMINAL=1
if [ "$FORCE_TUI" = false ] && [ "${MINIMAL_TERMINAL:-0}" != "1" ] && [ -x "$ROOT_DIR/bin/neovide" ] && has_gl; then
  export NEOVIDE_APP_ID="minimal"
  export NEOVIDE_WM_CLASS="minimal"
  export NEOVIDE_WM_CLASS_INSTANCE="minimal"
  NEOVIDE_ARGS=(--wayland-app-id minimal --x11-wm-class minimal --x11-wm-class-instance minimal)
  ICON_PATH="$ROOT_DIR/assets/minimal.png"
  [ -f "$ICON_PATH" ] || ICON_PATH="${XDG_DATA_HOME:-$HOME/.local/share}/icons/minimal.png"
  if [ -f "$ICON_PATH" ]; then
    NEOVIDE_ARGS+=(--icon "$ICON_PATH")
  fi
  exec "$ROOT_DIR/bin/neovide" "${NEOVIDE_ARGS[@]}" --neovim-bin "$NVIM_BIN" -- -u "$ROOT_DIR/config/init.lua" "${NVIM_EXTRA_ARGS[@]}" "$@"
fi

# Fallback to terminal (spawn terminal window if launched without a TTY)
if [ ! -t 0 ] && [ ! -t 1 ]; then
  TERM_CMD=""
  for t in x-terminal-emulator kitty alacritty wezterm gnome-terminal konsole xfce4-terminal foot xterm; do
    if command -v "$t" >/dev/null 2>&1; then TERM_CMD="$t"; break; fi
  done
  if [ -n "$TERM_CMD" ]; then
    case "$TERM_CMD" in
      gnome-terminal) exec gnome-terminal -- "$ROOT_DIR/minimal" --tui "${NVIM_EXTRA_ARGS[@]}" "$@" ;;
      konsole) exec konsole -e "$ROOT_DIR/minimal" --tui "${NVIM_EXTRA_ARGS[@]}" "$@" ;;
      wezterm) exec wezterm start -- "$ROOT_DIR/minimal" --tui "${NVIM_EXTRA_ARGS[@]}" "$@" ;;
      foot) exec foot "$ROOT_DIR/minimal" --tui "${NVIM_EXTRA_ARGS[@]}" "$@" ;;
      *) exec "$TERM_CMD" -e "$ROOT_DIR/minimal" --tui "${NVIM_EXTRA_ARGS[@]}" "$@" ;;
    esac
  fi
fi

exec "$NVIM_BIN" -u "$ROOT_DIR/config/init.lua" "${NVIM_EXTRA_ARGS[@]}" "$@"
LAUNCHER
chmod +x "$STAGE/minimal"

# --- Install ---
step "Installing"
# Keep user data (settings, fonts, sessions) from a previous install so an
# update never wipes the user's configuration.
SAVED_XDG=""
if [ -d "$INSTALL_DIR/xdg" ]; then
  SAVED_XDG="$WORK/saved-xdg"
  mkdir -p "$SAVED_XDG"
  cp -a "$INSTALL_DIR/xdg/." "$SAVED_XDG/" 2>/dev/null || true
fi
rm -rf "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR"
cp -a "$STAGE/." "$INSTALL_DIR/"
if [ -n "$SAVED_XDG" ] && [ -d "$SAVED_XDG" ]; then
  mkdir -p "$INSTALL_DIR/xdg"
  cp -a "$SAVED_XDG/." "$INSTALL_DIR/xdg/" 2>/dev/null || true
fi
mkdir -p "$INSTALL_DIR/xdg/data" "$INSTALL_DIR/xdg/state" "$INSTALL_DIR/xdg/cache"

# Symlink GUI site to the unified main minimal site (single plugin tree)
GUI_SITE="$INSTALL_DIR/site"
if [ -L "$GUI_SITE" ] || [ -d "$GUI_SITE" ]; then
  rm -rf "$GUI_SITE"
fi
ln -s "$MAIN_MINIMAL_SITE" "$GUI_SITE"

# Clear stale Lua bytecode cache so updated config modules take effect immediately
rm -rf "$INSTALL_DIR/xdg/cache/nvim/luac"

# Compile spell dictionary and pre-warm bytecode cache
if [ -x "$INSTALL_DIR/bin/nvim" ]; then
  VIMRT=""
  for cand in "$INSTALL_DIR/bin/$LIBC/share/nvim/runtime" "$INSTALL_DIR/bin/glibc/share/nvim/runtime"; do
    [ -d "$cand" ] && { VIMRT="$cand"; break; }
  done
  if [ -f "$INSTALL_DIR/config/spell/en.utf-8.add" ] && [ ! -f "$INSTALL_DIR/config/spell/en.utf-8.add.spl" ]; then
    NVIM_APPNAME=minimal MINIMAL_ROOT="$INSTALL_DIR" VIMRUNTIME="$VIMRT" \
      XDG_CACHE_HOME="$INSTALL_DIR/xdg/cache" XDG_DATA_HOME="$INSTALL_DIR/xdg/data" XDG_STATE_HOME="$INSTALL_DIR/xdg/state" \
      "$INSTALL_DIR/bin/nvim" --headless -u "$INSTALL_DIR/config/init.lua" \
      -c "silent! mkspell! $INSTALL_DIR/config/spell/en.utf-8.add" -c "qall!" 2>/dev/null || true
  fi
  NVIM_APPNAME=minimal MINIMAL_ROOT="$INSTALL_DIR" VIMRUNTIME="$VIMRT" \
    XDG_CACHE_HOME="$INSTALL_DIR/xdg/cache" XDG_DATA_HOME="$INSTALL_DIR/xdg/data" XDG_STATE_HOME="$INSTALL_DIR/xdg/state" \
    "$INSTALL_DIR/bin/nvim" --headless -u "$INSTALL_DIR/config/init.lua" -c "qall!" 2>/dev/null || true
fi

# Symlink launcher
ln -sf "$INSTALL_DIR/minimal" "$BIN_DIR/minimal"
ok "Launcher: $BIN_DIR/minimal"

# Desktop entry & icons
if [ -f "$INSTALL_DIR/assets/minimal.svg" ]; then
  mkdir -p "$ICON_DIR/hicolor/scalable/apps"
  cp -f "$INSTALL_DIR/assets/minimal.svg" "$ICON_DIR/minimal.svg"
  cp -f "$INSTALL_DIR/assets/minimal.svg" "$ICON_DIR/hicolor/scalable/apps/minimal.svg"
fi
if [ -f "$INSTALL_DIR/assets/minimal.png" ]; then
  mkdir -p "$ICON_DIR/hicolor/512x512/apps"
  cp -f "$INSTALL_DIR/assets/minimal.png" "$ICON_DIR/minimal.png"
  cp -f "$INSTALL_DIR/assets/minimal.png" "$ICON_DIR/hicolor/512x512/apps/minimal.png"
fi

cat > "$DESKTOP_DIR/minimal.desktop" <<EOF
[Desktop Entry]
Version=1.0
Name=Minimal
Comment=The Fluent, Modeless Code Editor for Linux
GenericName=Code Editor
Exec=$INSTALL_DIR/minimal --gui %F
Icon=minimal
Type=Application
Categories=Development;TextEditor;IDE;
MimeType=text/plain;text/x-python;text/x-c;text/x-c++;text/x-go;text/x-rust;text/javascript;text/x-typescript;application/json;text/markdown;text/x-shellscript;
Keywords=editor;code;text;terminal;ide;neovim;neovide;modeless;minimal;
Terminal=false
StartupNotify=true
StartupWMClass=minimal
EOF
chmod +x "$DESKTOP_DIR/minimal.desktop"
ok "Desktop entry created"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$DESKTOP_DIR" 2>/dev/null || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t "$ICON_DIR/hicolor" 2>/dev/null || true
  gtk-update-icon-cache -f -t "$ICON_DIR" 2>/dev/null || true
fi

# --- Create uninstall script ---
cat > "$INSTALL_DIR/uninstall.sh" <<'UNINSTALL'
#!/usr/bin/env bash
set -euo pipefail
INSTALL_DIR="$(cd "$(dirname "$0")" && pwd)"
echo "Uninstalling Minimal from $INSTALL_DIR"
# Remove launcher symlink
rm -f "$HOME/.local/bin/minimal"
# Remove desktop entry and icons
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/applications/minimal.desktop"
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/minimal.svg"
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/minimal.png"
rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps/minimal.svg"
rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/512x512/apps/minimal.png"
# Remove the entire install directory (includes all app xdg data/state/cache).
# Never touch the user's own ~/.cache/nvim used by regular Neovim.
rm -rf "$INSTALL_DIR"
echo "Minimal uninstalled. All app data removed."
UNINSTALL
chmod +x "$INSTALL_DIR/uninstall.sh"
ok "Uninstall script: $INSTALL_DIR/uninstall.sh"

echo ""
echo -e "${GREEN}${BOLD}  ✅ Installation complete!${RESET}"
echo ""
echo -e "  ${BOLD}Run:${RESET} ${CYAN}minimal${RESET}"
echo -e "  ${DIM}(GUI mode if GL libs present, else terminal fallback)${RESET}"
if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
  echo -e "  ${YELLOW}Notice:${RESET} Add ${BOLD}$BIN_DIR${RESET} to your PATH to run ${CYAN}minimal${RESET} directly."
fi
echo ""
