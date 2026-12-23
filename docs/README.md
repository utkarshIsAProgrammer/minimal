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

**Linux (`x86_64` GUI + terminal / `aarch64` terminal fallback, glibc or musl):**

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

### System install (Linux)

1. Install Neovim 0.10+ (or let the installer fetch it).
2. Run `bash install.sh` (Linux) or `install.ps1` (Windows).
3. Launch with `minimal` (or `NVIM_APPNAME=minimal nvim`).

### Portable bundle (no system Neovim needed)

```bash
bash packaging/build-portable.sh 0.1.0
tar -xzf dist/minimal-0.1.0-linux-x86_64.tar.gz
./minimal-0.1.0-linux-x86_64/minimal
```

### GUI bundle (manual)

```bash
bash packaging/build-gui.sh 0.1.0
tar -xzf dist/minimal-gui-0.1.0-linux-x86_64.tar.gz
./minimal-gui-0.1.0-linux-x86_64/minimal
```

Prefers Neovide GUI when graphics libs present, falls back to terminal.

### AppImage

```bash
bash packaging/build-appimage.sh 0.1.0
./dist/Minimal-0.1.0-x86_64.AppImage
```

### Other packaging

- Flatpak: `packaging/flatpak/com.indiedev.Minimal.yml`
- Debian: `packaging/deb/control`
- RPM: `packaging/minimal.spec`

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

Minimal supports two remote workflows.

### 1. TUI over SSH (recommended for editing remote files)

Install Minimal on the remote server, then SSH in and run:

```bash
ssh user@server
minimal --tui
```

You get the full editor on the remote machine: LSP, Git, commands, themes.
Clipboard works over SSH via OSC52 (automatic when `SSH_TTY` is set).

### 2. SSHFS (GUI, edit remote files locally)

Mount a remote folder locally, then open it in the GUI:

```bash
:SshMount user@host:/remote/path /local/mountpoint
:OpenPath /local/mountpoint
```

Unmount with `:SshUnmount /local/mountpoint`. Requires `sshfs` installed.

### 3. SSH terminal (quick commands)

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

**GUI installer (Linux):** Linux `x86_64` (GUI + terminal) and `aarch64` (terminal), glibc or musl.
**GUI installer (macOS):** Apple Silicon (`arm64`) and Intel (`x86_64`).
**Portable/AppImage:** Linux `x86_64` + `aarch64` (glibc/musl).
**System/Isolated install:** Linux (`install.sh`), Windows (`install.ps1`).

## Supported targets

x86_64 and aarch64. Ubuntu, Debian, Fedora, Arch, openSUSE, Alpine, macOS, Windows 10/11.

## Troubleshooting

- `minimal: command not found` — add `~/.local/bin` to PATH.
- No GUI — graphics libs missing; terminal fallback.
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
