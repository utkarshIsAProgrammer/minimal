<p align="center">
  <img src="assets/readme/swiss-hero.svg" alt="Minimal — A Neovim distribution with VS Code-style keys." width="100%" />
</p>

<p align="center">
  <a href="https://getminimal.vercel.app"><img src="https://img.shields.io/badge/Docs-getminimal.vercel.app-e0432b?style=flat-square&labelColor=101010" alt="Documentation Website" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases/tag/v0.3.0-beta.1"><img src="https://img.shields.io/badge/Beta-v0.3.0--beta.1-e0432b?style=flat-square&labelColor=101010" alt="Beta v0.3.0-beta.1" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases/tag/v0.2.0"><img src="https://img.shields.io/badge/Stable-v0.2.0-f2f1ed?style=flat-square&labelColor=101010" alt="Stable v0.2.0" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-f2f1ed?style=flat-square&labelColor=101010" alt="License MIT" /></a>
</p>

<p align="center">
  <a href="https://getminimal.vercel.app">Website</a> ·
  <a href="https://getminimal.vercel.app/docs/">Full Docs</a> ·
  <a href="#features">Features</a> ·
  <a href="#themes">Themes</a> ·
  <a href="#install">Install</a> ·
  <a href="#shortcuts">Shortcuts</a> ·
  <a href="#architecture">Architecture</a>
</p>

**Minimal** is a GUI-first Neovim distribution bundled with Neovide. It gives you VS Code-style keys, 11 live color themes, built-in Git/diff/LSP/terminal workflows, a visual settings UI, and complete config isolation (`NVIM_APPNAME=minimal`) — your existing `~/.config/nvim` is never touched.

| Metric | Value |
| :--- | :--- |
| **Boot time** | **~22 ms** (measured after startup settles) |
| **Built-in themes** | **11** (8 dark, 3 light, live switching) |
| **Plugins** | **3 core + 27 optional** (lazy-loaded on demand) |
| **Settings UI** | **83 visual options** (no Lua editing required) |
| **Commands** | **130 registered commands** |
| **Config path** | Isolated (`~/.config/minimal` / `NVIM_APPNAME=minimal`) |

