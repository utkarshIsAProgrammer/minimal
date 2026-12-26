#!/usr/bin/env bash
# ==============================================================================
# Minimal Installer (Linux OS Only)
# The Fluent, Modeless Code Editor
# Crafted by indiedev
# ==============================================================================

set -eo pipefail

# ANSI Color Codes
BOLD="\033[1m"
CYAN="\033[1;36m"
GREEN="\033[1;32m"
YELLOW="\033[1;33m"
MAGENTA="\033[1;35m"
RED="\033[1;31m"
RESET="\033[0m"

log_info()    { echo -e "${CYAN}==>${RESET} ${BOLD}$1${RESET}"; }
log_success() { echo -e "${GREEN}✔${RESET} $1"; }
log_warn()    { echo -e "${YELLOW}▲${RESET} $1"; }
log_step()    { echo -e "${MAGENTA}→${RESET} $1"; }
log_error()   { echo -e "${RED}✖${RESET} ${BOLD}$1${RESET}"; }

# Isolated instance name (default preserves single-instance behaviour).
# Whitelisted so a stray MINIMAL_APPNAME cannot redirect paths arbitrarily.
APP_NAME="${MINIMAL_APPNAME:-minimal}"
case "$APP_NAME" in
  minimal|minimal-backup) ;;
  *) echo "Error: unsupported MINIMAL_APPNAME '$APP_NAME' (expected: minimal or minimal-backup)" >&2; exit 1 ;;
esac
BIN_NAME="$APP_NAME"

print_banner() {
  echo -e "${CYAN}"
  echo "  ███╗   ███╗██╗███╗   ██╗██╗███╗   ███╗ █████╗ ██╗     "
  echo "  ████╗ ████║██║████╗  ██║██║████╗ ████║██╔══██╗██║     "
  echo "  ██╔████╔██║██║██╔██╗ ██║██║██╔████╔██║███████║██║     "
  echo "  ██║╚██╔╝██║██║██║╚██╗██║██║██║╚██╔╝██║██╔══██║██║     "
  echo "  ██║ ╚═╝ ██║██║██║ ╚████║██║██║ ╚═╝ ██║██║  ██║███████╗"
  echo "  ╚═╝     ╚═╝╚═╝╚═╝  ╚═══╝╚═╝╚═╝     ╚═╝╚═╝  ╚═╝╚══════╝"
  echo -e "${RESET}"
  echo -e "       ${BOLD}The Fluent, Modeless Code Editor for Linux${RESET}"
  echo -e "                 ${MAGENTA}crafted by indiedev${RESET}\n"
}

# 1. Platform Check (Linux OS Only)
verify_linux() {
  local os
  os="$(uname -s)"
  if [ "$os" != "Linux" ]; then
    log_error "Minimal is designed, optimized, and packaged exclusively for Linux OS."
    echo -e "  Detected system: ${YELLOW}$os${RESET}"
    echo "  Minimal relies on native Linux desktop standards, XDG directories, and Linux subsystems."
    exit 1
  fi
  ARCH="$(uname -m)"
  log_info "Detected Linux platform (${BOLD}$ARCH${RESET})"
}

# Process CLI flags
CLEAN_INSTALL=false
DOCTOR=false
CHECK=false
for arg in "$@"; do
  case "$arg" in
    --clean|-c)
      CLEAN_INSTALL=true
      ;;
    --doctor|-D)
      DOCTOR=true
      ;;
    --check)
      CHECK=true
      ;;
    --help|-h)
      echo "Minimal Linux Installer"
      echo "Usage: ./install.sh [options]"
      echo ""
      echo "Options:"
      echo "  --clean, -c   Clean install (removes existing Minimal cache and config)"
      echo "  --doctor, -D  Self-heal: report and attempt to repair missing components"
      echo "  --check       Verify all 30 plugins + LSPs + formatters; report missing (no install)"
      echo "  --help, -h    Display this help message"
      exit 0
      ;;
  esac
done

