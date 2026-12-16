<p align="center">
  <img src="assets/readme/swiss-hero.svg" alt="Minimal — Fast like Neovim. Familiar like VS Code." width="100%" />
</p>

<p align="center">
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases/tag/v0.3.0-beta.1"><img src="https://img.shields.io/badge/Beta-v0.3.0--beta.1-e0432b?style=flat-square&labelColor=101010" alt="Beta v0.3.0-beta.1" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases/tag/v0.2.0"><img src="https://img.shields.io/badge/Stable-v0.2.0-f2f1ed?style=flat-square&labelColor=101010" alt="Stable v0.2.0" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-f2f1ed?style=flat-square&labelColor=101010" alt="License MIT" /></a>
  <img src="https://img.shields.io/badge/Electron-0%20MB-e0432b?style=flat-square&labelColor=101010" alt="Zero Electron" />
  <img src="https://img.shields.io/badge/Commands-121%20Built%20In-f2f1ed?style=flat-square&labelColor=101010" alt="121 Commands" />
  <img src="https://img.shields.io/badge/Shortcuts-153%20Mapped-f2f1ed?style=flat-square&labelColor=101010" alt="153 Shortcuts" />
</p>

<p align="center">
  <a href="#01--features">01 Features</a> ·
  <a href="#02--visual-tour">02 Visual Tour</a> ·
  <a href="#03--shortcuts--commands">03 Shortcuts</a> ·
  <a href="#04--ten-palettes-live-in-app">04 Themes</a> ·
  <a href="#05--install--update">05 Install</a> ·
  <a href="#06--architecture">06 Architecture</a> ·
  <a href="#07--faq">07 FAQ</a> ·
  <a href="docs/README.md">Docs</a>
</p>

