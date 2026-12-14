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
  <a href="#contributing--support">Support</a> ·
  <a href="docs/README.md">Docs</a>
</p>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Why Switch to Minimal

Most editors force a compromise: **VS Code / Electron IDEs** give you familiar panels, multi-cursor, and zero-setup UI at the cost of gigabytes of RAM and multi-second startup; **raw Neovim** gives you speed, yet demands weeks of Lua config before you get a file tree, LSPs, debugger, Settings UI, or normal copy/paste shortcuts.

**Minimal is an insert-first, Neovim 0.10+ code editor that feels familiar from the first keystroke — without giving up native speed.**

Minimal fits developers who:

- Want **VS Code muscle memory** (`Ctrl+S`, `Ctrl+F`, `Ctrl+D`, `Ctrl+O`, `Ctrl+Shift+F`, `Ctrl+,`) without Electron RAM usage.
- Like **Neovim's speed** (`Alt+;` switches into full Modal Vim anytime) without maintaining hundreds of lines of Lua.
- Open files straight from **any OS file manager, terminal, or drive (`C:`, `D:`, `E:`, mounts, `~/`, exact paths)** into a clean workspace automatically.
- Work in an **isolated install (`NVIM_APPNAME=minimal`)** that never touches your existing `~/.config/nvim`.

<p align="center">
  <img src="assets/readme/feature-showcase.svg" alt="Minimal Complete Feature Bento" width="100%" />
</p>

### What Makes Developers Migrate

| Capability | Electron / VS Code | Raw Neovim | **Minimal** |
| --- | --- | --- | --- |
| **Editing Model** | Modeless only | Modal Vim by default | **Insert-first by default + `Alt+;` Modal Vim toggle** |
| **Cold Startup** | `1,200–2,500+ ms` | Fast if manually tuned | **`~26.4 ms` measured** (`vim.loader` + 30 `opt/` lazy plugins) |
| **Files, Drives &amp; Exact Paths** | Heavy file dialogs | `:e` + manual cwd tweaks | **`Ctrl+O` / `:OpenPath` exact paths + `Ctrl+K Ctrl+O` multi-drive (`C:`, `D:`, `/`) switcher** |
| **Navigation &amp; Project Search** | Built-in | Requires telescope/fzf setup | **Command Palette (`Ctrl+Shift+P`), Symbols (`Ctrl+Shift+O`), Project Search (`Ctrl+Shift+F`)** |
| **Debugging &amp; Tests** | Built-in GUI | Manual `nvim-dap` Lua config | **Built-in DAP + DAP UI adapters (lazy `opt/`) + `.vscode/launch.json` load + `:RunNearestTest` / `:RunFile` / `:Onboard`** |
| **Git, Problems &amp; Terminal** | Built-in UI | Plugin-by-plugin wiring | **Quick Git (`Ctrl+Shift+G`), Problems (`Ctrl+Shift+M`), TODOs, Terminal Tabs (`Ctrl+&#96;`)** |
| **Settings &amp; Keybindings** | Visual JSON/UI | Edit Lua files | **Searchable `Ctrl+,` UI (86 options) + Keybindings Editor (`\kk` / `:KeybindingsEditor`)** |
| **Themes, Icons &amp; Markdown** | Rich extensions | DIY statusline/preview | **13 themes, 8 icon packs, `:MdPreview`, `:MdOutline`, 2+ line indent &amp; TS folding** |

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Measured Speed

