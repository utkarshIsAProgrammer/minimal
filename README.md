# Minimal — The Fluent, Modeless Code Editor

<p align="center">
  <img src="assets/logo.png" alt="Minimal" width="120" />
</p>

<p align="center">
  <strong>VS Code speed. Neovim power. Zero config.</strong><br/>
  A modeless, keyboard-first code editor built on Neovim — with VS Code muscle memory, blazing startup, and a beautiful UI.
</p>

<p align="center">
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases"><img src="https://img.shields.io/github/v/release/utkarshIsAProgrammer/minimal?style=flat-square" alt="Release" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/blob/main/LICENSE"><img src="https://img.shields.io/github/license/utkarshIsAProgrammer/minimal?style=flat-square" alt="License" /></a>
  <img src="https://img.shields.io/badge/platform-Linux-blue?style=flat-square" alt="Platform" />
  <img src="https://img.shields.io/badge/neovim-0.10%2B-green?style=flat-square" alt="Neovim" />
</p>

---

## ✨ Why Minimal?

| | VS Code | Minimal |
|---|---|---|
| Startup | ~2s (Electron) | **< 100ms** (Neovim) |
| Memory | 300–800 MB | **30–80 MB** |
| Modal editing | Extension | **Built-in toggle** (Alt+;) |
| Large files | Laggy | **Instant** |
| Extensions | Marketplace | Lua config + curated plugins |
| Offline | Yes | **Yes, fully offline** |

Minimal gives you the VS Code experience you already know — Ctrl+S, Ctrl+P, multi-cursor, command palette, IntelliSense — on top of Neovim's speed and extensibility. No Electron. No bloat. Just code.

---

## 🚀 Quick Start

### One-liner install (recommended)

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git ~/.local/share/minimal/repo
bash ~/.local/share/minimal/repo/install.sh
```

The installer auto-detects and installs all dependencies (Neovim, git, curl, LSPs, formatters) via your distro's package manager. On first launch, `:Onboard` shows which tools are available.

### Portable bundle (no system Neovim needed)

```bash
bash packaging/build-portable.sh 0.1.0
tar -xzf dist/minimal-0.1.0-linux-x86_64.tar.gz
./minimal-0.1.0-linux-x86_64/minimal
```

Bundles a pinned Neovim binary for **glibc and musl** (x86_64 + aarch64). Runs on Ubuntu, Debian, Fedora, Arch, openSUSE, Alpine, and more.

### GUI bundle (Neovim + Neovide, no separate install)

**One-command installer (recommended):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
```

Auto-detects your platform, downloads bundled Neovim + Neovide, installs everything, and creates a `minimal` launcher. After install, just run `minimal`.

Or build manually:

```bash
bash packaging/build-gui.sh 0.1.0
tar -xzf dist/minimal-gui-0.1.0-linux-x86_64.tar.gz
./minimal-gui-0.1.0-linux-x86_64/minimal
```

Prefers the Neovide GUI when graphics libs are present, falls back to terminal mode otherwise.

### AppImage

```bash
bash packaging/build-appimage.sh 0.1.0
./dist/Minimal-0.1.0-x86_64.AppImage
```

### Flatpak / .deb / .rpm

- Flatpak manifest: `packaging/flatpak/com.indiedev.Minimal.yml`
- Debian control: `packaging/deb/control`
- RPM spec: `packaging/minimal.spec`

---

## 🎯 Features

### Editor
- **Modeless by default** — type immediately, no Vim modes to learn (optional Modal Vim toggle via `Alt+;`)
- **Multi-cursor** — `Ctrl+D`, `Ctrl+Shift+L`, `Alt+Click`
- **Smart selection** — word/line/bracket selection with `Ctrl+Shift+Arrows`
- **Auto-pairs** — brackets, quotes, with Enter-expansion and Tab-jump
- **Sticky scroll** — enclosing function shown at top
- **Breadcrumbs** — clickable file path + symbol navigation
- **Minimap-ready** architecture

### Language Support
- **LSP** — go-to-def, references, hover, rename, code actions, quick fix
- **Formatting** — Prettier, Black, StyLua, gofmt, LSP formatters
- **Diagnostics** — inline errors/warnings with quick fix
- **Snippets** — VS Code-format snippets with tab-stops (`:Snippets`, `:SnippetNew`)
- **Debugging (DAP)** — breakpoints, step, variables, call stack, launch.json

### Git
- Quick git panel (`Ctrl+Shift+G`)
- Hunk preview/stage/reset (`gp`, `gs`, `gr`)
- Blame, diff-this (`:GitDiffThis` / `Leader+gd`)
- Gitsigns in sidebar

