<p align="center">
  <img src="assets/readme/hero-banner.svg" alt="Minimal — Material Ocean Pixelated Hero Banner" width="100%" />
</p>

<p align="center">
  <img src="assets/readme/pixel-emblem.gif" alt="Minimal Animated Pixel Emblem" width="260" />
</p>

<p align="center">
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases"><img src="https://img.shields.io/github/v/release/utkarshIsAProgrammer/minimal?style=for-the-badge&color=82aaff&labelColor=121622" alt="Release" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/blob/main/LICENSE"><img src="https://img.shields.io/github/license/utkarshIsAProgrammer/minimal?style=for-the-badge&color=c3e88d&labelColor=121622" alt="License" /></a>
  <img src="https://img.shields.io/badge/Cold%20Boot-26.4ms%20measured-89ddff?style=for-the-badge&labelColor=121622" alt="26.4ms Startup" />
  <img src="https://img.shields.io/badge/Neovim-0.10%2B-c792ea?style=for-the-badge&labelColor=121622" alt="Neovim 0.10+" />
  <img src="https://img.shields.io/badge/Linux%20%7C%20macOS%20%7C%20Windows-ffcb6b?style=for-the-badge&labelColor=121622" alt="Cross-Platform" />
</p>

<p align="center">
  <a href="#why-switch-to-minimal">Why Switch</a> ·
  <a href="#live-demos">Live Demos</a> ·
  <a href="#measured-speed">Measured Speed</a> ·
  <a href="#install">Install &amp; Update</a> ·
  <a href="#shortcuts">Shortcuts</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="docs/README.md">Docs</a>
</p>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Why Switch to Minimal

Most editors force a compromise: **VS Code / Electron IDEs** give you familiar panels, multi-cursor, and zero-setup UI at the cost of gigabytes of RAM and multi-second startup; **raw Neovim** gives you speed, yet demands weeks of Lua plumbing before you get a Settings UI, file tree, debugger, or normal copy/paste shortcuts.

**Minimal gives you both in one self-contained bundle.**

<p align="center">
  <img src="assets/readme/feature-showcase.svg" alt="Minimal Complete Feature Bento" width="100%" />
</p>

### What Makes Developers Migrate

| Capability | Electron / VS Code | Raw Neovim | **Minimal** |
| --- | --- | --- | --- |
| **Editing Model** | Modeless only | Modal Vim by default | **Insert-first by default + `Alt+;` Modal Vim toggle** |
| **Cold Startup** | `1,200–2,500+ ms` | Fast if manually tuned | **`~26.4 ms` measured** (`vim.loader` + 26 `opt/` lazy plugins) |
| **Project Search &amp; Replace** | Built-in | Requires telescope/fzf setup | **Built-in `Ctrl+Shift+F` with live preview &amp; modal replace** |
| **Debugging &amp; Tests** | Built-in GUI | Manual `nvim-dap` Lua config | **Built-in DAP UI + `.vscode/launch.json` + `:RunNearestTest`** |
| **Panels &amp; Git** | Built-in UI | Plugin-by-plugin wiring | **Problems (`Ctrl+Shift+M`), Git (`Ctrl+Shift+G`), TODOs, Breadcrumbs** |
| **Settings &amp; Keybindings** | Visual JSON/UI | Edit Lua files | **Searchable `Ctrl+,` UI + live Keybindings Editor (`Ctrl+K Ctrl+S`)** |
| **Theming &amp; Chrome** | Rich themes | DIY statusline/tabs | **13 themes (Material Ocean, Nocturne, etc.) + 8 custom icon packs** |
| **Markdown &amp; Folding** | Extensions | Extra setup | **Built-in `:MdPreview`, `:MdOutline`, 2+ line indent &amp; TS folding** |

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Measured Speed

Real measured `--startuptime` on Linux (`nvim --headless --startuptime` with `minimal_core` + `minimal_terminal` + all 26 plugins staged in `opt/`): **`26.394 ms` (`~26.4 ms`)** total startup. Heavy plugins (`nvim-lspconfig`, `nvim-treesitter`, `nvim-cmp`, `conform.nvim`, `gitsigns.nvim`, `nvim-dap`) load **only when opened or triggered**.

