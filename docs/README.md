# Minimal — Documentation

Minimal is a VS Code-like editing experience built on Neovim. Insert-first editing,
Ctrl/Alt shortcuts, LSP, formatting, git, debugging, terminal tabs, themes,
snippets, multi-root workspaces, and a visual settings UI.

## Quick start

### One-command GUI bundle (recommended — Linux x86_64)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
minimal
```

Bundles Neovim + Neovide. No system Neovim/Neovide required. Auto-detects
glibc/musl. Creates a `minimal` launcher and desktop entry with the app icon.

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
| `:Problems` | Diagnostics list |
| `:RunNearestTest` | Run nearest test |
| `:SnippetNew` / `:Snippets` | Snippet manager |
| `:WorkspaceAdd` / `:WorkspaceList` | Multi-root workspaces |
| `:Onboard` | Tooling detection |
| `:FocusMode` / `:ZenMode` | Focus / Zen mode |
| `:GitDiffThis` | Diff current file |

## Accessibility

- `workbench.reducedMotion`, `workbench.highContrast`, `workbench.oledBlack`
- `editor.lineSpacing`, screen reader mode, disable Alt shortcuts.

## Further reading

- `docs/migration-from-vscode.md`
- `docs/keybindings-cheatsheet.md`

## Supported platforms

**GUI installer:** Linux x86_64 (glibc or musl).
**Portable/AppImage:** Linux x86_64 + aarch64 (glibc/musl).
**System install:** Linux, macOS (Homebrew), Windows.

## Supported targets

x86_64 and aarch64. Ubuntu, Debian, Fedora, Arch, openSUSE, Alpine, musl/glibc.
GUI installer targets Linux x86_64 (glibc/musl).

## Troubleshooting

- `minimal: command not found` — add `~/.local/bin` to PATH.
- No GUI — graphics libs missing; terminal fallback.
- E486 suppressed automatically.
- Missing LSP — run `:Onboard`.
- Slow first launch — migrates plugins `start/` -> `opt/`.

## Uninstall

```bash
bash ~/.local/share/minimal/repo/uninstall.sh
```