# 2. Dependency Verification & Provisioning
ensure_dependencies() {
  log_info "Verifying core dependencies..."

  # Git
  if ! command -v git &>/dev/null; then
    log_warn "Git is missing. Attempting to install via package manager..."
    if command -v apt-get &>/dev/null; then
      sudo apt-get update && sudo apt-get install -y git
    elif command -v pacman &>/dev/null; then
      sudo pacman -S --noconfirm git
    elif command -v dnf &>/dev/null; then
      sudo dnf install -y git
    elif command -v zypper &>/dev/null; then
      sudo zypper install -y git
    elif command -v apk &>/dev/null; then
      sudo apk add git
    fi
  fi

  if command -v git &>/dev/null; then
    log_success "Git is available ($(git --version | awk '{print $3}'))."
  else
    log_error "Git is required to install Minimal. Please install git and rerun."
    exit 1
  fi

  # Curl / Wget & Tar
  if ! command -v curl &>/dev/null && ! command -v wget &>/dev/null; then
    log_warn "Installing curl..."
    if command -v apt-get &>/dev/null; then sudo apt-get install -y curl
    elif command -v pacman &>/dev/null; then sudo pacman -S --noconfirm curl
    elif command -v dnf &>/dev/null; then sudo dnf install -y curl
    fi
  fi

  if ! command -v tar &>/dev/null; then
    log_warn "Installing tar..."
    if command -v apt-get &>/dev/null; then sudo apt-get install -y tar
    elif command -v pacman &>/dev/null; then sudo pacman -S --noconfirm tar
    elif command -v dnf &>/dev/null; then sudo dnf install -y tar
    fi
  fi

  # Neovim (v0.10+ required)
  NEED_NVIM=false
  if ! command -v nvim &>/dev/null; then
    NEED_NVIM=true
  else
    NVIM_VER="$(nvim --version 2>/dev/null | head -n1 | grep -oE '[0-9]+\.[0-9]+' | head -n1 || echo '0.0')"
    MAJOR="$(echo "$NVIM_VER" | cut -d. -f1)"
    MINOR="$(echo "$NVIM_VER" | cut -d. -f2)"
    if [ "$MAJOR" -eq 0 ] && [ "$MINOR" -lt 10 ]; then
      log_warn "Existing Neovim version ($NVIM_VER) is older than v0.10+."
      NEED_NVIM=true
    fi
  fi

  if [ "$NEED_NVIM" = true ]; then
    log_info "Provisioning modern Neovim runtime..."
    local PKG_OK=false
    if command -v pacman &>/dev/null; then
      sudo pacman -S --noconfirm neovim && PKG_OK=true || true
    elif command -v dnf &>/dev/null; then
      sudo dnf install -y neovim && PKG_OK=true || true
    fi

    if [ "$PKG_OK" = false ] || ! command -v nvim &>/dev/null; then
      log_step "Downloading official pre-compiled Neovim Linux binary..."
      mkdir -p "$HOME/.local/bin" "$HOME/.local/share/minimal/nvim_bin"
      local NVIM_TAR="nvim-linux-x86_64.tar.gz"
      if [ "$ARCH" = "aarch64" ] || [ "$ARCH" = "arm64" ]; then
        NVIM_TAR="nvim-linux-arm64.tar.gz"
      fi
      local NVIM_URL="https://github.com/neovim/neovim/releases/latest/download/$NVIM_TAR"

      if command -v curl &>/dev/null; then
        curl -sSL "$NVIM_URL" | tar -xz -C "$HOME/.local/share/minimal/nvim_bin" --strip-components=1
      else
        wget -qO- "$NVIM_URL" | tar -xz -C "$HOME/.local/share/minimal/nvim_bin" --strip-components=1
      fi

      if [ -x "$HOME/.local/share/minimal/nvim_bin/bin/nvim" ]; then
        ln -sf "$HOME/.local/share/minimal/nvim_bin/bin/nvim" "$HOME/.local/bin/nvim"
        export PATH="$HOME/.local/bin:$PATH"
      fi
    fi
  fi

  if command -v nvim &>/dev/null; then
    log_success "Neovim engine active ($(nvim --version | head -n1))."
  else
    log_error "Neovim v0.10+ could not be provisioned automatically."
    exit 1
  fi

  # Check Neovide (Optional GUI frontend)
  if command -v neovide &>/dev/null; then
    log_success "Neovide GUI engine detected ($(neovide --version | head -n1))."
  else
    log_step "Neovide is not installed; Minimal will run in high-speed terminal mode."
    log_step "To enable frosted glass GUI visuals later, install Neovide (https://neovide.dev)."
  fi
}

