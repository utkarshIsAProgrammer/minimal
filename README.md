# Minimal — The Fluent, Modeless Code Editor

<p align="center">
  <img src="assets/minimal.png" alt="Minimal" width="120" />
</p>

<p align="center">
  <strong>Blazing speed. Neovim power. Zero config.</strong><br/>
  A modeless, keyboard-first code editor built on Neovim — with VS Code muscle memory, blazing startup, and a beautiful UI.
</p>

<p align="center">
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases"><img src="https://img.shields.io/github/v/release/utkarshIsAProgrammer/minimal?style=flat-square" alt="Release" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/blob/main/LICENSE"><img src="https://img.shields.io/github/license/utkarshIsAProgrammer/minimal?style=flat-square" alt="License" /></a>
  <img src="https://img.shields.io/badge/platform-Linux%20%7C%20macOS%20%7C%20Windows-blue?style=flat-square" alt="Platform" />
  <img src="https://img.shields.io/badge/neovim-0.10%2B-green?style=flat-square" alt="Neovim" />
</p>

---

## Install

### ⭐ One-command install & update (recommended)

**Linux (`x86_64` GUI + terminal / `aarch64` terminal fallback, glibc or musl):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
```

**macOS (Intel / Apple Silicon):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui-macos.sh | bash
```

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.ps1 | iex
```

Bundles or provisions Neovim + Neovide automatically. Re-running the same command updates Minimal config and plugins to the latest `main` cleanly.

* Linux / macOS update flags: pass `bash -s -- --update-deps` to re-download cached Neovim/Neovide binaries, or `--clean` for a fresh install.
* After install, run `minimal` (or launch "Minimal" from your app menu / Start Menu).

### Manual & advanced install

**Linux (system Neovim, auto-detects distro):**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash install.sh
```

*(Also supports `curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.sh | bash`, `--clean`, `--doctor`, and `--check`.)*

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

**Windows (manual clone):**

```powershell
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Then launch from Start Menu / Desktop shortcut ("Minimal") or run `minimal` in a new terminal.

### Uninstall

**Linux / macOS:**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.sh | bash -s -- -y
```

*(Or locally: `bash ~/.local/share/minimal-gui/uninstall.sh` or `bash ~/.local/share/minimal/repo/uninstall.sh`)*

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.ps1 | iex
```

---

## ✅ Supported platforms

* **Linux (`install-gui.sh` & `install.sh`):** `x86_64` (Neovide GUI + terminal) and `aarch64` (terminal), glibc or musl (Ubuntu, Debian, Linux Mint, Fedora, RHEL, Arch, Manjaro, openSUSE, Alpine, Void, etc.).
* **macOS (`install-gui-macos.sh`):** Apple Silicon (`arm64`) and Intel (`x86_64`) with bundled Neovim + Neovide.
* **Windows (`install.ps1`):** Windows 10/11 (PowerShell, isolated per-user install under `%LOCALAPPDATA%` with Neovim + Neovide via `winget`).
* **Portable / AppImage / Flatpak / `.deb` / `.rpm`:** Linux packaging under `packaging/`.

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
- Slow first launch — first run builds Neovim Lua bytecode cache (`luac`).

## Documentation

- docs/README.md
- docs/migration-from-vscode.md
- docs/keybindings-cheatsheet.md

## Architecture

Built on Neovim 0.10+ with Lua. Plugins live in opt/ and load only when needed (LSP, completion, formatting, git signs, DAP, etc. are loaded on demand).

## License

MIT
