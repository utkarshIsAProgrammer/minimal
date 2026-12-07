# Minimal — Documentation

Minimal is a VS Code-like editing experience built on Neovim. It keeps Neovim's speed
and power while providing modeless insert-first editing, Ctrl/Alt shortcuts, LSP,
formatting, git, debugging, terminal tabs, themes, and a visual settings UI.

## Quick start

1. Install Neovim 0.9+.
2. Run the installer: `./install.sh` (Linux/macOS) or `install.ps1` (Windows).
3. Launch with `NVIM_APPNAME=minimal nvim`.

## Core concepts

- **Insert-first**: you start in insert mode. Press `Alt+;` to toggle Modal Vim Mode (experimental).
- **Settings**: `:Settings` (or `:Preferences`) opens the settings UI. Changes persist to
  `~/.config/minimal/` preferences.
- **Keybindings**: `:Keybindings` opens the read-only shortcuts panel; `:KeybindingsEditor`
  opens the editable keybindings editor (search, rebind, reset).
- **Themes**: `:ThemePicker` (or `:Themes`).
- **Onboarding**: `:Onboard` detects installed LSPs/formatters.

## Commands (selection)

| Command | Description |
|---|---|
| `:Save` / `:SaveFile` | Save current file |
| `:Format` / `:FormatDocument` | Format document |
| `:QuickOpen` | Quick file open |
| `:CommandPalette` | Command palette |
| `:Settings` | Settings UI |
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

## Accessibility

- `workbench.reducedMotion` — disables animations.
- `workbench.highContrast` — high-contrast theme adjustments.
- `workbench.oledBlack` — OLED black background.
- Settings toggles: `debugAdapter`, `testRunner`, `fileWatcher`, `autoPairsFallback`,
  `clickableBreadcrumbs`.

## Further reading

- `docs/migration-from-vscode.md` — migrating from VS Code.
- `docs/keybindings-cheatsheet.md` — keybinding reference.

## One-liner install
```bash
git clone https://github.com/<your-username>/minimal.git ~/.local/share/minimal/repo && bash ~/.local/share/minimal/repo/install.sh
```
The installer auto-detects and installs required dependencies (git, curl, tar, node, nvim) via your Linux package manager, downloads a pinned Neovim binary if needed, and provisions plugins/LSPs.

## Portable / "download and run" (no system Neovim required)
Build a portable bundle (includes Neovim):
```bash
bash packaging/build-portable.sh 0.1.0
tar -xzf dist/minimal-0.1.0-linux-x86_64.tar.gz
./minimal-0.1.0-linux-x86_64/minimal
```
This bundles a pinned Neovim binary. No `neovim` package needed on the host.

## AppImage (single file, run on most Linux distros)
```bash
bash packaging/build-appimage.sh 0.1.0
./dist/Minimal-0.1.0-x86_64.AppImage
```

## Flatpak / .deb / .rpm
- Flatpak manifest: `packaging/flatpak/com.indiedev.Minimal.yml`
- Debian control: `packaging/deb/control`
- RPM spec: `packaging/minimal.spec`

## Supported Linux targets
x86_64 and aarch64 (arm64). Works on Ubuntu, Debian, Fedora, Arch, openSUSE, Alpine and most distros with glibc or musl (AppImage/portable tarball).

## GUI bundle (Neovim + Neovide, no separate install)
```bash
bash packaging/build-gui.sh 0.1.0
tar -xzf dist/minimal-gui-0.1.0-linux-x86_64.tar.gz
./minimal-gui-0.1.0-linux-x86_64/minimal
```
Bundles both Neovim and Neovide. The launcher prefers the Neovide GUI when graphics libs (OpenGL/Vulkan) are present, otherwise falls back to terminal mode. Graphics drivers themselves must be provided by the host OS (standard on any desktop Linux).