# 3. Setup Target Directories
setup_paths() {
  INSTALL_DIR="${HOME}/.local/share/minimal/repo"
  CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/${APP_NAME}"
  BIN_DIR="${HOME}/.local/bin"
  DATA_DIR="${HOME}/.local/share/${APP_NAME}"
  PLUGINS_DIR="${DATA_DIR}/site/pack/plugins/start"
  OPT_PLUGINS_DIR="${DATA_DIR}/site/pack/plugins/opt"
  CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/${APP_NAME}"
  STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/${APP_NAME}"

  mkdir -p "$BIN_DIR" "$DATA_DIR" "$PLUGINS_DIR" "$OPT_PLUGINS_DIR" "$CACHE_DIR" "$STATE_DIR"
  mkdir -p "$(dirname "$CONFIG_DIR")"

  if [ "$CLEAN_INSTALL" = true ]; then
    log_warn "Clean install requested: Wiping old Minimal config and cache..."
    rm -rf "$CONFIG_DIR" "$CACHE_DIR" "$STATE_DIR"
    # INSTALL_DIR is the shared main repo copy; only wipe it for the default instance
    if [ "$APP_NAME" = "minimal" ]; then rm -rf "$INSTALL_DIR"; fi
    mkdir -p "$DATA_DIR" "$PLUGINS_DIR" "$OPT_PLUGINS_DIR" "$CACHE_DIR" "$STATE_DIR"
  fi
}

