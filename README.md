<p align="center">
  <img src="assets/readme/hero-banner.svg" alt="Minimal — The Fluent, Modeless Code Editor" width="100%" />
</p>

<p align="center">
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases"><img src="https://img.shields.io/github/v/release/utkarshIsAProgrammer/minimal?style=for-the-badge&color=6e98cf&labelColor=131922" alt="Release" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/blob/main/LICENSE"><img src="https://img.shields.io/github/license/utkarshIsAProgrammer/minimal?style=for-the-badge&color=70b0a3&labelColor=131922" alt="License" /></a>
  <img src="https://img.shields.io/badge/Neovim-0.10%2B-9e8ec7?style=for-the-badge&labelColor=131922" alt="Neovim 0.10+" />
  <img src="https://img.shields.io/badge/Platforms-Linux%20%7C%20macOS%20%7C%20Windows-cfa56b?style=for-the-badge&labelColor=131922" alt="Platforms" />
</p>

<p align="center">
  <a href="#install">Install &amp; Update</a> ·
  <a href="#live-demos">Live Demos</a> ·
  <a href="#shortcuts">Shortcuts</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="docs/README.md">Docs</a>
</p>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Why Minimal

Minimal brings **VS Code muscle memory** and a calm, distraction-free studio UI to a **fast Neovim Lua engine** — starting in **Insert mode by default**, bundling **Neovide GUI + terminal fallback**, and lazy-loading **26 curated plugins** cleanly from `opt/`.

<p align="center">
  <img src="assets/readme/feature-showcase.svg" alt="Minimal Key Capabilities" width="100%" />
</p>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Live Demos

<table>
  <tr>
    <td width="50%" valign="top">
      <p align="center"><strong>Smart Indent Folding &amp; Multi-Cursor</strong></p>
      <img src="assets/readme/demo-workspace.gif" alt="Smart Folding and Multi-Cursor Demo" width="100%" />
      <p>Clean <code>▼</code> / <code>▶</code> fold indicators for 2+ line blocks, <code>Ctrl+D</code> synchronized multi-cursor editing, and instant format-on-save feedback.</p>
    </td>
    <td width="50%" valign="top">
      <p align="center"><strong>Command Palette &amp; Integrated Terminal Tabs</strong></p>
      <img src="assets/readme/demo-palette-terminal.gif" alt="Command Palette and Integrated Terminal Demo" width="100%" />
      <p>Glass floating picker (<code>Ctrl+P</code> / <code>Ctrl+Shift+P</code>), distraction-free terminal drawer with clean top separator, and unified block cursor across inputs.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <p align="center"><strong>Curated Non-Neon Themes &amp; Settings UI</strong></p>
      <img src="assets/readme/demo-themes-settings.gif" alt="Non-Neon Theme Gallery and Settings UI Demo" width="100%" />
      <p>Switch effortlessly between calm dark and light palettes (<code>Ctrl+K Ctrl+T</code>) and searchable settings (<code>Ctrl+,</code>) persisted in JSON.</p>
    </td>
    <td width="50%" valign="top">
      <p align="center"><strong>One-Command Install &amp; ~20ms Launch</strong></p>
      <img src="assets/readme/demo-install-cli.gif" alt="One-Command Install and Instant Boot Demo" width="100%" />
      <p>Provision bundled Neovim, Neovide, icons, desktop integration, and all 26 <code>opt/</code> plugins in seconds — zero manual dotfiles setup.</p>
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

After installation, launch from your application menu or run:

```bash
minimal          # Launch Homescreen (GUI when available, else terminal)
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
  <img src="assets/readme/shortcuts-deck.svg" alt="Essential Minimal Keybindings" width="100%" />
</p>

| Action | Shortcut | Notes |
| --- | --- | --- |
| Quick Open | `Ctrl+P` | Files, `>` commands, `@` symbols, `:` lines |
| Command Palette | `Ctrl+Shift+P` | Searchable action runner |
| Save &amp; Format | `Ctrl+S` | Auto-imports + `conform.nvim` formatting |
| Multi-Cursor | `Ctrl+D` / `Ctrl+Shift+L` | Next occurrence / all occurrences |
| Code Folding | `za` / `zM` / `zR` | Indent &amp; Treesitter folds (2+ line blocks) |
| Toggle Sidebar / Terminal | `Ctrl+B` / <code>Ctrl+&#96;</code> | Smart Esc closes panels cleanly |
| Go to Definition / Rename | `F12` / `F2` | `Shift+F12` for references, `Ctrl+.` code actions |
| Settings &amp; Themes | `Ctrl+,` / `Ctrl+K Ctrl+T` | Visual pickers with live preview |
| Toggle Modal Vim Mode | `Alt+;` | Switch smoothly between Modeless &amp; Vim |

Full references: [Keybindings Cheatsheet](docs/keybindings-cheatsheet.md) · [Migrating from VS Code](docs/migration-from-vscode.md)

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Architecture

Minimal compiles `init.lua` + core modules via `vim.loader` bytecode caching (`luac`), keeps all **26 curated plugins** inside `site/pack/plugins/opt/`, and loads heavy features (LSP, completion, Treesitter, formatting, git hunks, DAP debugging) strictly on demand.

<p align="center">
  <img src="assets/readme/architecture-flow.svg" alt="Minimal Lazy Runtime Architecture" width="100%" />
</p>

### Supported platforms

| Platform | Method | Runtime &amp; Coverage |
| --- | --- | --- |
| **Linux** | `install-gui.sh` / `install.sh` | `x86_64` (Neovide GUI + terminal) and `aarch64` (terminal), glibc &amp; musl |
| **macOS** | `install-gui-macos.sh` | Apple Silicon (`arm64`) &amp; Intel (`x86_64`), bundled Neovim + Neovide |
| **Windows** | `install.ps1` | Windows 10/11 per-user isolated `%LOCALAPPDATA%` install + shortcuts |
| **Packages** | `packaging/` | Portable `.tar.gz`, AppImage, Flatpak, `.deb`, `.rpm` specs |

### Troubleshooting

* `minimal: command not found` — ensure `~/.local/bin` is on your `PATH`.
* **No GUI window** — missing graphics libs (`libGL` / `libEGL` / `libvulkan`) fall back cleanly to terminal mode; force anytime with `minimal --tui`.
* **Missing LSP / formatter** — run `:Onboard` inside Minimal to detect and configure language tooling.
* **More documentation** — see [docs/README.md](docs/README.md).

<p align="center">
  <img src="assets/readme/footer-badge.svg" alt="Minimal — Built on Neovim 0.10+" width="100%" />
</p>