> **[`v0.3.0-beta.1` (Public Beta)](https://github.com/utkarshIsAProgrammer/minimal/releases/tag/v0.3.0-beta.1)** — Early preview of the v0.3.0 release (new 2-column Homescreen, 24h Peak work bar, Spotlight panel motion, scrollable Git & Diff fixes, `:KeybindingsEditor`, and cross-OS `:MinimalUpdate`). Looking for the previous stable build? Download **[`v0.2.0` (Latest Stable)](https://github.com/utkarshIsAProgrammer/minimal/releases/tag/v0.2.0)**. Your personal `~/.config/nvim` is never touched (`NVIM_APPNAME=minimal`).

<p align="center">
  <img src="assets/readme/swiss-figures.svg" alt="3+27 plugins, 121 commands, 153 mapped shortcuts, 95 settings and 10 themes" width="100%" />
</p>

| Need | Heavy IDE (VS Code) | Raw Neovim | **Minimal (`v0.3.0-beta.1`)** |
| :--- | :--- | :--- | :--- |
| **First boot** | Familiar at once | Blank screen, no panels | **2-column Homescreen, tree, tabs & status bar** |
| **Default feel** | Heavy Electron runtime | Fast, requires weeks of Lua | **Neovide GPU speed + pre-wired workflow** |
| **Typing keys** | `Ctrl+S`, `Ctrl+F`, `Ctrl+D` | Modal by default | **Insert-first VS Code keys + optional Vim (`Alt+;`)** |
| **Language intelligence** | Built in | Wire plugins & servers manually | **LSP, formatter, linter & inline diagnostics ready** |
| **Git & code review** | Built in | Plugin by plugin | **Scrollable Git panel, recent commits & `HEAD` diff** |
| **Pre-ship check** | External tasks | Manual scripts | **One-key Ship Check (`Space sc` / `:ShipCheck`)** |
| **Focus & work log** | Extensions required | Not included | **Focus Mode, Pomodoro, Calm Timer & 24h Peak bar** |

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

## `02` — Visual Tour

Real, unedited captures from **Minimal `v0.3.0-beta.1`** running in **Neovide** (`1920×1041` native true colors).

<p align="center">
  <picture>
    <source type="image/webp" srcset="assets/readme/minimal-showcase.webp" />
    <img src="assets/readme/minimal-showcase.gif" alt="Minimal v0.3.0-beta.1 animated reel: Homescreen, Git & Diff panel, Command Palette, Split View LSP diagnostics, and Hex Swatches" width="100%" />
  </picture>
</p>

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="assets/readme/shot-home_dark.webp" alt="Minimal Dark 2-Column Homescreen" width="100%" />
      <p><strong>Fig. 01 — 2-Column Homescreen</strong><br/><sub>Pixel gradient logo, <code>Today</code> 24h Peak bar, Quick Actions, Recent Projects (<code>1..3</code>), session resume (<code>[c]</code>), and async Git badge.</sub></p>
    </td>
    <td width="50%" valign="top">
      <img src="assets/readme/shot-git_diff.webp" alt="Minimal Scrollable Git and Diff Panel" width="100%" />
      <p><strong>Fig. 02 — Git Panel &amp; Scrollable Diff (<code>Ctrl+Shift+G</code>)</strong><br/><sub>Changed/untracked files, centered actions (<code>s/A/c/r/o/d/H</code>), scrollable split diff, and instant <code>Esc</code> close.</sub></p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="assets/readme/shot-palette.webp" alt="Minimal Spotlight Command Palette" width="100%" />
      <p><strong>Fig. 03 — Spotlight Command Palette (<code>Ctrl+Shift+P</code>)</strong><br/><sub>Fuzzy search across all 121 commands (<code>&gt;</code>), MRU files, symbols (<code>@</code>), and lines (<code>:</code>) with key hints.</sub></p>
    </td>
    <td width="50%" valign="top">
      <img src="assets/readme/shot-split_dark.webp" alt="Split View, LSP Completion, and Inline Diagnostics" width="100%" />
      <p><strong>Fig. 04 — Split View, LSP &amp; Inline Diagnostics</strong><br/><sub>Side-by-side code splits, lazy-loaded LSP completion, sticky reference counts, and wrapped inline arrow diagnostics.</sub></p>
    </td>
  </tr>
</table>

<details>
  <summary><strong>Fig. 05 — Code &amp; Live Theme Swatches (Full 1900×1028 Preview)</strong></summary>
  <br/>
  <img src="assets/readme/shot-editor_dark.webp" alt="Minimal Editor with live hex color swatches and rainbow indents" width="100%" />
</details>

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

## `01` — Features

| # | Area | What's built in | Key triggers |
| :-: | :--- | :--- | :--- |
| **`01`** | **Insert first, Vim on demand** | Start typing immediately with VS Code shortcuts. Enable **Modal Vim Mode** in Settings (`Ctrl+,`) to toggle full Normal mode (`Alt+;`) for motions, registers, macros, and text objects. | `Alt+;` `Ctrl+S` `Ctrl+F` |
| **`02`** | **Homescreen, 24h Peak & Night Owl** | Clean 2-column dashboard with Quick Actions (`n/o/c/s/t`), Recent Projects (`1..3` jump), Recent Files, live Git status badge, and a 24-hour **Peak** work progress bar — plus an animated ASCII Night Owl (from [ascii-magic](https://www.ascii-magic.com/ascii/owl-blink)) perched on the right of wide homescreens. | `Ctrl+Alt+H` `:Home` |
| **`03`** | **Spotlight motion & smooth reload** | Floating panels and menus open with fixed-layout Spotlight drop-in, quartic fade, and subtle border gleam (`panelAnimations` / `panelTrailVfx`). `Ctrl+Shift+R` restarts cleanly via a reveal curtain while preserving splits, sidebar width, and terminal height. | `Ctrl+Shift+R` `Ctrl+,` |
| **`04`** | **Multi-cursor & column edit** | Grab next occurrence (`Ctrl+D`), all occurrences (`Ctrl+Shift+L`), drop cursors (`Alt+Click`) with trails across all cursors, delete word across cursors (`Ctrl+Backspace`), or box-select (`Ctrl+Shift+B`). | `Ctrl+D` `Ctrl+Shift+L` `Alt+Click` |
| **`05`** | **LSP, tests & DAP debug** | Jump to definition (`F12` / `Ctrl+Click`), find references (`Shift+F12`), rename across project (`F2`), quick fixes (`Ctrl+.`), project/nearest test runner (`:RunTests`, `Space tn`), and `.vscode/launch.json` DAP debugging (`F5`). | `F12` `F2` `Space tn` |
| **`06`** | **Git panel, diff & Ship Check** | `Ctrl+Shift+G` opens a scrollable Git & commit history panel; stage/unstage, commit, discard, open side-by-side diff vs `HEAD` (`d` or `Space gD`, close with `Esc` or `q`), or run pre-ship checks (`Space sc`). | `Ctrl+Shift+G` `Space gD` `Space sc` |

### Built-In Workflow Tools

- **Navigation & Search:** Fast Open (`Ctrl+Shift+N`), File Outline (`Space oo` / `:Outline`), Project Search with split open + replace preview (`Ctrl+Shift+F`), Open Exact Path (`Ctrl+O`), Drive/Mount Switcher (`Ctrl+K Ctrl+O`), Multi-Buffer live editor (`Alt+E`), and Workspaces (`:WorkspaceAdd`, `:WorkspaceSwitch`).
- **Command Palette (`Ctrl+Shift+P`):** Unified prefix modes — type `>` for commands, `@` for symbols, `:` for line jump, `~` for browse, or fuzzy-search files with MRU ranking.
- **Settings & Keybindings UI:** Configure **95 live options** in `Ctrl+,` (`:OpenSettings`) and rebind any key visually in `Space kk` (`:KeybindingsEditor`).
- **Terminal Drawer (`Ctrl+\``):** Persistent multi-tab terminal (`Alt+N T`, `Ctrl+PgUp` / `Ctrl+PgDn`), auto-synced theme ANSI palette, and `minimal <file>` support that opens files directly back in the active editor.
- **Markdown & Focus:** Live side preview (`Ctrl+K Ctrl+V` / `Alt+P`), checkbox toggle (`Alt+X`), table align (`:MdTableAlign`), Zen Mode (`F11`), Focus Mode (`:FocusMode`), Pomodoro (`Alt+Shift+T` + clickable status-bar timer), Quick Notes (`Space nn`), and Calm Timer (`Space ct`).

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

## `03` — Shortcuts & Commands

The **leader key is `Space`** — every `<leader>` shortcut in the docs and palette means *press Space*. Open the searchable cheatsheet in-app anytime with **`Ctrl+P`** (`:Keybindings`), or rebind keys visually with **`Space kk`** (`:KeybindingsEditor`).

### Essential Keys

| Action | Shortcut | Notes |
| :--- | :--- | :--- |
| Save & format | `Ctrl+S` | Saves current buffer, then runs formatter |
| New / Close tab | `Ctrl+N` / `Ctrl+W` | Creates tab or closes file safely (`Space bd` in Normal) |
| Command Palette | `Ctrl+Shift+P` | Prefix with `>`, `@`, `:`, or `~` |
| Fast Open / Recent | `Ctrl+Shift+N` / `Ctrl+E` | Fuzzy MRU file switcher / Recent files |
| Project Search | `Ctrl+Shift+F` | Live workspace search (`Alt+R` replace one, `Ctrl+R` all) |
| Sidebar Toggle / Focus | `Ctrl+B` / `Ctrl+Shift+E` | Toggle explorer tree / swap focus |
| Terminal Drawer | <code>Ctrl+&#96;</code> | Toggle persistent bottom drawer |
| Git Panel / Diff | `Ctrl+Shift+G` / `Space gD` | Status + commits (`d` for split diff; `Esc` / `q` close) |
| Problems / Ship Check | `Ctrl+Shift+M` / `Space sc` | Workspace diagnostics / Errors + Git + Format + Tests |
| Multi-cursor | `Ctrl+D` / `Ctrl+Shift+L` / `Alt+Click` | Add next / all / click cursor |
| Block Select | `Ctrl+Shift+B` | Column / rectangular selection |
| Go to Def / Refs / Rename | `F12` / `Shift+F12` / `F2` | `Ctrl+Click` also jumps to definition |
| Quick Fix / Hover | `Ctrl+.` / `Alt+H` | Code actions, auto-import, spell fix / Docs popup |
| Themes / Settings / Keys | `Ctrl+K Ctrl+T` / `Ctrl+,` / `Space kk` | Theme picker / 95 Settings / Visual Keybindings Editor |
| Smooth App Reload | `Ctrl+Shift+R` (`:MinimalReload`) | Restarts with transition curtain and restores session |
| Toggle Vim Mode | `Alt+;` (`:ModalVimToggle`) | Requires **Modal Vim Mode** enabled in Settings (`Ctrl+,`) |
| Split Right / Below (Normal) | `Space vs` / `Space hs` (`:SplitRight` / `:SplitBelow`) | Close `Space vc`, only `Space vo`, equalize `Space ve` |

<details>
  <summary><strong>Full User Commands Reference (:Command)</strong></summary>

- **App & Health:** `:Minimal` `:Home` `:MinimalReload` `:MinimalUpdate` `:MinimalCheck` `:MinimalDoctor` `:MinimalProfile` `:MinimalLogs` `:MinimalOnboard` / `:Onboard` `:MinimalLangStatus` `:MinimalDevStack`
- **Files & Workspace:** `:FastOpen` `:QuickOpen` `:OpenPath` `:RecentFiles` `:WorkspaceAdd` `:WorkspaceRemove` `:WorkspaceList` `:WorkspaceSwitch` `:Save` / `:SaveFile` `:SplitRight` `:SplitBelow` `:CloseSplit` `:WindowOnly` `:WindowEqualize` `:SidebarGrow` `:SidebarShrink` `:TabMoveLeft` `:TabMoveRight` `:TabMove` `:BufferMove`
- **Search & Code:** `:ProjectSearch` / `:FindInFiles` `:Grep` `:FindReplace` `:DocumentSymbols` `:Outline` `:Format` / `:FormatDocument` `:DetectIndent` `:GoToDefinition` `:FindReferences` `:HoverDoc` `:CodeAction` `:Rename` `:TSInstallLang` `:NextProblem` `:PrevProblem` `:CycleInlineDiagnosticStyle` `:ToggleInlineDiagnostics` `:SpellToggle` `:ToggleWordWrap` `:ToggleRelativeNumbers` `:ToggleIndentGuides` `:ToggleBreadcrumbs`
- **Git, Run & Debug:** `:GitPanel` `:GitStatus` `:Problems` `:ShipCheck` `:DiffFile` `:GitDiffOff` `:RunFile` `:RunTests` `:RunNearestTest` `:RunNearestTestInline` `:DapStatus`
- **Focus, Markdown & Preferences:** `:FocusMode` `:FocusTask` `:FocusTaskDone` `:FocusTaskClear` `:FocusTimer` `:FocusTimerReset` `:CalmTimer` `:CalmTimerReset` `:StopwatchStart` `:StopwatchPause` `:StopwatchToggle` `:StopwatchReset` `:QuickNotes` `:ZenMode` `:MdPreview` `:MdBrowserPreview` `:MdOutline` `:MdToggleCheckbox` `:MdTableAlign` `:OpenSettings` / `:Settings` `:OpenSettingsJson` `:Keybindings` `:KeybindingsEditor` `:Themes` `:FontSize` `:FontPreset` `:AltShortcuts` `:Bookmark` `:Bookmarks` `:ModalVimToggle` `:AutoSaveToggle` `:SnippetNew` `:SnippetEdit` `:Snippets`

</details>

Full reference: [Keybindings Cheatsheet](docs/keybindings-cheatsheet.md) · [Migrate from VS Code](docs/migration-from-vscode.md) · [Docs Home](docs/README.md)

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

## `04` — Ten Palettes, Live In-App

Switch themes live at any time via **`Ctrl+K Ctrl+T`** (`:Themes`). Icons, statusline, file tree, tabs, Homescreen gradients, and terminal colors update simultaneously with zero restart.

<p align="center">
  <img src="assets/readme/swiss-themes.svg" alt="All 10 built-in Minimal color palettes printed to scale" width="100%" />
</p>

| Theme | ID | Type | Accent | Profile |
| :--- | :--- | :---: | :--- | :--- |
| **Aurora** *(Default)* | `cyberaurora` | Dark | `#00d9ff` | Electric cyan aurora on deep midnight |
| **Material Ocean** | `material_ocean` | Dark | `#2468c8` | Deep blue-black blend with purple & cyan highlights |
| **Nocturne** | `nocturne` | Dark | `#c93048` | Gothic black velvet, mahogany & ruby |
| **Sakura** | `sakura` | Dark | `#c96aee` | Velvet nocturnal plum with cherry neon |
| **Synthwave** | `synthwave` | Dark | `#ff00ff` | 1984 arcade neon fuchsia, cyan & amber |
| **Noctis Bordo** | `bordo` | Dark | `#c93048` | Warm dark rose & roasted umber |
| **Retro Amber** | `retro_crt` | Dark | `#e8b64c` | Mustard, burnt orange, avocado & dusty rose CRT |
| **Daylight** | `daylight` | Light | `#1e5bb8` | High-clarity clean porcelain light |
| **Mint Breeze** | `mint_breeze` | Light | `#0f8b8d` | Airy seafoam porcelain & ocean teal |
| **Noctis Lux** | `noctis_lux` | Light | `#a06a1a` | Warm sunlit amber & teal ink |

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

## `05` — Install & Update

Installed command: **`minimal`** · App name: **`minimal`** · Desktop icon & launcher included on every platform.

### Linux (GUI Bundle — Neovide + Neovim)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
```

> Supports `x86_64` (GUI + terminal) and `aarch64` (terminal/GUI when available), both `glibc` and `musl`. Add `--update-deps` to refresh binaries or `--clean` for a full reset.

### macOS (Apple Silicon & Intel)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui-macos.sh | bash
```

> Creates `~/Applications/Minimal.app` (`com.indiedev.minimal`) with the `minimal.icns` app icon.

### Windows 10 / 11 (PowerShell)

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.ps1 | iex
```

> Isolated per-user install under `%LOCALAPPDATA%` with a Start Menu / Desktop shortcut (`minimal.ico`). No admin required; PowerShell profiles and CMD remain untouched. Pass `-Clean` for a fresh reset.

### Linux Without GUI Bundle (System Neovim 0.10+)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.sh | bash
```

### Build Portable / GUI / AppImage Bundles (`v0.3.0-beta.1`)

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git && cd minimal
bash packaging/build-portable.sh 0.3.0-beta.1   # Portable CLI tarball
bash packaging/build-gui.sh 0.3.0-beta.1        # GUI + Neovide bundle
bash packaging/build-appimage.sh 0.3.0-beta.1   # Linux AppImage
```

Pre-built bundles (including Beta `v0.3.0-beta.1` preview and Stable `v0.2.0`) are published on [GitHub Releases](https://github.com/utkarshIsAProgrammer/minimal/releases).

### First Launch & Update

```bash
minimal                  # Homescreen (GUI if available, else TUI)
minimal .                # Open current folder as workspace
minimal src/main.go      # Open a file rooted at its project
minimal --tui            # Force terminal mode
minimal --gui            # Force Neovide GUI mode
minimal --version        # Show version
```

- **In-app update:** run **`:MinimalUpdate`** (or `Minimal: Update Config & Plugins` from `Ctrl+Shift+P`) to pull updates, refresh plugins, and clear bytecode cache.
- **Uninstall cleanly:** `curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.sh | bash -s -- -y` (Linux/macOS) or `irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.ps1 | iex` (Windows). Your project files are never touched.

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

## `06` — Architecture

Minimal ships **3 core plugins** and **27 optional plugins** that load only when the feature that needs them is invoked — which is how boot stays at ~160 ms while the full editing, LSP and DAP toolchain is bundled.

<p align="center">
  <img src="assets/readme/architecture-flow.svg" alt="Minimal startup architecture flow" width="100%" />
</p>

- **Entry & Isolation:** [config/init.lua](config/init.lua) resolves runtime paths and isolates state via `NVIM_APPNAME=minimal` (`~/.config/minimal`, `~/.local/share/minimal`, `~/.cache/minimal` on Unix; `%LOCALAPPDATA%\minimal*` on Windows).
- **Modular Lua Core (`config/lua/`):**
  - `minimal_core.lua`, `minimal_core_utils.lua`, `minimal_runtime.lua` — bootstrap, reload, `:MinimalUpdate`, shared palette/gradient & diff utilities.
  - `minimal_chrome.lua`, `minimal_statusline.lua`, `minimal_homescreen.lua` — sidebar explorer, tabline, Focus/Pomodoro bar, 2-column Homescreen & 24h Peak tracker.
  - `minimal_ui.lua`, `minimal_ui_state.lua` — Spotlight panel drop-fade, border gleam, reload reveal curtain, toast notifications, focus restoration.
  - `minimal_keys.lua`, `minimal_fresh.lua`, `minimal_pickers.lua` — keymaps, multi-cursor, side-by-side Git diff, Command Palette, `:KeybindingsEditor`.
  - `minimal_panels.lua`, `minimal_features.lua`, `minimal_terminal.lua` — Git panel, Problems, Project Search, Multi-Buffer, Ship Check, Fast Open, Outline, test runners, persistent terminal drawer.
  - `minimal_lsp.lua`, `minimal_diagnostics.lua`, `minimal_folding.lua`, `minimal_markdown.lua` — language tooling, inline/multiline diagnostics, code folding, Markdown workflows.
  - `minimal_prefs.lua`, `minimal_settings.lua`, `minimal_session.lua`, `minimal_themes.lua`, `minimal_icons*.lua` — 95 settings store + UI, session persistence, 10 color themes & dynamic icon packs.

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

## `07` — FAQ

<details>
  <summary><strong>How do splits work? Why didn't <code>Space vs</code> work right away?</strong></summary>

By default, Minimal runs in **Insert-first** mode (`modalVimMode = false`). `Space vs`, `Space hs`, `Space vc`, `Space vo`, and `Space ve` are Normal-mode leader mappings: turn **Modal Vim Mode** on in Settings (`Ctrl+,`), switch to Normal mode (`Alt+;`), focus a code file, and press `Space vs` — or run **View: Split Right** (`:SplitRight`) anytime via `Ctrl+Shift+P`.

</details>

<details>
  <summary><strong>What is Work today / Peak on the Homescreen?</strong></summary>

`Today` shows total active coding time + Pomodoro focus work blocks for the current day against a 24-hour visual bar, alongside your **Best** single session. Break blocks and idle time without an open file are excluded, and totals reset automatically each day.

</details>

<details>
  <summary><strong>How do I configure animations and reload transitions?</strong></summary>

Open Settings (`Ctrl+,`) → Appearance:
- **Panel & Sidebar Motion** (`panelAnimations`): `Instant`, `Subtle Glide`, or `Flowing Spring`.
- **Panel & Sidebar Accent Glow** (`panelTrailVfx`): toggle theme-accent border & separator gleam.
- **Reload Transition** (`reloadAnimation`): toggle the fade curtain across `Ctrl+Shift+R` (`:MinimalReload`).

</details>

<details>
  <summary><strong>Language diagnostics, jump-to-definition, or Git panel look empty.</strong></summary>

- Run `:MinimalLangStatus` or `:MinimalDevStack` inside the editor to verify LSP servers and formatters in your `PATH`.
- Git panel (`Ctrl+Shift+G`) requires `git` in `PATH` inside an initialized repository; side-by-side diff (`d` / `Space gD`) compares against the last commit (`HEAD`).

</details>

<p align="center">
  <img src="assets/readme/swiss-rule.svg" alt="" width="100%" />
</p>

<p align="center">
  <strong>Minimal `v0.3.0-beta.1`</strong> (Latest Stable: <code>v0.2.0</code>) · MIT License · crafted by <strong>indiedev</strong> · <a href="https://github.com/utkarshIsAProgrammer/minimal/issues">Report an Issue</a>
</p>