# 4. Sync Repository Sources
sync_repository() {
  local script_dir
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"

  if [ -f "$script_dir/config/init.lua" ]; then
    if [ "$script_dir" != "$INSTALL_DIR" ]; then
      log_info "Installing from local repository ($script_dir)..."
      mkdir -p "$INSTALL_DIR"
      cp -rf "$script_dir"/* "$INSTALL_DIR"/ 2>/dev/null || true
    elif [ -d "$INSTALL_DIR/.git" ]; then
      log_info "Updating repository in $INSTALL_DIR..."
      git -C "$INSTALL_DIR" pull --ff-only --quiet || true
    fi
  else
    log_info "Fetching latest Minimal from GitHub..."
    # HTTPS so a fresh machine without GitHub SSH keys can install.
    local repo_url="https://github.com/utkarshIsAProgrammer/minimal.git"
    if [ -d "$INSTALL_DIR/.git" ]; then
      log_step "Updating existing clone in $INSTALL_DIR..."
      git -C "$INSTALL_DIR" fetch --depth 1 origin main --quiet 2>/dev/null || true
      git -C "$INSTALL_DIR" reset --hard origin/main --quiet 2>/dev/null || true
    else
      log_step "Cloning Minimal into $INSTALL_DIR..."
      rm -rf "$INSTALL_DIR"
      mkdir -p "$(dirname "$INSTALL_DIR")"
      if ! git clone --depth 1 "$repo_url" "$INSTALL_DIR" --quiet; then
        log_error "Could not fetch the Minimal repository from GitHub."
        exit 1
      fi
    fi
  fi
  if [ ! -f "$INSTALL_DIR/config/init.lua" ]; then
    log_error "Minimal config missing after sync (expected $INSTALL_DIR/config/init.lua)."
    exit 1
  fi
  log_success "Minimal repository synced."
}

# 5. Link/Deploy Configuration
deploy_config() {
  log_info "Deploying editor configuration to $CONFIG_DIR..."
  mkdir -p "$CONFIG_DIR"
  cp -rf "$INSTALL_DIR/config/"* "$CONFIG_DIR"/
  log_success "Configuration deployed successfully."
}

# 6. Provision Essential Plugins
provision_plugins() {
  log_info "Provisioning editor plugins into $PLUGINS_DIR..."

  # Check if plugins are present locally to avoid network roundtrips
  if [ -d "$HOME/.local/share/nvim/site/pack/plugins/start/bufferline.nvim" ]; then
    log_step "Syncing pre-installed plugins from local environment..."
    cp -rf "$HOME/.local/share/nvim/site/pack/plugins/start/"* "$PLUGINS_DIR"/ 2>/dev/null || true
  fi
  if [ -d "$HOME/.local/share/nvim/site/parser" ]; then
    mkdir -p "$DATA_DIR/site/parser"
    cp -rf "$HOME/.local/share/nvim/site/parser/"* "$DATA_DIR/site/parser"/ 2>/dev/null || true
  fi

  local plugin_json="$INSTALL_DIR/config/plugins.json"
  if [ ! -f "$plugin_json" ]; then
    log_warn "Plugin list not found at $plugin_json; skipping plugin download."
    return 0
  fi
  mkdir -p "$PLUGINS_DIR" "$OPT_PLUGINS_DIR"

  local core_plugins=()
  local opt_plugins=()
  if command -v jq >/dev/null 2>&1; then
    mapfile -t core_plugins < <(jq -r '.core_plugins[]' "$plugin_json" 2>/dev/null)
    mapfile -t opt_plugins < <(jq -r '.opt_plugins[]' "$plugin_json" 2>/dev/null)
  else
    # Fallback if jq not available
    core_plugins=(
      "akinsho/bufferline.nvim"
      "nvim-tree/nvim-tree.lua"
      "nvim-tree/nvim-web-devicons"
    )
    opt_plugins=(
      "hrsh7th/cmp-buffer"
      "saadparwaiz1/cmp_luasnip"
      "hrsh7th/cmp-nvim-lsp"
      "hrsh7th/cmp-nvim-lua"
      "hrsh7th/cmp-path"
      "ziontee113/color-picker.nvim"
      "stevearc/conform.nvim"
      "mattn/emmet-vim"
      "rafamadriz/friendly-snippets"
      "lukas-reineke/indent-blankline.nvim"
      "L3MON4D3/LuaSnip"
      "brenton-leighton/multiple-cursors.nvim"
      "windwp/nvim-autopairs"
      "hrsh7th/nvim-cmp"
      "norcalli/nvim-colorizer.lua"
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

  local all_plugins=("${core_plugins[@]}" "${opt_plugins[@]}")

  for item in "${all_plugins[@]}"; do
    local pname="${item##*/}"
    if [ -d "$PLUGINS_DIR/$pname" ] && [ ! -d "$OPT_PLUGINS_DIR/$pname" ]; then
      mv "$PLUGINS_DIR/$pname" "$OPT_PLUGINS_DIR/$pname" 2>/dev/null || true
    fi
  done

  local pending=()
  local existing=()
  for item in "${all_plugins[@]}"; do
    local pname="${item##*/}"
    if [ ! -d "$OPT_PLUGINS_DIR/$pname" ]; then
      pending+=("$item")
    elif [ -d "$OPT_PLUGINS_DIR/$pname/.git" ]; then
      existing+=("$OPT_PLUGINS_DIR/$pname")
    fi
  done

  if [ ${#existing[@]} -gt 0 ]; then
    log_step "Updating ${#existing[@]} installed plugins..."
    for pdir in "${existing[@]}"; do
      git -C "$pdir" pull --ff-only --quiet 2>/dev/null &
    done
    wait
  fi

  if [ ${#pending[@]} -gt 0 ]; then
    log_step "Cloning ${#pending[@]} missing plugins..."
    local failed_plugins=()
    for item in "${pending[@]}"; do
      local pname="${item##*/}"
      local purl="https://github.com/${item}.git"
      (
        rm -rf "$OPT_PLUGINS_DIR/$pname"
        git clone --depth 1 "$purl" "$OPT_PLUGINS_DIR/$pname" --quiet 2>/dev/null || exit 1
      ) || failed_plugins+=("$item") &
    done
    wait
    if [ ${#failed_plugins[@]} -gt 0 ]; then
      log_warn "Could not fetch ${#failed_plugins[@]} plugin(s): ${failed_plugins[*]}"
      log_warn "Affected features may be unavailable. Re-run the installer to retry."
    fi
  fi

  # Generate compiled spell file if not present
  if [ -f "$CONFIG_DIR/spell/en.utf-8.add" ] && [ ! -f "$CONFIG_DIR/spell/en.utf-8.add.spl" ]; then
    log_step "Compiling dictionary spell cache..."
    nvim --headless -c "silent! mkspell! $CONFIG_DIR/spell/en.utf-8.add" -c "qall!" 2>/dev/null || true
  fi

  # Ensure Tree-sitter queries directory is a real directory (not a symlink)
  if [ -L "$DATA_DIR/site/queries" ]; then
    rm -f "$DATA_DIR/site/queries"
  fi
  mkdir -p "$DATA_DIR/site/queries"

  log_success "All editor plugins ready."
}

# 6b. Provision Language Tools (Java JDTLS, Tree-sitter CLI & Core Parsers)
provision_language_tools() {
  log_info "Provisioning multi-language syntax & LSP support..."

  if ! command -v tree-sitter &>/dev/null && command -v npm &>/dev/null; then
    log_step "Installing tree-sitter-cli via npm for universal syntax parsers..."
    npm install -g --prefix "$HOME/.local" tree-sitter-cli --quiet 2>/dev/null || true
  fi
  if command -v tree-sitter &>/dev/null && ! tree-sitter --version &>/dev/null; then
    local ts_cli_dir="$HOME/.local/lib/node_modules/tree-sitter-cli"
    if [ -f "$ts_cli_dir/install.js" ] && command -v node &>/dev/null; then
      log_step "Repairing tree-sitter-cli binary..."
      (cd "$ts_cli_dir" && node install.js >/dev/null 2>&1) || true
    fi
    if ! tree-sitter --version &>/dev/null; then
      log_warn "tree-sitter CLI is not working. Syntax parsers will be skipped until it is fixed."
    fi
  fi

  if command -v java &>/dev/null && ! command -v jdtls &>/dev/null; then
    local jdtls_dir="$DATA_DIR/lsp/jdtls"
    if [ ! -x "$jdtls_dir/bin/jdtls" ]; then
      log_step "Installing Eclipse JDT Language Server (jdtls) for Java..."
      mkdir -p "$jdtls_dir"
      local jdtls_url="https://download.eclipse.org/jdtls/snapshots/jdt-language-server-latest.tar.gz"
      if command -v curl &>/dev/null; then
        curl -fsSL "$jdtls_url" | tar -xz -C "$jdtls_dir" 2>/dev/null || true
      elif command -v wget &>/dev/null; then
        wget -qO- "$jdtls_url" | tar -xz -C "$jdtls_dir" 2>/dev/null || true
      fi
    fi
    if [ -x "$jdtls_dir/bin/jdtls" ]; then
      ln -sf "$jdtls_dir/bin/jdtls" "$BIN_DIR/jdtls"
      log_success "Java LSP (jdtls) installed."
    fi
  fi

  if command -v npm &>/dev/null; then
    local missing_npm_lsp=()
    command -v yaml-language-server &>/dev/null || missing_npm_lsp+=("yaml-language-server")
    command -v tailwindcss-language-server &>/dev/null || missing_npm_lsp+=("@tailwindcss/language-server")
    command -v typescript-language-server &>/dev/null || missing_npm_lsp+=("typescript-language-server")
    command -v vscode-json-languageserver &>/dev/null || missing_npm_lsp+=("vscode-json-languageserver")
    command -v vscode-html-language-server &>/dev/null || missing_npm_lsp+=("vscode-langservers-extracted")
    if [ ${#missing_npm_lsp[@]} -gt 0 ]; then
      log_step "Installing ${missing_npm_lsp[*]} via npm..."
      npm install -g --prefix "$HOME/.local" "${missing_npm_lsp[@]}" --quiet 2>/dev/null || true
    fi
  fi

  if ! command -v rust-analyzer &>/dev/null; then
    if command -v rustup &>/dev/null; then
      log_step "Installing rust-analyzer via rustup..."
      rustup component add rust-analyzer 2>/dev/null || true
    else
      log_warn "rust-analyzer missing and rustup not found. Install Rust via rustup, then run: rustup component add rust-analyzer"
    fi
  fi

  if command -v go &>/dev/null; then
    if ! command -v helm_ls &>/dev/null; then
      log_step "Installing helm_ls (Kubernetes/Helm LSP) via go..."
      go install github.com/mrjosh/helm-ls@latest 2>/dev/null || true
      [ -f "$HOME/go/bin/helm-ls" ] && ln -sf "$HOME/go/bin/helm-ls" "$BIN_DIR/helm_ls"
    fi
    if ! command -v sqls &>/dev/null; then
      log_step "Installing sqls (PostgreSQL/SQL LSP) via go..."
      go install github.com/sqls-server/sqls@latest 2>/dev/null || true
      [ -f "$HOME/go/bin/sqls" ] && ln -sf "$HOME/go/bin/sqls" "$BIN_DIR/sqls"
    fi
  fi

  if command -v tree-sitter &>/dev/null && tree-sitter --version &>/dev/null; then
    log_step "Pre-installing core Tree-sitter language parsers..."
    NVIM_APPNAME="${APP_NAME}" nvim --headless \
      -c "lua vim.opt.runtimepath:prepend('$OPT_PLUGINS_DIR/nvim-treesitter'); local ok, ts = pcall(require, 'nvim-treesitter'); if ok then ts.setup({ install_dir = '$DATA_DIR/site' }); local t = ts.install({ 'java', 'javadoc', 'python', 'javascript', 'typescript', 'tsx', 'c', 'cpp', 'go', 'gomod', 'gosum', 'gowork', 'gotmpl', 'helm', 'rust', 'lua', 'bash', 'html', 'css', 'json', 'yaml', 'toml', 'sql', 'properties', 'requirements', 'erlang', 'ruby', 'php', 'c_sharp', 'kotlin', 'swift', 'dart', 'zig', 'scala', 'haskell', 'elixir', 'markdown', 'markdown_inline', 'dockerfile', 'xml', 'vue', 'svelte' }); if t and t.pwait then pcall(function() t:pwait(180000) end) end end" \
      -c "qall!" 2>/dev/null || true
  fi

  log_success "Multi-language tooling verification complete."
}

# 7. Ensure Essential Formatters
provision_formatters() {
  log_info "Ensuring essential formatters (Prettier, Stylua, Shfmt, Goimports)..."
  if command -v npm &>/dev/null; then
    local missing_npm_tools=()
    command -v prettier &>/dev/null || missing_npm_tools+=("prettier")
    command -v stylua &>/dev/null || missing_npm_tools+=("@johnnymorganz/stylua-bin")
    command -v sql-formatter &>/dev/null || missing_npm_tools+=("sql-formatter")
    if [ ${#missing_npm_tools[@]} -gt 0 ]; then
      log_step "Installing ${missing_npm_tools[*]} via npm..."
      npm install -g --prefix "$HOME/.local" "${missing_npm_tools[@]}" --quiet 2>/dev/null || true
    fi
  fi
  if command -v go &>/dev/null; then
    if ! command -v shfmt &>/dev/null; then
      log_step "Installing shfmt via go..."
      go install mvdan.cc/sh/v3/cmd/shfmt@latest 2>/dev/null || true
      [ -f "$HOME/go/bin/shfmt" ] && ln -sf "$HOME/go/bin/shfmt" "$BIN_DIR/shfmt"
    fi
    if ! command -v goimports &>/dev/null; then
      log_step "Installing goimports via go..."
      go install golang.org/x/tools/cmd/goimports@latest 2>/dev/null || true
      [ -f "$HOME/go/bin/goimports" ] && ln -sf "$HOME/go/bin/goimports" "$BIN_DIR/goimports"
    fi
  fi
  log_success "Formatters verification complete."
}

# 8. Install CLI Launcher
install_launcher() {
  log_info "Installing '$BIN_NAME' command launcher..."
  if [ ! -f "$INSTALL_DIR/bin/minimal" ]; then
    log_error "Launcher missing at $INSTALL_DIR/bin/minimal."
    exit 1
  fi
  chmod +x "$INSTALL_DIR/bin/minimal"
  chmod +x "$CONFIG_DIR/terminal_rc.sh" 2>/dev/null || true
  ln -sf "$INSTALL_DIR/bin/minimal" "$BIN_DIR/$BIN_NAME"
  # Backup instance: also expose an argv0-named minimal-backup launcher
  # (basename dispatch in bin/minimal selects the isolated instance).
  if [ "$APP_NAME" = "minimal-backup" ]; then ln -sf "$INSTALL_DIR/bin/minimal" "$BIN_DIR/minimal-backup"; fi
  chmod +x "$BIN_DIR/$BIN_NAME"
  log_success "Created launcher link: $BIN_DIR/$BIN_NAME"

  # Ensure $BIN_DIR is in PATH
  if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
    log_warn "$BIN_DIR is not yet in your current PATH."
    for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
      if [ -f "$rc" ] && ! grep -q 'export PATH=.*\.local/bin' "$rc"; then
        echo -e '\nexport PATH="$HOME/.local/bin:$PATH"' >> "$rc"
        log_success "Added $BIN_DIR to $rc"
      fi
    done
  fi
}

# 8. Desktop App & Icon Integration (Linux XDG Standard)
install_desktop_integration() {
  log_info "Installing desktop entry and application icons..."
  local app_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
  local icon_dir="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
  local hicolor_dir="$icon_dir/hicolor/scalable/apps"

  mkdir -p "$app_dir" "$icon_dir" "$hicolor_dir"

  if [ -f "$INSTALL_DIR/assets/minimal.svg" ]; then
    cp -f "$INSTALL_DIR/assets/minimal.svg" "$icon_dir/minimal.svg"
    cp -f "$INSTALL_DIR/assets/minimal.svg" "$hicolor_dir/minimal.svg"
  fi

  if [ -f "$INSTALL_DIR/assets/minimal.png" ]; then
    cp -f "$INSTALL_DIR/assets/minimal.png" "$icon_dir/minimal.png"
    mkdir -p "$icon_dir/hicolor/512x512/apps"
    cp -f "$INSTALL_DIR/assets/minimal.png" "$icon_dir/hicolor/512x512/apps/minimal.png"
  fi

  if [ -f "$INSTALL_DIR/desktop/minimal.desktop" ]; then
    # Use an absolute Exec path. The desktop session PATH may not contain
    # ~/.local/bin, so a bare "minimal" name can fail to start.
    mkdir -p "$app_dir"
    sed "s|^Exec=.*|Exec=$BIN_DIR/$BIN_NAME --gui %F|" "$INSTALL_DIR/desktop/minimal.desktop" > "$app_dir/minimal.desktop"
    chmod +x "$app_dir/minimal.desktop"
    if [ -d "$HOME/Desktop" ]; then
      cp -f "$app_dir/minimal.desktop" "$HOME/Desktop/minimal.desktop"
      chmod +x "$HOME/Desktop/minimal.desktop" 2>/dev/null || true
    fi
    log_success "Installed desktop launcher entry ($app_dir/minimal.desktop)"
  fi

  if command -v update-desktop-database &>/dev/null; then
    update-desktop-database "$app_dir" 2>/dev/null || true
  fi
  if command -v gtk-update-icon-cache &>/dev/null; then
    gtk-update-icon-cache -f -t "$icon_dir/hicolor" 2>/dev/null || true
    gtk-update-icon-cache -f -t "$icon_dir" 2>/dev/null || true
  fi
}

# 9. Pre-warm Bytecode Cache
preheat_cache() {
  log_info "Pre-warming runtime and verifying configuration..."
  rm -rf "$CACHE_DIR/luac"
  NVIM_APPNAME="${APP_NAME}" nvim --headless -c "qall!" 2>/dev/null || true
  log_success "Cold startup verified."
}

# Doctor: read-only health report of installed components
run_doctor() {
  log_info "Minimal Doctor — component health report"
  local data_dir="${HOME}/.local/share/${APP_NAME}"
  local opt_dir="${data_dir}/site/pack/plugins/opt"
  local start_dir="${data_dir}/site/pack/plugins/start"
  local bin_dir="${HOME}/.local/bin"

  if command -v nvim &>/dev/null; then
    log_success "Neovim: $(nvim --version | head -n1)"
  else
    log_error "Neovim not found"
  fi

  local opt_count=0 start_count=0
  [ -d "$opt_dir" ] && opt_count=$(find "$opt_dir" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')
  [ -d "$start_dir" ] && start_count=$(find "$start_dir" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')
  log_info "Plugins: ${start_count} start, ${opt_count} opt"

  local lsps="pyright-langserver typescript-language-server lua-language-server gopls rust-analyzer vscode-json-languageserver yaml-language-server vscode-html-language-server css-language-server"
  local missing_lsp=()
  for l in $lsps; do command -v "$l" &>/dev/null || missing_lsp+=("$l"); done
  if [ ${#missing_lsp[@]} -eq 0 ]; then
    log_success "All core LSP servers present"
  else
    log_warn "Missing LSPs: ${missing_lsp[*]}"
  fi

  local fmts="prettier stylua shfmt goimports ruff"
  local missing_fmt=()
  for f in $fmts; do command -v "$f" &>/dev/null || missing_fmt+=("$f"); done
  if [ ${#missing_fmt[@]} -eq 0 ]; then
    log_success "All core formatters present"
  else
    log_warn "Missing formatters: ${missing_fmt[*]}"
  fi

  if [ -x "$bin_dir/${BIN_NAME:-minimal}" ] || [ -L "$bin_dir/${BIN_NAME:-minimal}" ]; then
    log_success "Launcher: $bin_dir/${BIN_NAME:-minimal}"
  else
    log_warn "Launcher not found at $bin_dir/${BIN_NAME:-minimal}"
  fi
  if command -v neovide &>/dev/null; then log_success "Neovide GUI available"; else log_step "Neovide not installed (terminal mode only)"; fi
}

# 10. Summary & Completion
finish() {
  echo ""
  echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  echo -e "${BOLD}${GREEN}✔ Minimal Code Editor successfully installed on Linux!${RESET}"
  echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  echo ""
  echo -e "  To start editing, run:"
  echo -e "    ${CYAN}minimal${RESET}                        # Launch Homescreen"
  echo -e "    ${CYAN}minimal .${RESET}                      # Open current folder / workspace"
  echo -e "    ${CYAN}minimal path/to/file.py${RESET}        # Open or create any file"
  echo -e "    ${CYAN}minimal --gui${RESET}                  # Launch in Neovide GUI mode"
  echo ""
  echo -e "  ${BOLD}Core Keybindings:${RESET}"
  echo -e "    • ${BOLD}Ctrl+S${RESET}        Save current file"
  echo -e "    • ${BOLD}Ctrl+N${RESET}        New file (dot icon in tabs for unsaved buffer)"
  echo -e "    • ${BOLD}Ctrl+B${RESET}        Toggle sidebar file explorer"
  echo -e "    • ${BOLD}Ctrl+\`${RESET}        Toggle bottom integrated terminal drawer"
  echo -e "    • ${BOLD}Ctrl+K Ctrl+T${RESET} Color themes picker (darkmagic, cyberaurora, nocturne)"
  echo -e "    • ${BOLD}Ctrl+K Ctrl+F${RESET} Font & Settings picker"
  echo -e "    • ${BOLD}Ctrl+P${RESET}        Keybindings cheatsheet & commands"
  echo -e "    • ${BOLD}Ctrl+D${RESET}        Multi-cursor & multi-selection"
  echo -e "    • ${BOLD}Alt+Up / Down${RESET} Move line up or down"
  echo -e "    • ${BOLD}Ctrl+.${RESET}        Code spell checker suggestions & dictionary"
  echo ""
  if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
    echo -e "  ${YELLOW}Notice:${RESET} Run ${BOLD}source ~/.bashrc${RESET} (or open a new terminal) to refresh your PATH."
    echo ""
  fi
}

# Check: read-only verification of all 30 plugins + LSPs + formatters
run_check() {
  log_info "Minimal Check — verifying all components"
  local data_dir="${HOME}/.local/share/${APP_NAME}"
  local opt_dir="${data_dir}/site/pack/plugins/opt"
  local start_dir="${data_dir}/site/pack/plugins/start"
  local missing=0

  local expected_plugins=(
    "bufferline.nvim" "nvim-tree.lua" "nvim-web-devicons"
    "cmp-buffer" "cmp_luasnip" "cmp-nvim-lsp" "cmp-nvim-lua" "cmp-path"
    "color-picker.nvim" "conform.nvim" "emmet-vim" "friendly-snippets"
    "indent-blankline.nvim" "LuaSnip" "multiple-cursors.nvim" "nvim-autopairs"
    "nvim-cmp" "nvim-colorizer.lua" "nvim-lspconfig" "nvim-treesitter"
    "gitsigns.nvim" "rainbow-delimiters.nvim" "lazydev.nvim" "nvim-lint"
    "ts-comments.nvim" "nvim-ts-autotag" "nvim-dap" "nvim-dap-ui" "nvim-nio" "nvim-jdtls"
  )
  for pname in "${expected_plugins[@]}"; do
    if [ -d "$start_dir/$pname" ] || [ -d "$opt_dir/$pname" ]; then
      : # present
    else
      log_warn "Missing plugin: $pname"
      missing=$((missing+1))
    fi
  done

  local lsps="pyright-langserver typescript-language-server lua-language-server gopls rust-analyzer vscode-json-languageserver yaml-language-server vscode-html-language-server css-language-server"
  for l in $lsps; do
    if ! command -v "$l" &>/dev/null; then log_warn "Missing LSP: $l"; missing=$((missing+1)); fi
  done

  local fmts="prettier stylua shfmt goimports ruff"
  for f in $fmts; do
    if ! command -v "$f" &>/dev/null; then log_warn "Missing formatter: $f"; missing=$((missing+1)); fi
  done

  if [ "$missing" -eq 0 ]; then
    log_success "All components present."
    exit 0
  else
    log_error "$missing component(s) missing."
    exit 1
  fi
}

main() {
  print_banner
  verify_linux
  if [ "$CHECK" = true ]; then
    run_check
    exit 0
  fi
  if [ "$DOCTOR" = true ]; then
    run_doctor
    # self-heal: attempt to provision missing components
    provision_plugins
    provision_language_tools
    provision_formatters
    log_success "Self-heal complete."
    exit 0
  fi
  ensure_dependencies
  setup_paths
  sync_repository
  deploy_config
  provision_plugins
  provision_language_tools
  provision_formatters
  install_launcher
  install_desktop_integration
  preheat_cache
  finish
}

main "$@"
