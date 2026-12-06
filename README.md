# Minimal Code Editor

> **The Fluent, Modeless Code Editor for Linux & Windows**  
> *Crafted by indiedev*  
> Blends the blazing speed, low resource usage, and keyboard ergonomics of the terminal with the modeless simplicity, authentic aesthetics, and visual power of modern IDEs.

---

## ⚡ Core Highlights & Guarantees

1. **Modeless Editing**: Start typing immediately without mode friction. Text buffers operate in permanent insert mode like VS Code or Zed, while sidebars, menus, and pickers respond instantly to intuitive keys.
2. **Minimal Homescreen**: A bold ASCII dashboard on startup featuring quick keyboard shortcuts (New File, Open Folder, Themes, Fonts, Shortcuts, Terminal) and recent file jump.
3. **Authentic File & Folder Icons**: Nine hand-tuned, good-looking icon themes (**Signature**, **Vivid**, **Aurora**, **Ember**, **Ocean**, **Mono**, **Sunset**, **Forest**, **Rose**) with logo colors across tabs and the sidebar explorer, switchable live without restarting.
4. **Code Spell Checker & Dictionary**: Integrated spell engine with camelCase support, quick suggestion popup, and one-click user dictionary expansion (`Ctrl+.`).
5. **Interactive Menus**:
   - **Color Themes** (`Ctrl+K Ctrl+T`): Handcrafted palettes (*Dark Magic*, *Aurora*, *Nocturne*, and more) with live preview.
   - **Font & Appearance** (`Ctrl+Shift+K+T`): Interactive GUI font family, font size, line-spacing, and boldness settings.
   - **Settings** (`Ctrl+,`): A searchable, category-tabbed menu for every editor, formatting, intelligence, file, explorer, terminal, and appearance option (Smooth Motion strength, Reduced Motion, Focus/Zen, restore cursor position, format/indent preferences, terminal cursor blink, cursor VFX, High Contrast/OLED Black).
   - **Keyboard Shortcuts** (`Ctrl+P` / `Ctrl+Shift+P`): Clean, searchable cheatsheet with breathable sections.
6. **Integrated Terminal Drawer**: Sliding bottom terminal (`Ctrl+``) with git branch prompt and automatic file opening delegation to the parent editor.
7. **Multi-Cursor & Line Manipulation**: VS Code-compatible multi-selection (`Ctrl+D`), line moving (`Alt+Up/Down`), line duplicating (`Alt+Shift+Up/Down`), and block comments (`Shift+Alt+A`).
8. **Smart Completion & Flows**: LSP, snippet, path, and buffer completions in a bordered menu, plus **Smooth Motion** — a flowing, animated cursor and eased viewport (Neovide) that makes navigation feel like gliding through air.
9. **Dual Mode (Terminal & Neovide GUI)**: Launch in terminal mode (`minimal` on Linux, `minimal --tui` in Windows Terminal) or frosted-glass Neovide GUI (`minimal --gui` on Linux, default `minimal` on Windows so every keybind works natively).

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
| **Ctrl+Shift+D** | Duplicate line/selection |
| **Ctrl+K S** | Surround selection |
| **Ctrl+Shift+B** | Toggle bookmark (current file) |
| **Ctrl+K B** | Open bookmarks picker |
| **Ctrl+D** | Multi-cursor (select next occurrence of word) |
| **Shift+Alt+A** | Toggle multi-line block comment |
| **Ctrl+.** | Spell check suggestions & Add to user dictionary |
| **Shift+Delete** | Delete entire current line |
| **Ctrl+Backspace** | Delete previous word |
| **Ctrl+Delete** | Delete next word |
| **Ctrl+Left** / **Right** | Navigate word by word |
| **Ctrl+W** | Close current tab |

---

## 🧰 Commands

| Command | Action |
| :--- | :--- |
| `:MinimalCheck` / `:MinimalDoctor` | Verify plugins, LSPs, and formatters are installed |
| `:MinimalUpdate` | Pull latest Minimal and notify on completion |
| `:MinimalProfile` | Measure cold startup time |
| `:Grep <pattern>` | Ripgrep search across the project (quickfix) |
| `:Bookmark` | Toggle bookmark on current file |
| `:Bookmarks` | Open bookmarks picker |
| `:Keymaps` | Read-only list of normal-mode keymaps |
| `:RecentFiles` | Recent files picker |
| `:ProjectSearch` | Project-wide search & replace panel |

## ⚙️ Settings

Press **Ctrl+,** (or run `:Settings`) to open a searchable, category-tabbed settings menu. Every option applies live and is saved automatically. Use **Left/Right** to change a value, **Enter** to open a picker, **Tab** to switch category, and **Alt+R** to reset a single setting (**Alt+Shift+R** resets everything).

| Category | Highlights |
| :--- | :--- |
| **Editor** | Tab size, insert spaces, auto-detect indentation, word wrap, line numbers, cursor style & blinking, current-line highlight, scroll padding, mouse support, indent guides, rainbow indent blocks & brackets, breadcrumbs, sticky scope, spell check |
| **Formatting** | Format on save, use editor indent in formatters, organize imports on save, trim trailing whitespace, final newline, auto-closing pairs, surround selection |
| **Intelligence** | Auto completion, inline diagnostics, diagnostic severity, live diagnostics while typing, sign column width |
| **Files** | Auto save (delay / focus / off) + delay, auto reload, restore session, large-file threshold |
| **Explorer** | Open on launch, show hidden files, single-click open, status bar, compact icons, top tab bar, terminal bar, sidebar density/width/indent, folder arrows, git badges |
| **Terminal** | Drawer height, default shell, terminal cursor blink, line spacing |
| **Appearance** | Color theme, font family/size/weight, line spacing, icon theme, dim popup backdrop, window opacity, **Smooth Motion** + strength, Reduced Motion, Instant Picker Scroll, Cursor VFX (Neovide), Focus Mode, Zen Dim, High Contrast, OLED Black |

> Complex or hard-to-configure internals are intentionally kept out of the menu — the settings surface stays safe and friendly while still giving you full control over the things you actually want to change.

---

## 🎨 Icon Themes

Nine good-looking themes ship built in. Switch in **Settings → Icon Theme**:

- **Signature** — minimal outline icons (default).
- **Vivid** — bright, colorful icons.
- **Aurora** — soft, luminous pastel icons.
- **Ember** — warm sunset-toned icons.
- **Ocean** — deep blue/teal icons.
- **Mono** — clean grayscale icons.
- **Sunset** — warm amber/red icons.
- **Forest** — green nature icons.
- **Rose** — pink/rose icons.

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
