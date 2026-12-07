# Minimal — Documentation

Minimal is a VS Code-like editing experience built on Neovim. It keeps Neovim's
speed and power while providing modeless insert-first editing, Ctrl/Alt
shortcuts, LSP, formatting, git, debugging, terminal tabs, themes, snippets,
multi-root workspaces, and a visual settings UI.

## Quick start

### System install (Linux/macOS)

1. Install Neovim 0.10+ (or let the installer fetch it).
2. Run the installer: `bash install.sh` (Linux) or `install.ps1` (Windows).
3. Launch with `minimal` (or `NVIM_APPNAME=minimal nvim`).

### Portable bundle (no system Neovim needed)

```bash
bash packaging/build-portable.sh 0.1.0
tar -xzf dist/minimal-0.1.0-linux-x86_64.tar.gz
./minimal-0.1.0-linux-x86_64/minimal
```

Bundles a pinned Neovim (glibc + musl, x86_64 + aarch64). Runs on Ubuntu,
Debian, Fedora, Arch, openSUSE, Alpine, and most Linux distros.

### GUI bundle (Neovim + Neovide, no separate install)

```bash
bash packaging/build-gui.sh 0.1.0
tar -xzf dist/minimal-gui-0.1.0-linux-x86_64.tar.gz
./minimal-gui-0.1.0-linux-x86_64/minimal
```

Prefers the Neovide GUI when graphics libs are present, falls back to terminal
mode otherwise.

### AppImage

```bash
bash packaging/build-appimage.sh 0.1.0
./dist/Minimal-0.1.0-x86_64.AppImage
```

## Core concepts

- **Insert-first**: you start in insert mode. Press `Alt+;` to toggle Modal Vim
  Mode (stable, not experimental).
- **Settings**: `:Settings` (or `:Preferences` / `Ctrl+,`) opens the settings UI.
  Changes persist to `~/.config/minimal/` preferences.
- **Settings JSON escape hatch**: `:OpenSettingsJson`.
- **Keybindings**: `:Keybindings` opens the shortcuts panel; `:KeybindingsEditor`
  opens the editable keybindings editor (search, rebind, reset, export/import).
- **Themes**: `:ThemePicker` (`Ctrl+K Ctrl+T`).
- **Onboarding**: `:Onboard` detects installed LSPs/formatters (auto-opens on
  first run).
- **Crash recovery**: automatic session restore on next launch if Minimal
  crashed.

## Commands (selection)

| Command | Description |
|---|---|
| `:Save` / `:SaveFile` | Save current file |
| `:Format` / `:FormatDocument` | Format document |
| `:QuickOpen` | Quick file open (`Ctrl+P`) |
| `:CommandPalette` | Command palette (`Ctrl+Shift+P`) |
| `:Settings` | Settings UI |
| `:OpenSettingsJson` | Open settings.json |
| `:Keybindings` | Shortcuts panel |
| `:KeybindingsEditor` | Editable keybindings |
| `:ThemePicker` | Theme picker |
| `:GitPanel` / `:GitStatus` | Git panel |
| `:Problems` | Diagnostics list |
| `:RunNearestTest` | Run nearest test in terminal |
| `:RunNearestTestInline` | Run nearest test, show results float |
| `:SnippetNew` / `:SnippetEdit` / `:Snippets` | Snippet manager |
| `:ExportKeybindings` / `:ImportKeybindings` | Keybinding import/export |
| `:WorkspaceAdd` / `:WorkspaceRemove` / `:WorkspaceList` / `:WorkspaceSwitch` | Multi-root workspaces |
| `:MinimalOnboard` / `:Onboard` | Tooling detection |
| `:DapStatus` | Debug adapter status |
| `:AltShortcuts` | Alt-shortcut conflicts + fallbacks |
| `:GitDiffThis` | Diff current file |
| `:FocusMode` / `:ZenMode` | Focus / Zen mode |
| `:CrashRecovery` (auto) | Restore session after crash |

## Accessibility

- `workbench.reducedMotion` — disables animations.
- `workbench.highContrast` — high-contrast theme adjustments.
- `workbench.oledBlack` — OLED black background.
- `editor.lineSpacing` — live line spacing.
- Screen reader mode (`screenReaderMode`).
- Disable Alt shortcuts (`disableAltShortcuts`).
- Settings toggles: `debugAdapter`, `testRunner`, `fileWatcher`,
  `autoPairsFallback`, `clickableBreadcrumbs`.

## Further reading

- `docs/migration-from-vscode.md` — migrating from VS Code.
- `docs/keybindings-cheatsheet.md` — keybinding reference.

## Supported Linux targets

x86_64 and aarch64 (arm64). Works on Ubuntu, Debian, Fedora, Arch, openSUSE,
Alpine and most distros with glibc or musl (AppImage/portable tarball).

## Packaging formats

- Portable tarball: `packaging/build-portable.sh`
- GUI bundle: `packaging/build-gui.sh`
- AppImage: `packaging/build-appimage.sh`
- Flatpak: `packaging/flatpak/com.indiedev.Minimal.yml`
- Debian: `packaging/deb/control`
- RPM: `packaging/minimal.spec`

## Uninstall

```bash
bash ~/.local/share/minimal/repo/uninstall.sh
```

Removes config, data, plugins, cache, desktop entries, and tool symlinks. Your own
binaries in `~/.local/bin` are never deleted.