### Terminal
- Integrated terminal drawer (`Ctrl+\`` / `Ctrl+J`)
- Multiple terminal tabs (`Alt+N T`)
- Resize, kill, rename tabs

### UI & Themes
- **20+ color themes** with live preview
- Font picker (family, size, weight, line spacing)
- Icon themes (9 variants)
- OLED black, high contrast, reduced motion
- Smooth cursor motion (Neovide)
- Customizable sidebar width, tab bar, status bar

### Keybindings
- **Visual keybindings editor** — search, rebind, reset (`:KeybindingsEditor` / `Ctrl+P`)
- Export/import keybindings as JSON
- All shortcuts visible in shortcuts panel (`Ctrl+P`)

### Productivity
- **Command palette** (`Ctrl+Shift+P`) — every command searchable
- **Quick open** (`Ctrl+P`) — files, symbols, commands, line numbers
- **Multi-root workspaces** (`:WorkspaceAdd/Switch/List`)
- **Onboarding wizard** (`:Onboard`) — detects installed LSPs/formatters
- **Session restore** — restores buffers/tabs/cwd after crash
- **Crash recovery** — automatic session restore on next launch

### Settings
- Searchable settings UI (`Ctrl+,`)
- 60+ settings across Editor, Terminal, Appearance, Accessibility
- Toggle: debug adapter, test runner, file watcher, auto-pairs, breadcrumbs, focus mode, zen dim, reduced motion, high contrast, OLED black, screen reader mode

### Accessibility
- Reduced motion, high contrast, OLED black, instant picker scroll
- Screen reader mode
- Keyboard-navigable everything

---

## ⌨️ Key Shortcuts

| Action | Shortcut |
|---|---|
| Quick Open | `Ctrl+P` |
| Command Palette | `Ctrl+Shift+P` |
| Save | `Ctrl+S` |
| Find / Replace | `Ctrl+F` / `Ctrl+H` |
| Go to Definition | `F12` |
| Rename Symbol | `F2` |
| Quick Fix | `Ctrl+.` |
| Toggle Terminal | `Ctrl+\`` |
| Toggle Sidebar | `Ctrl+B` |
| Zen Mode | `F11` |
| Focus Mode | `:FocusMode` |
| Keybindings Editor | `Leader+kk` |
| Snippets | `Leader+sn` / `sp` / `se` |
| Workspaces | `Leader+wa` / `ws` / `wl` |
| Run Tests | `Leader+tn` / `tN` |
| Settings | `Ctrl+,` |
| Themes | `Ctrl+K Ctrl+T` |

Full reference: `Ctrl+P` → Shortcuts panel, or `docs/keybindings-cheatsheet.md`.

---

## 📦 Uninstall

```bash
bash ~/.local/share/minimal/repo/uninstall.sh
```

Removes config, data, plugins, cache, desktop entries, and tool symlinks. Your own binaries in `~/.local/bin` are never deleted.

---

## 📚 Documentation

- [`docs/README.md`](docs/README.md) — overview & install
- [`docs/migration-from-vscode.md`](docs/migration-from-vscode.md) — VS Code → Minimal migration guide
- [`docs/keybindings-cheatsheet.md`](docs/keybindings-cheatsheet.md) — full keybinding reference

---

## 🏗️ Architecture

```
minimal/
├── init.lua                 # Entry point
├── lua/
│   ├── minimal_core.lua     # Core settings, prefs, autocmds
│   ├── minimal_keys.lua     # Keybindings, editor, snippets, workspaces, onboarding
│   ├── minimal_chrome.lua   # UI chrome, DAP, git, terminal, session restore
│   ├── minimal_pickers.lua  # Panels, pickers, shortcuts viewer
│   ├── minimal_settings.lua # Settings UI
│   ├── minimal_themes.lua   # Theme + font engine
│   ├── minimal_fresh.lua    # Command palette
│   └── ...
├── config/                  # Neovim config
├── packaging/               # Portable, AppImage, Flatpak, deb, rpm
└── docs/                    # Documentation
```

Built on **Neovim 0.10+** with Lua. No Electron. No bloat.

---

## 🤝 Contributing

1. Fork the repo
2. Create a feature branch
3. Make your changes
4. Run the headless check: `NVIM_APPNAME=minimal nvim --headless /tmp/test.txt -c "lua require('minimal_runtime').boot_after_paint()" -c "sleep 4" -c "lua print('OK')" -c "q"`
5. Open a PR

---

## 📄 License

MIT — see [LICENSE](LICENSE).

---

<p align="center">
  <strong>Minimal — VS Code speed, Neovim power, zero config.</strong><br/>
  <sub>Crafted by <a href="https://github.com/utkarshIsAProgrammer">Utkarsh Yadav</a></sub>
</p>
EOF
echo done