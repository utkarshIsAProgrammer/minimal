# Minimal Code Editor

<p align="center">
  <img src="assets/banner.png" alt="Minimal Code Editor Banner" width="100%" />
</p>

> **The Fluent, Modeless Code Editor for Linux & Windows**  
> *Crafted by indiedev*  
> Blends the blazing speed, low resource usage, and keyboard ergonomics of the terminal with the modeless simplicity, authentic aesthetics, and visual power of modern IDEs.

---

## ⚡ Core Highlights & Guarantees

1. **Modeless Editing**: Start typing immediately without mode friction. Text buffers operate in permanent insert mode like VS Code or Zed, while sidebars, menus, and pickers respond instantly to intuitive keys.
2. **Minimal Homescreen**: A bold ASCII dashboard on startup featuring quick keyboard shortcuts (New File, Open Folder, Themes, Fonts, Shortcuts, Terminal) and recent file jump.
3. **Authentic File & Folder Icons**: Vivid logo colors across tabs and sidebar explorer (Python `#ffd43b`, Markdown `#519aba`, Shell `#4ebd54`, Configs `#e5c07b`, golden folders), with live color persistence across theme changes.
4. **Code Spell Checker & Dictionary**: Integrated spell engine with camelCase support, quick suggestion popup, and one-click user dictionary expansion (`Ctrl+.`).
5. **Interactive Menus**:
   - **Color Themes** (`Ctrl+K Ctrl+T`): Handcrafted palettes (*Dark Magic*, *Aurora*, *Nocturne*) with live preview.
   - **Font & Appearance** (`Ctrl+Shift+K+T`): Interactive GUI font family, font size, line-spacing, and boldness settings.
   - **Keyboard Shortcuts** (`Ctrl+P` / `Ctrl+Shift+P`): Clean, searchable cheatsheet with breathable sections.
6. **Integrated Terminal Drawer**: Sliding bottom terminal (`Ctrl+``) with git branch prompt and automatic file opening delegation to the parent editor.
7. **Multi-Cursor & Line Manipulation**: VS Code-compatible multi-selection (`Ctrl+D`), line moving (`Alt+Up/Down`), line duplicating (`Alt+Shift+Up/Down`), and block comments (`Shift+Alt+A`).
8. **Dual Mode (Terminal & Neovide GUI)**: Launch in terminal mode (`minimal` on Linux, `minimal --tui` in Windows Terminal) or frosted-glass Neovide GUI (`minimal --gui` on Linux, default `minimal` on Windows so every keybind works natively).

---

## 🚀 One-Line Installation

### Linux OS

Minimal supports Arch Linux, Ubuntu, Debian, Manjaro, Fedora, openSUSE, Alpine, and Void.

Run this one-liner in your terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.sh | bash
```

*(Or using `wget`: `wget -qO- https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.sh | bash`)*

### Windows 10 / 11

Runs completely isolated under `%LOCALAPPDATA%\minimal*` without altering your PowerShell `$PROFILE`, CMD settings, or any existing `%LOCALAPPDATA%\nvim` config.

Run in PowerShell:

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.ps1 | iex
```

*(Or after cloning: `powershell -ExecutionPolicy Bypass -File .\install.ps1`)*

### Installing from Cloned Repository

```bash
# Linux
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
chmod +x install.sh
./install.sh
```

```powershell
# Windows (PowerShell)
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

---

## 💻 Usage

```bash
# Launch Minimal Homescreen
minimal

# Open current directory as workspace
minimal .

# Open or create a file anywhere
minimal src/main.py

# Launch in Neovide GUI mode (frosted glass & smooth animations)
minimal --gui

# Launch inside Windows Terminal / PowerShell (`--tui`, Windows only)
minimal --tui

# Display help and version
minimal --help
minimal --version
```

---

## ⌨️ Essential Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| **Ctrl+S** | Save current file (auto-creates parent directories) |
| **Ctrl+N** | New file |
| **Ctrl+P** / **Ctrl+Shift+P** | Command Palette & Keybindings cheatsheet |
| **Ctrl+B** | Toggle sidebar file explorer |
| **Ctrl+\`** | Toggle bottom integrated terminal drawer |
| **Ctrl+K Ctrl+T** | Open live Color Themes picker |
| **Ctrl+Shift+K+T** | Open Font & Appearance settings |
| **Alt+Up** / **Alt+Down** | Move selected / current line up or down |
| **Alt+Shift+Up** / **Down** | Duplicate current line up or down |
| **Ctrl+D** | Multi-cursor (select next occurrence of word) |
| **Shift+Alt+A** | Toggle multi-line block comment |
| **Ctrl+.** | Spell check suggestions & Add to user dictionary |
| **Shift+Delete** | Delete entire current line |
| **Ctrl+Backspace** | Delete previous word |
| **Ctrl+Delete** | Delete next word |
| **Ctrl+Left** / **Right** | Navigate word by word |
| **Ctrl+W** | Close current tab |

---

## 🧹 Clean Uninstallation

**Linux:**

```bash
./uninstall.sh
# Or non-interactively:
./uninstall.sh --yes
```

**Windows (PowerShell):**

```powershell
.\uninstall.ps1
# Or non-interactively:
.\uninstall.ps1 -Yes
```

This safely purges all Minimal configurations, shortcuts, PATH entries, and plugin caches while leaving your host system and any existing Neovim config completely untouched.

---

## 📄 License

MIT License. Designed and crafted with care by **indiedev** ([utkarshIsAProgrammer](https://github.com/utkarshIsAProgrammer)).
