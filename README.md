# Minimal — The Fluent, Modeless Code Editor

<p align="center">
  <img src="assets/logo.png" alt="Minimal" width="120" />
</p>

<p align="center">
  <strong>Blazing speed. Neovim power. Zero config.</strong><br/>
  A modeless, keyboard-first code editor built on Neovim — with VS Code muscle memory, blazing startup, and a beautiful UI.
</p>

<p align="center">
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases"><img src="https://img.shields.io/github/v/release/utkarshIsAProgrammer/minimal?style=flat-square" alt="Release" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/blob/main/LICENSE"><img src="https://img.shields.io/github/license/utkarshIsAProgrammer/minimal?style=flat-square" alt="License" /></a>
  <img src="https://img.shields.io/badge/platform-Linux-blue?style=flat-square" alt="Platform" />
  <img src="https://img.shields.io/badge/neovim-0.10%2B-green?style=flat-square" alt="Neovim" />
</p>

---

## Install

### ⭐ One-command install (recommended)

**Linux (x86_64 / aarch64, glibc or musl):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
```

**macOS (Intel / Apple Silicon):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui-macos.sh | bash
```

Bundles Neovim + Neovide. No system Neovim/Neovide needed. After install, run `minimal`.

> Supported today: Linux x86_64 on glibc or musl distros. See "Supported platforms" below.

### Other platforms — step-by-step

**Linux (system Neovim, auto-detects distro):**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash install.sh
```

**Linux (portable bundle, no system Neovim):**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash packaging/build-portable.sh 0.1.0
tar -xzf dist/minimal-0.1.0-linux-x86_64.tar.gz
./minimal-0.1.0-linux-x86_64/minimal
```

**Linux (GUI bundle, manual):**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash packaging/build-gui.sh 0.1.0
tar -xzf dist/minimal-gui-0.1.0-linux-x86_64.tar.gz
./minimal-gui-0.1.0-linux-x86_64/minimal
```

**Linux (AppImage):**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash packaging/build-appimage.sh 0.1.0
chmod +x dist/Minimal-*.AppImage
./dist/Minimal-*.AppImage
```

**Windows (PowerShell):**

```powershell
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Then launch from Start Menu / Desktop shortcut ("Minimal") or run `minimal` in a new terminal. Keybinds work in the Neovide GUI (default on Windows).

**macOS:**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash install.sh   # uses Homebrew for dependencies
```

### Uninstall

```bash
bash ~/.local/share/minimal/repo/uninstall.sh
```

---

## ✅ Supported platforms

**One-command GUI installer (`install-gui.sh`):**

- Linux x86_64 — glibc or musl (Ubuntu, Debian, Linux Mint, Fedora, RHEL, Arch, Manjaro, openSUSE, Alpine, Void, and most other distros).

**Other install methods (broader coverage):**

- Portable bundle / AppImage: Linux x86_64 + aarch64 (arm64), glibc or musl.
- System install (`install.sh`): Linux (auto-detects distro package manager) + macOS (Homebrew) + Windows (`install.ps1`).
- Flatpak / .deb / .rpm: Linux.

**Not yet supported by the GUI installer:** macOS and Windows (use system/portable methods above).

---

## Features

- Modeless by default (Alt+; toggles Vim mode)
- Multi-cursor, smart selection, auto-pairs, sticky scroll, breadcrumbs
- LSP, formatting, diagnostics, snippets, DAP debugging
- Git panel, gitsigns, hunks
- Integrated terminal with tabs
- 20+ themes, font picker, icon themes, OLED/high contrast/reduced motion
- Command palette, quick open, workspaces, session restore
- Searchable settings UI (Ctrl+,)

## Key shortcuts

| Action           | Shortcut        |
| ---------------- | --------------- |
| Quick Open       | Ctrl+P          |
| Command Palette  | Ctrl+Shift+P    |
| Save             | Ctrl+S          |
| Find / Replace   | Ctrl+F / Ctrl+H |
| Go to Definition | F12             |
| Toggle Terminal  | Ctrl+`          |
| Toggle Sidebar   | Ctrl+B          |
| Settings         | Ctrl+,          |
| Themes           | Ctrl+K Ctrl+T   |

Full reference: docs/keybindings-cheatsheet.md

## Troubleshooting

- `minimal: command not found` — add ~/.local/bin to PATH.
- No GUI — graphics libs missing; terminal fallback used.
- E486 suppressed automatically.
- Missing LSP — run :Onboard.
- Slow first launch — first run migrates plugins start/ -> opt/.

## Documentation

- docs/README.md
- docs/migration-from-vscode.md
- docs/keybindings-cheatsheet.md

## Architecture

Built on Neovim 0.10+ with Lua. Plugins live in opt/ and load only when needed (LSP, completion, formatting, git signs, DAP, etc. are loaded on demand).

## License

MIT