<p align="center">
  <img src="assets/readme/speed-meter.svg" alt="Minimal Measured Cold Startup vs Electron IDEs" width="100%" />
</p>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Live Demos

> All demos below use **transparent backgrounds** and Minimal's own **Material Ocean** &amp; **Nocturne** color systems so they blend cleanly on both GitHub Light and Dark themes.

<table>
  <tr>
    <td width="50%" valign="top">
      <p align="center"><strong>Smart Folding, Multi-Cursor &amp; Format-on-Save</strong></p>
      <img src="assets/readme/demo-workspace.gif" alt="Material Ocean Folding and Multi-Cursor Demo" width="100%" />
      <p>Clean <code>▼</code> / <code>▶</code> fold indicators for 2+ line blocks, <code>Ctrl+D</code> synchronized multi-cursor editing, sticky scope breadcrumbs, and instant <code>Ctrl+S</code> formatting.</p>
    </td>
    <td width="50%" valign="top">
      <p align="center"><strong>Search, Git Panel, Vim Toggle &amp; Terminal Tabs</strong></p>
      <img src="assets/readme/demo-palette-terminal.gif" alt="Project Search, Git Panel, Alt+; Vim Mode, and Terminal Drawer Demo" width="100%" />
      <p>Built-in Project Search (<code>Ctrl+Shift+F</code>), Quick Git &amp; Problems panels, instant <code>Alt+;</code> Modal Vim switch, and a clean-chrome Terminal Drawer (<code>Ctrl+&#96;</code>) with unified block-cursor tab rename.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <p align="center"><strong>13 Curated Themes &amp; Searchable Settings UI</strong></p>
      <img src="assets/readme/demo-themes-settings.gif" alt="Material Ocean, Nocturne, Warm Latte, Daylight Themes and Settings Demo" width="100%" />
      <p>Switch live across <strong>Material Ocean</strong>, <strong>Nocturne</strong>, <strong>Warm Latte</strong>, <strong>Daylight</strong>, and 9 more palettes (<code>Ctrl+K Ctrl+T</code>) with a unified cursor setting across editor, sidebar, and inputs (<code>Ctrl+,</code>).</p>
    </td>
    <td width="50%" valign="top">
      <p align="center"><strong>One-Command Install &amp; 26.4ms Boot</strong></p>
      <img src="assets/readme/demo-install-cli.gif" alt="One-Command Install and Instant Boot Demo" width="100%" />
      <p>Zero manual Neovim config: provisions bundled Neovim + Neovide GUI, icons, desktop integration, and all 26 <code>opt/</code> plugins in seconds.</p>
    </td>
  </tr>
</table>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Install

### One-command install &amp; update (recommended)

**Linux (`x86_64` GUI + terminal / `aarch64` terminal fallback, glibc or musl):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
```

**macOS (Apple Silicon / Intel):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui-macos.sh | bash
```

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.ps1 | iex
```

> **Updating Minimal:** Re-running the same one-command installer pulls the latest `main` configuration, syncs all 26 `opt/` plugins, clears stale bytecode cache, and refreshes your launcher. Pass `bash -s -- --update-deps` (Linux/macOS) to refresh cached Neovim/Neovide binaries, or `--clean` (`-Clean` on Windows) for a fresh reset.

After installation, launch from your app menu or run:

```bash
minimal          # Launch Homescreen (Neovide GUI when available, else terminal)
minimal .        # Open current directory workspace
minimal --tui    # Force terminal mode
```

<details>
<summary><strong>Manual, system-Neovim, portable &amp; AppImage builds</strong></summary>

**Linux (system Neovim, auto-detects package manager + LSPs/formatters):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.sh | bash
```

*(Also supports `git clone https://github.com/utkarshIsAProgrammer/minimal.git && cd minimal && bash install.sh`, plus `--clean`, `--doctor`, and `--check`.)*

**Linux (portable bundle, no system Neovim):**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash packaging/build-portable.sh 0.2.0
tar -xzf dist/minimal-0.2.0-linux-x86_64.tar.gz
./minimal-0.2.0-linux-x86_64/minimal
```

**Linux (GUI bundle, manual):**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash packaging/build-gui.sh 0.2.0
tar -xzf dist/minimal-gui-0.2.0-linux-x86_64.tar.gz
./minimal-gui-0.2.0-linux-x86_64/minimal
```

**Linux (AppImage):**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash packaging/build-appimage.sh 0.2.0
chmod +x dist/Minimal-*.AppImage
./dist/Minimal-*.AppImage
```

**Windows (manual clone):**

```powershell
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

</details>

<details>
<summary><strong>Uninstall</strong></summary>

**Linux / macOS:**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.sh | bash -s -- -y
```

*(Or locally: `bash ~/.local/share/minimal-gui/uninstall.sh` or `bash ~/.local/share/minimal/repo/uninstall.sh`)*

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.ps1 | iex
```

</details>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Shortcuts

<p align="center">
  <img src="assets/readme/shortcuts-deck.svg" alt="Minimal VS Code Muscle-Memory Keybindings" width="100%" />
</p>

| Feature | Shortcut / Command | What It Does |
| --- | --- | --- |
| **Quick Open &amp; Palette** | `Ctrl+P` / `Ctrl+Shift+P` | Files, `>` commands, `@` symbols, `:` go-to-line |
| **Project Search &amp; Replace** | `Ctrl+Shift+F` | Ripgrep search with live file preview &amp; modal replace |
| **Problems / Quick Git** | `Ctrl+Shift+M` / `Ctrl+Shift+G` | Workspace diagnostics &amp; git status/hunk actions |
| **Terminal Drawer &amp; Tabs** | <code>Ctrl+&#96;</code> / `Ctrl+Shift+5` | Toggle drawer, split/switch tabs, `minimal file` forwarding |
| **Multi-Cursor &amp; Column Select** | `Ctrl+D` / `Alt+Shift+Arrows` | Add occurrences or rectangular block selection |
| **Smart Folding** | `za` / `zM` / `zR` | Indent &amp; Treesitter folds (2+ line blocks) |
| **LSP, Debug &amp; Tests** | `F12` / `F2` / `:RunNearestTest` | Go-to-def, rename, `Ctrl+.` quick fixes, `.vscode/launch.json` DAP |
| **Markdown Studio** | `:MdPreview` / `:MdOutline` | Live preview, outline, checkbox toggle &amp; table alignment |
| **Settings, Themes &amp; Keybinds** | `Ctrl+,` / `Ctrl+K Ctrl+T` / `Ctrl+K Ctrl+S` | Visual UIs + JSON export/import + VS Code snippet support |
| **Toggle Modal Vim** | `Alt+;` | Switch smoothly between Insert-first &amp; Modal Vim anytime |

Full guides: [Keybindings Cheatsheet](docs/keybindings-cheatsheet.md) · [Migrating from VS Code](docs/migration-from-vscode.md) · [Full Docs](docs/README.md)

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Architecture

Minimal compiles `init.lua` + core modules via `vim.loader` bytecode caching (`luac`), isolates all **26 curated plugins** in `site/pack/plugins/opt/`, and loads language servers, Treesitter parsers, completion, formatting, git hunks, and DAP UI strictly on demand.

<p align="center">
  <img src="assets/readme/architecture-flow.svg" alt="Minimal Lazy Architecture Pipeline" width="100%" />
</p>

### Supported platforms

| Platform | Installer | Runtime &amp; Coverage |
| --- | --- | --- |
| **Linux** | `install-gui.sh` / `install.sh` | `x86_64` (Neovide GUI + terminal) and `aarch64` (terminal), glibc &amp; musl |
| **macOS** | `install-gui-macos.sh` | Apple Silicon (`arm64`) &amp; Intel (`x86_64`), bundled Neovim + Neovide |
| **Windows** | `install.ps1` | Windows 10/11 per-user isolated `%LOCALAPPDATA%` install + ZIP fallback |
| **Packages** | `packaging/` | Prebuilt [GitHub Releases](https://github.com/utkarshIsAProgrammer/minimal/releases), AppImage, Flatpak, `.deb`, `.rpm` |

<p align="center">
  <img src="assets/readme/footer-badge.svg" alt="Minimal — Material Ocean &amp; Nocturne" width="100%" />
</p>