Real measured `--startuptime` on Linux (`nvim --headless --startuptime` with `minimal_core` + `minimal_terminal` + all 30 plugins staged in `opt/` (26 core set measured before DAP plugins were added; DAP stays dormant in `opt/` until triggered)): **`26.394 ms` (`~26.4 ms`)** total startup. Heavy components (`nvim-lspconfig`, `nvim-treesitter`, `nvim-cmp`, `conform.nvim`, `gitsigns.nvim`, `nvim-dap`) stay dormant in `opt/` until triggered, so opening files externally or switching projects stays snappy.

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
      <p>Built-in Project Search (<code>Ctrl+Shift+F</code>), Quick Git &amp; Problems panels, instant <code>Alt+;</code> Modal Vim switch, and a clean-chrome Terminal Drawer (<code>Ctrl+&#96;</code>) with tab rename.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <p align="center"><strong>13 Curated Themes &amp; Searchable Settings UI</strong></p>
      <img src="assets/readme/demo-themes-settings.gif" alt="Material Ocean, Nocturne, Warm Latte, Daylight Themes and Settings Demo" width="100%" />
      <p>Switch live across <strong>Material Ocean</strong>, <strong>Nocturne</strong>, <strong>Warm Latte</strong>, <strong>Daylight</strong>, and 9 more palettes (<code>Ctrl+K Ctrl+T</code>) with 86 live-synced options in <code>Ctrl+,</code>.</p>
    </td>
    <td width="50%" valign="top">
      <p align="center"><strong>One-Command Install &amp; 26.4ms Boot</strong></p>
      <img src="assets/readme/demo-install-cli.gif" alt="One-Command Install and Instant Boot Demo" width="100%" />
      <p>Zero manual Neovim config: provisions bundled Neovim + Neovide GUI, icons, desktop integration, and all 30 <code>opt/</code> plugins in seconds.</p>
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

> **Updating Minimal:** Run **`:MinimalUpdate`** right inside the editor (syncs latest config, plugins, and clears bytecode cache) or re-run the installer above. Pass `bash -s -- --update-deps` (Linux/macOS) to refresh cached Neovim/Neovide binaries, or `--clean` (`-Clean` on Windows) for a fresh reset.

### Getting Started

Launch Minimal from your app menu, right-click **"Open with Minimal"** in your file manager, or run in your terminal:

```bash
minimal                  # Launch Homescreen (Neovide GUI when available, else terminal)
minimal .                # Open current directory workspace
minimal src/main.go      # Open a specific file directly in its project root
minimal --tui            # Force terminal mode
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
| **Command Palette &amp; Quick Open** | `Ctrl+Shift+P` / `Ctrl+P` | `Ctrl+Shift+P` for Palette (`>` cmds, `@` symbols, `:` line); `Ctrl+P` for Shortcuts Panel |
| **Open Exact Path / Multi-Drive Folder** | `Ctrl+O` / `Ctrl+K Ctrl+O` | Paste or browse any exact path (`/path`, `~/`, `D:\...`, `file://`) or switch PC drives (`C:`, `D:`, `E:`) |
| **Sidebar Explorer &amp; Focus** | `Ctrl+B` / `Ctrl+Shift+E` | Toggle sidebar explorer (`Ctrl+B`) or switch focus between Editor and Sidebar (`Ctrl+Shift+E`) |
| **Project Search &amp; Replace** | `Ctrl+Shift+F` | Ripgrep search with live file preview, split-open (`Ctrl+Shift+Enter`), replace one (`Alt+R`) and replace all (`Ctrl+R`) |
| **Problems / Quick Git** | `Ctrl+Shift+M` / `Ctrl+Shift+G` | Workspace diagnostics &amp; git stage, stage all (`A`), commit and discard |
| **Terminal Drawer &amp; Tabs** | <code>Ctrl+&#96;</code> / `Ctrl+J` / `Alt+N T` | Toggle terminal drawer, open new tab (`Ctrl+PgUp`/`PgDn` to switch), `minimal file` forwarding |
| **Multi-Cursor &amp; Column Select** | `Ctrl+D` / `Alt+Click` / `Ctrl+Shift+B` | Add occurrences (`Ctrl+Shift+L` for all), click-add cursors, or rectangular block selection |
| **Smart Folding** | `Ctrl+Shift+[` / `]` or `za` / `zM` / `zR` | 2+ line indent &amp; Treesitter folds across all modes |
| **LSP, Debug &amp; Tests** | `Ctrl+Click` / `F12` / `F2` | Cross-language Go-to-def (incl. stdlib), multiline diagnostics (`:CycleInlineDiagnosticStyle`), rename, `Ctrl+.`, DAP |
| **Markdown Studio** | `Ctrl+K Ctrl+V` / `:MdPreview` | Live Markdown preview, outline (`Alt+M`), checkbox toggle (`Alt+X`) &amp; table alignment |
| **Settings, Themes &amp; Keybinds** | `Ctrl+,` / `Ctrl+K Ctrl+T` / `\kk` | Searchable Settings UI, 13 Color Themes, live Keybindings Editor (`:KeybindingsEditor`) |
| **Split View** | `Leader+vs` / `Leader+hs` / `Leader+vc` / `Leader+vo` / `Leader+ve` | Split right or below, close a split, only this split, equalize splits. Native `Ctrl+W` window keys work in Normal mode |
| **Next / Previous Problem** | `]d` / `[d` | Jump to the next or previous diagnostic |
| **Close File** | `Leader+bd` / `Ctrl+W` (Insert, Visual, Select) | Close the active file or tab |
| **Toggle Modal Vim** | `Alt+;` | Switch smoothly between Insert-first &amp; Modal Vim anytime |

> Tip: Some desktop environments reserve specific `Alt` chords — run `:AltShortcuts` or toggle **Disable Alt Shortcuts** in `Ctrl+,`.

Full guides: [Keybindings Cheatsheet](docs/keybindings-cheatsheet.md) · [Migrating from VS Code](docs/migration-from-vscode.md) · [Full Docs](docs/README.md)

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Architecture

Minimal compiles `init.lua` + core modules via `vim.loader` bytecode caching (`luac`), isolates all **26 curated plugins** in `site/pack/plugins/opt/`, and defers LSPs, Treesitter parsers, `nvim-cmp`, `conform.nvim`, `gitsigns.nvim`, and `nvim-dap` until triggered — keeping cold boot fast and external file opening responsive.

<p align="center">
  <img src="assets/readme/architecture-flow.svg" alt="Minimal Lazy Architecture Pipeline" width="100%" />
</p>

### Supported platforms

| Platform | Installer | Runtime &amp; Coverage |
| --- | --- | --- |
| **Linux** | `install-gui.sh` / `install.sh` | `x86_64` (Neovide GUI + terminal) and `aarch64` (terminal), glibc &amp; musl |
| **macOS** | `install-gui-macos.sh` | Apple Silicon (`arm64`) &amp; Intel (`x86_64`), bundled Neovim + Neovide |
| **Windows** | `install.ps1` | Windows 10/11 per-user isolated `%LOCALAPPDATA%` install + ZIP fallback |
| **Packages** | `packaging/` | [GitHub Releases](https://github.com/utkarshIsAProgrammer/minimal/releases), AppImage, Flatpak, `.deb`, `.rpm` |

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Contributing &amp; Support

- **Docs &amp; Health Check:** Run `minimal` → `:MinimalCheck` (or `bash install.sh --doctor`), and browse [docs/README.md](docs/README.md).
- **Reporting Bugs:** Open an [issue](https://github.com/utkarshIsAProgrammer/minimal/issues) with your OS/architecture, install method, exact command/action, expected vs actual behavior, and relevant error output.
- **Pull Requests:** Keep changes focused, preserve lazy `opt/` startup performance, test across TUI/GUI paths, and update docs when behavior or shortcuts change. Licensed under the [MIT License](LICENSE).

<p align="center">
  <img src="assets/readme/footer-badge.svg" alt="Minimal — Material Ocean &amp; Nocturne" width="100%" />
</p>
