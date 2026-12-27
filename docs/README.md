# Minimal — Documentation

Minimal is a VS Code-like editing experience built on Neovim. Insert-first editing,
Ctrl/Alt shortcuts, LSP, formatting, git, debugging, terminal tabs, themes,
snippets, multi-root workspaces, and a visual settings UI.

- `QA_SYSTEM.md` — 3-agent QA loop (Tester/Developer/Verifier)
- `TEST_MATRIX.md` — full test checklist
- `ARCHITECTURE.md` — system architecture
- `AGENT_PROMPTS.md` — copy-paste prompts

## Quick start

### One-command GUI bundle (recommended)

**Linux (`x86_64`, glibc or musl) — bundles Neovim + Neovide:**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
minimal
```

**macOS (Intel / Apple Silicon):**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui-macos.sh | bash
minimal
```

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.ps1 | iex
minimal
```

Bundles or installs Neovim + Neovide. Re-running the same command updates Minimal to the latest `main`.

### GUI bundle (manual)

```bash
bash packaging/build-gui.sh 0.1.0
tar -xzf dist/minimal-gui-0.1.0-linux-x86_64.tar.gz
./minimal-gui-0.1.0-linux-x86_64/minimal
```

Always opens in Neovide — there is no terminal frontend.

### AppImage

```bash
bash packaging/build-appimage.sh 0.1.0
./dist/Minimal-0.1.0-x86_64.AppImage
```

### Other packaging

- Debian: `packaging/deb/control`

## Core concepts

- Insert-first: start in insert mode. Alt+; toggles Modal Vim mode.
- Settings: `:Settings` / `Ctrl+,`. Persist to `~/.config/minimal/`.
- Keybindings: `:Keybindings`, `:KeybindingsEditor`.
- Themes: `:ThemePicker` (`Ctrl+K Ctrl+T`).
- Onboarding: `:Onboard` detects LSPs/formatters.
- Crash recovery: auto restore on next launch.
- Lazy plugins: curated plugins live in `opt/`, loaded only when needed (LSP, completion, git signs, DAP, etc. on demand).
- Multiline diagnostics & styles: inline errors at end of affected lines by default; switch to Arrows & Multiline via `:CycleInlineDiagnosticStyle` or `Ctrl+,` → Intelligence.
- Cross-language Go to Definition: `Ctrl+Click` / `F12` jumps into project symbols and stdlib sources (Go, Rust, Python, C/C++, JS/TS, Java `jdt://`).
- Deleted workspace recovery: safely falls back to the nearest surviving parent directory (`~`) with recovery prompts instead of failing `cwd` calls.

## Commands (selection)

| Command | Description |
|---|---|
| `:Save` | Save current file |
| `:Format` | Format document |
| `:QuickOpen` | Quick file open (`Ctrl+P`) |
| `:CommandPalette` | Command palette (`Ctrl+Shift+P`) |
| `:Settings` | Settings UI |
| `:Keybindings` | Shortcuts panel |
| `:KeybindingsEditor` | Editable keybindings |
| `:ThemePicker` | Theme picker |
| `:GitPanel` | Git panel |
| `:Problems` | Diagnostics list (multiline wrapped) |
| `:CycleInlineDiagnosticStyle` | Cycle inline diagnostic style (Arrows / Inline) |
| `:OpenPath` | Open exact path, drive (`C:`/`D:`), `file://`, or UNC path |
| `:SshConnect` / `:Ssh` | Open SSH session in terminal drawer |
| `:SshHosts` | Pick from saved SSH hosts |
| `:SshAddHost` | Save an SSH host |
| `:SshMount` / `:SshUnmount` | Mount/unmount remote folder via SSHFS |
| `:RunNearestTest` | Run nearest test |
| `:SnippetNew` / `:Snippets` | Snippet manager |
| `:WorkspaceAdd` / `:WorkspaceList` | Multi-root workspaces |
| `:Onboard` | Tooling detection |
| `:FocusMode` / `:ZenMode` | Focus / Zen mode |
| `:GitDiffThis` | Diff current file |

## Remote / SSH

Minimal is a GUI-only editor, so remote work happens through the editor itself.

### 1. SSHFS (edit remote files locally)

Mount a remote folder locally, then open it in the GUI:

```bash
:SshMount user@host:/remote/path /local/mountpoint
:OpenPath /local/mountpoint
```

Unmount with `:SshUnmount /local/mountpoint`. Requires `sshfs` installed.

### 2. SSH terminal (quick commands)

Open an SSH session in the integrated terminal drawer:

```vim
:SshConnect user@host
:SshAddHost user@host     " save for reuse
:SshHosts                " pick from saved hosts
```

### Saved hosts

Stored in `~/.config/minimal/ssh_hosts.json`. Edit by hand or via `:SshAddHost` / `:SshRemoveHost`.

## Accessibility

- `workbench.reducedMotion`, `workbench.highContrast`, `workbench.oledBlack`
- `editor.lineSpacing`, screen reader mode, disable Alt shortcuts.

## Further reading

- `docs/migration-from-vscode.md`
- `docs/keybindings-cheatsheet.md`

## Supported platforms

**GUI installer (Linux):** Linux `x86_64`, glibc or musl. Neovide is bundled — Minimal always opens as a GUI window.
**GUI installer (macOS):** Apple Silicon (`arm64`) and Intel (`x86_64`).
**Portable/AppImage:** Linux `x86_64` (glibc/musl).
**Windows:** `install.ps1` (GUI shortcut via Neovide).

## Supported targets

x86_64 and aarch64. Ubuntu, Debian, Fedora, Arch, openSUSE, Alpine, macOS, Windows 10/11.

## Troubleshooting

- `minimal: command not found` — add `~/.local/bin` to PATH.
- No window opens — install OpenGL/Vulkan drivers; Minimal has no terminal fallback.
- E486 suppressed automatically.
- Missing LSP — run `:Onboard`.
- Slow first launch — first run builds Neovim Lua bytecode cache (`luac`).

## Uninstall

**Linux / macOS:**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.sh | bash -s -- -y
```

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.ps1 | iex
```