Full documentation, theme galleries, interactive demos, comparison, and changelog live at **[getminimal.vercel.app](https://getminimal.vercel.app)**.

---

## Showcase

<p align="center">
  <picture>
    <source type="image/webp" srcset="assets/readme/minimal-showcase.webp" />
    <img src="assets/readme/minimal-showcase.gif" alt="Minimal animated showcase" width="100%" />
  </picture>
</p>

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="assets/readme/shot-home_dark.webp" alt="Minimal 2-column Homescreen" width="100%" />
      <p><strong>Homescreen</strong><br/><sub>Recent projects, quick actions, session resume, boot time, daily coding tracker, and async Git badge.</sub></p>
    </td>
    <td width="50%" valign="top">
      <img src="assets/readme/shot-git_diff.webp" alt="Git panel and split diff" width="100%" />
      <p><strong>Git Panel &amp; Split Diff (<code>Ctrl+Shift+G</code>)</strong><br/><sub>Stage, commit, push/pull, untracked files, and scrollable side-by-side diffs.</sub></p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="assets/readme/shot-palette.webp" alt="Command Palette" width="100%" />
      <p><strong>Command Palette (<code>Ctrl+Shift+P</code>)</strong><br/><sub>Fuzzy search commands (<code>&gt;</code>), files, symbols (<code>@</code>), and lines (<code>:</code>).</sub></p>
    </td>
    <td width="50%" valign="top">
      <img src="assets/readme/shot-split_dark.webp" alt="Split view with LSP and diagnostics" width="100%" />
      <p><strong>Split View &amp; LSP Diagnostics</strong><br/><sub>Lazy-loaded LSP completion, inline/virtual-line diagnostics, and side-by-side editing.</sub></p>
    </td>
  </tr>
</table>

<details>
  <summary><strong>Editor &amp; Live Color Swatches Preview</strong></summary>
  <br/>
  <img src="assets/readme/shot-editor_dark.webp" alt="Minimal editor with live hex color swatches and indent guides" width="100%" />
</details>

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

## Features

- **Insert-first VS Code keys** — `Ctrl+S`, `Ctrl+P`, `Ctrl+Shift+P`, `Ctrl+D`, `Alt+Click`, `F12`, `F2`, `Ctrl+.` work immediately. Opt-in modal Vim mode via **Settings → Modal Vim Mode** (`Alt+;` toggle).
- **Command Hub (`Alt+Space` / `:Pill`)** — unified launcher for themes, settings, Git, search, shortcuts, TODOs, terminal, sidebar, and app actions.
- **Highlighted Comments** — optional (`Settings → Appearance → Highlighted Comments`, off by default). Turns standalone comments into frosted full-line cards with left accent bars (`▎` / `┃`), block-comment corners (`└` / `┗─`), section header rules, and callout badges (`TODO`, `FIXME`, `BUG`, `WARN`, `HACK`, `NOTE`, `INFO`, `PERF`, `SAFETY`). Zero cost when off; viewport-only (`~0.2 ms`) when on.
- **Auto-bootstrap for language tools** — automatically detects and helps install missing LSP servers and formatters.
- **Git & Ship Check** — integrated Git status, commit log, split diff (`Ctrl+Shift+G`), Problems panel (`Ctrl+Shift+M`), and `:ShipCheck` pre-flight check.
- **Integrated Terminal Drawer** — persistent multi-tab terminal (`Ctrl+\``) with pure Bash/Zsh profile handling and theme color sync.
- **SSH / Remote** — host management (`:SshConnect`, `:SshAddHost`), SSHFS mount/unmount (`:SshMount`, `:SshUnmount`), and OSC52 clipboard.
- **Focus & Markdown** — Pomodoro timer, stopwatch, quick notes scratchpad, live Markdown preview, table alignment, and checkbox toggles.
- **Zero-config Settings & Keybindings UI** — 83 visual settings (`Ctrl+,`) and interactive keybinding editor (`:KeybindingsEditor`).
- **Live Theme & Font Pickers** — live preview with automatic restore on cancel (`Ctrl+K Ctrl+T` / `:FontPreset`).
- **Fast saves** — per-buffer formatter availability caching avoids synchronous formatter delays when no formatter is installed.

---

## Themes

Switch live with **`Ctrl+K Ctrl+T`** (`:Themes`). All 11 built-in palettes sync across editor, explorer, tabs, statusline, Homescreen, and terminal ANSI colors.

<p align="center">
  <img src="assets/readme/swiss-themes.svg" alt="All 11 built-in Minimal color palettes" width="100%" />
</p>

| Theme | ID | Mode |
| :--- | :--- | :---: |
| Aurora *(Default)* | `cyberaurora` | Dark |
| Cosmos | `cosmos` | Dark |
| Material Ocean | `material_ocean` | Dark |
| Nocturne | `nocturne` | Dark |
| Sakura | `sakura` | Dark |
| Synthwave | `synthwave` | Dark |
| Noctis Bordo | `bordo` | Dark |
| Retro Amber | `retro_crt` | Dark |
| Daylight | `daylight` | Light |
| Mint Breeze | `mint_breeze` | Light |
| Noctis Lux | `noctis_lux` | Light |

Live screenshots for all 11 themes: **[getminimal.vercel.app/themes.html](https://getminimal.vercel.app/themes.html)**

---

## Install

### Linux (GUI Bundle — Neovide + Neovim)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
```

Supports `glibc` and `musl`. Add `--update-deps` to refresh binaries or `--clean` for a fresh install.

### macOS (Apple Silicon & Intel)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui-macos.sh | bash
```

Creates `~/Applications/Minimal.app`.

### Windows 10 / 11 (PowerShell)

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.ps1 | iex
```

Per-user install under `%LOCALAPPDATA%`, no admin required. Pass `-Clean` for a fresh install.

### Usage & Updates

```bash
minimal               # Open Minimal GUI
minimal .             # Open current folder as workspace
minimal src/main.go   # Open file rooted at its project
minimal --version     # Show version
```

- **Update:** run `:MinimalUpdate` inside the editor.
- **Health check:** run `:MinimalDoctor` or `:MinimalLangStatus`.
- **Uninstall:** `curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.sh | bash -s -- -y` (Linux/macOS) or `irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.ps1 | iex` (Windows).

---

## Shortcuts

Full searchable list: **[getminimal.vercel.app/docs/keybinds.html](https://getminimal.vercel.app/docs/keybinds.html)**

| Action | Shortcut |
| :--- | :--- |
| Save & format | `Ctrl+S` |
| New / Close tab | `Ctrl+N` / `Ctrl+W` |
| Command Palette | `Ctrl+Shift+P` |
| Command Hub (Pill) | `Alt+Space` / `:Pill` |
| Fast Open / Recent Files | `Ctrl+Shift+N` / `Ctrl+E` |
| Project Search | `Ctrl+Shift+F` |
| Sidebar Toggle / Focus | `Ctrl+B` / `Ctrl+Shift+E` |
| Terminal Drawer | <code>Ctrl+&#96;</code> |
| Git Panel / Problems | `Ctrl+Shift+G` / `Ctrl+Shift+M` |
| Go to Definition / References / Rename | `F12` / `Shift+F12` / `F2` |
| Quick Fix / Hover | `Ctrl+.` / `Alt+H` |
| Multi-cursor | `Ctrl+D` / `Ctrl+Shift+L` / `Alt+Click` |
| Themes / Settings / Keys | `Ctrl+K Ctrl+T` / `Ctrl+,` / `:KeybindingsEditor` |
| Reload App | `Ctrl+Shift+R` (`:MinimalReload`) |
| Toggle Vim Mode | `Alt+;` (`:ModalVimToggle`) |

Leader key is `\` (Space is an alias in Normal mode). On the Homescreen, `:` opens the command line in any mode.

---

## Architecture

<p align="center">
  <img src="assets/readme/architecture-flow.svg" alt="Minimal lazy runtime architecture flow" width="100%" />
</p>

37 Lua modules in `config/lua/` (with **3 core + 27 optional** lazy-loaded plugins in `config/plugins.json`):

- `minimal_core.lua`, `minimal_core_utils.lua`, `minimal_runtime.lua` — bootstrap, reload, updates, shared utilities
- `minimal_chrome.lua`, `minimal_statusline.lua`, `minimal_homescreen.lua` — explorer, tabline, statusline, Homescreen & tracker
- `minimal_ui.lua`, `minimal_ui_state.lua` — float animations, reload curtain, toasts, focus handling
- `minimal_keys.lua`, `minimal_fresh.lua`, `minimal_pickers.lua` — keymaps, multi-cursor, diff, palettes, keybindings editor
- `minimal_panels.lua`, `minimal_features.lua`, `minimal_terminal.lua` — Git, Problems, Search, Ship Check, terminal drawer
- `minimal_lsp.lua`, `minimal_diagnostics.lua`, `minimal_folding.lua`, `minimal_markdown.lua`, `minimal_comments.lua` — language tooling, diagnostics, folding, Markdown, optional Highlighted Comments engine
- `minimal_prefs.lua`, `minimal_settings.lua`, `minimal_session.lua`, `minimal_themes.lua`, `minimal_icons*.lua` — 83 settings, session restore, 11 themes, icon packs

---

## Documentation

- **Website & full docs:** [getminimal.vercel.app](https://getminimal.vercel.app)
- **Getting started:** [getminimal.vercel.app/docs/getting-started.html](https://getminimal.vercel.app/docs/getting-started.html)
- **Features:** [getminimal.vercel.app/docs/features.html](https://getminimal.vercel.app/docs/features.html)
- **Commands:** [getminimal.vercel.app/docs/commands.html](https://getminimal.vercel.app/docs/commands.html)
- **Settings:** [getminimal.vercel.app/docs/settings.html](https://getminimal.vercel.app/docs/settings.html)
- **Changelog:** [getminimal.vercel.app/docs/changelog.html](https://getminimal.vercel.app/docs/changelog.html)
- **In-repo docs:** [docs/README.md](docs/README.md) · [docs/comparison.md](docs/comparison.md) · [docs/keybindings-cheatsheet.md](docs/keybindings-cheatsheet.md)

---

## License

MIT — crafted by **indiedev** · [Issues](https://github.com/utkarshIsAProgrammer/minimal/issues)
