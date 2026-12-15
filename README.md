<!-- <p align="center">
<img src="assets/readme/hero-banner.svg" alt="Minimal — the fluent, modeless code editor" width="100%" />
</p> -->

<p align="center">
  <img src="assets/minimal_m_alt.svg" alt="Minimal app icon" width="120" />
</p>

<h1 align="center">Minimal</h1>

<p align="center">
  <strong>The fluent, modeless code editor.</strong><br/>
  Fast like Neovim. Familiar like VS Code. One app on Linux, macOS, and Windows.<br/>
  Crafted by <strong>indiedev</strong>.
</p>

<p align="center">
  <a href="https://github.com/utkarshIsAProgrammer/minimal/releases"><img src="https://img.shields.io/badge/Release-GitHub-2468c8?style=for-the-badge&labelColor=07070f" alt="Release" /></a>
  <a href="https://github.com/utkarshIsAProgrammer/minimal/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-c792ea?style=for-the-badge&labelColor=07070f" alt="License MIT" /></a>
  <img src="https://img.shields.io/badge/Neovim-0.10%2B-00d9ff?style=for-the-badge&labelColor=07070f" alt="Neovim 0.10 plus" />
  <img src="https://img.shields.io/badge/Linux%20%7C%20macOS%20%7C%20Windows-00d9ff?style=for-the-badge&labelColor=07070f" alt="Linux, macOS, Windows" />
  <img src="https://img.shields.io/badge/Themes-10%20built%20in-c792ea?style=for-the-badge&labelColor=07070f" alt="10 themes" />
  <img src="https://img.shields.io/badge/Plugins-30%20lazy%20loaded-2468c8?style=for-the-badge&labelColor=07070f" alt="30 plugins" />
</p>

<p align="center">
  <a href="#what-is-minimal">What is Minimal</a> ·
  <a href="#features">Features</a> ·
  <a href="#ship-check">Ship Check</a> ·
  <a href="#install">Install</a> ·
  <a href="#shortcuts">Shortcuts</a> ·
  <a href="#commands">Commands</a> ·
  <a href="#themes">Themes</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="docs/README.md">Docs</a>
</p>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## What is Minimal

Minimal is a code editor built on Neovim and Neovide.

Neovim is a fast text editor that runs in a terminal. Neovide is its window app with smooth fonts and cursor motion.

Minimal gives you the familiar keys from VS Code at once:

- `Ctrl+S` saves the file.
- `Ctrl+F` finds text in the file.
- `Ctrl+Shift+P` opens the command palette.
- `Ctrl+B` shows or hides the file sidebar.
- `Ctrl+D` adds more cursors on the same word.

You still get full Vim power when you want it. Press `Alt+;` to switch to Normal mode. Press it again to return to Insert mode.

Minimal does not touch your own Neovim setup. It uses its own name, `minimal`. Your normal `~/.config/nvim` stays clean.

<p align="center">
  <img src="assets/readme/feature-showcase.svg" alt="Minimal feature overview" width="100%" />
</p>

### Who Minimal fits

- You want VS Code muscle memory, but not a heavy Electron app.
- You want Neovim speed, but you do not want weeks of hand-written config.
- You open files from any file manager, terminal, or drive, and you want them to open in one clean workspace.
- You work for long focus blocks and you want a built-in timer and a work log.

### Minimal against other editors

| Need                                 | Heavy IDE (VS Code) | Raw Neovim                 | **Minimal**                               |
| ------------------------------------ | ------------------- | -------------------------- | ----------------------------------------- |
| First open                           | Familiar at once    | Blank editor, no panels    | **Familiar at once, with panels**         |
| Start feel                           | Heavy app           | Fast, but you build it all | **Fast app, built for you**               |
| Insert keys (`Ctrl+S`, `Ctrl+F`)     | Yes                 | No, you add them           | **Yes, built in**                         |
| Full Vim mode                        | No                  | Yes                        | **Yes, with `Alt+;`**                     |
| File tree and tabs                   | Yes                 | You add plugins            | **Yes, built in**                         |
| Language help (jump, rename, errors) | Yes                 | You wire LSP by hand       | **Yes, wired for you**                    |
| Git panel and diff                   | Yes                 | Plugin by plugin           | **Yes, built in**                         |
| Debugger and tests                   | Yes                 | Manual config              | **Yes, built in**                         |
| Focus timer and work log             | No                  | No                         | **Yes: Pomodoro, Calm Timer, Work today** |
| Ship check before you send code      | No                  | No                         | **Yes: one key check**                    |
| Your own Neovim config               | n/a                 | n/a                        | **Never touched (separate app name)**     |

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Features

### Editing

- **Insert-first by default.** Type at once. No mode learning curve.
- **Modal Vim on demand.** `Alt+;` toggles full Vim Normal mode. The status bar shows the mode in colour.
- **Multi-cursor.** `Ctrl+D` adds the next same word. `Ctrl+Shift+L` adds all. `Alt+Click` adds a cursor at the click. `Ctrl+Backspace` deletes the word at every cursor at once.
- **Column select.** `Ctrl+Shift+B` selects a rectangle of text.
- **Smart folding.** Folds for blocks of two or more lines. Treesitter folds for code structure. Sticky scope bar shows the block you are inside.
- **Auto pairs and auto tags.** Brackets and HTML tags close for you.
- **Colour preview in code.** Colour values show their true colour.
- **Rainbow brackets.** Matching brackets share a colour so you can see nesting.
- **Spell check.** Toggle with `:SpellToggle`.
- **Code outline.** `:Outline` lists symbols in the file. `:MdOutline` does the same for Markdown headings.

### Files and search

- **Sidebar file tree** on the left. `Ctrl+B` toggles it. `Ctrl+Shift+E` moves focus between tree and editor.
- **File tabs on top.** Open files stay as tabs with icons and a close button.
- **Fast Open** (`Ctrl+P` panel and `:FastOpen`). Fuzzy file search for the project.
- **Project search** (`Ctrl+Shift+F`, `:ProjectSearch`). Live results with preview. Open a result in a split with `Ctrl+Shift+Enter`. Replace one result with `Alt+R`. Replace all with `Ctrl+R`.
- **Open exact path** (`Ctrl+O`, `:OpenPath`). Paste any path: `/home/you/project`, `~/notes`, `D:\work\app`, or a `file://` link.
- **Drive switcher** (`Ctrl+K Ctrl+O`). Jump between drives on Windows and mounts on Linux/macOS.
- **Recent files** on the home screen and with `:RecentFiles`. The list keeps the last files you opened.
- **Workspace folders.** `:WorkspaceAdd`, `:WorkspaceList`, `:WorkspaceSwitch`, `:WorkspaceRemove` keep project roots.
- **Session restore.** Close and reopen the app. Your files, folders, and cursor come back. Reload with `Ctrl+Shift+R` keeps your work too.

### Language help (LSP, format, lint)

LSP means Language Server Protocol. It is the standard way an editor asks a language tool for jump-to-definition, rename, and error help.

- **Go to definition:** `F12` or `Ctrl+Click`.
- **Find references:** `Shift+F12` or `:FindReferences`.
- **Rename symbol:** `F2` or `:Rename`.
- **Hover help:** `:HoverDoc` shows docs for the word under the cursor.
- **Code actions:** `Ctrl+.` or `:CodeAction` shows quick fixes and auto-import.
- **Format:** `Ctrl+S` saves and formats. `:Format` formats by hand.
- **Lint:** files are checked as you type. Problems show in the Problems panel.
- **Install language tools:** the installer sets up servers for TypeScript/JavaScript, JSON, Rust, Java, and more. `:TSInstallLang` adds a Treesitter parser. `:MinimalLangStatus` shows what is present. `:MinimalDevStack` shows your dev tools.
- **Diagnostics jump:** `]d` next problem, `[d` previous problem. `:NextProblem` and `:PrevProblem` do the same.

### Git

- **Git panel:** `Ctrl+Shift+G` or `:GitPanel`. Scrollable status and recent commits view; stage files, stage all (`A`), commit, and discard from the panel.
- **Git signs:** changed lines show a mark in the side gutter.
- **Status:** `:GitStatus` shows branch and change counts.
- **Side-by-side diff:** `<leader>gD`, the `d` key in the Git panel, or the palette entry "Git: Side-by-side Diff". The old version from `HEAD` is on the left. Your file is on the right. Press `Esc`, `q`, or run `:GitDiffOff` to close. `:DiffFile` opens a file diff too.
- **Full history:** your own git works in the terminal drawer. The app never hides it.

### Problems, TODOs, and Ship Check

- **Problems panel:** `Ctrl+Shift+M` or `:Problems`. All errors and warnings for the workspace in one list.
- **TODO scan:** comments that start with `TODO`, `FIXME`, or `XXX` appear in one panel. Fix the list, then ship.
- **Bookmarks:** `:Bookmark` marks the current line. `:Bookmarks` opens all marks.

See [Ship Check](#ship-check) below.

### Terminal

- **Terminal drawer:** `Ctrl+\`` opens a drawer at the bottom. It keeps its height when you open splits.
- **Terminal tabs:** `Ctrl+J` opens a new tab. `Ctrl+PgUp` and `Ctrl+PgDn` switch tabs.
- **Readable text:** terminal colours follow your theme, so text stays clear on light themes too.
- **Run from the editor:** `:RunFile` runs the current file. `:RunTests` runs project tests. `:RunNearestTest` runs the test at the cursor.
- **Open from terminal:** in the drawer, run `minimal <file>` and the file opens in the editor, not in a second app.

### Debugger and tests (DAP)

DAP means Debug Adapter Protocol. It is the standard way an editor talks to a debugger.

- Debug configs load from `.vscode/launch.json`, so VS Code debug files work as they are.
- `:DapStatus` shows the debugger state.
- Test running uses the same panel flow as Run above.

### Markdown

- **Live preview:** `Ctrl+K Ctrl+V` or `Alt+P`. Browser preview: `:MdBrowserPreview`.
- **Outline:** `:MdOutline` or `Alt+M`.
- **Task checkbox:** `:MdToggleCheckbox` or `Alt+X`.
- **Table align:** `:MdTableAlign` tidies Markdown tables.

### Focus, timers, and Work today

Minimal helps you work in blocks and shows your day total on the home screen.

- **Focus Mode:** `:FocusMode` dims panels and keeps only your task and timer.
- **Pomodoro timer:** turn Focus Mode on first, then start with `Alt+Shift+T` or `:FocusTimer`. Default block is 25 minutes. Break is 5 minutes. Long break is 15 minutes after every 4 blocks. Change the lengths in Settings (`Ctrl+,`): `focusPomodoroMinutes`, `focusBreakMinutes`, `focusLongBreakMinutes`.
- **Set your task:** `Alt+T` or `:FocusTask`. `:FocusTaskDone` marks it done. `:FocusTaskClear` removes it.
- **Reset timer:** `Alt+Shift+C` or `:FocusTimerReset`. You can also left-click the tomato in the status bar to start or stop, and right-click it to reset.
- **Calm Timer:** `<leader>ct` or `:CalmTimer`. A quiet stopwatch for open-ended work. `:CalmTimerReset` resets it.
- **Stopwatch:** `:StopwatchStart`, `:StopwatchPause`, `:StopwatchToggle`, `:StopwatchReset`.
- **Work today:** the home screen features a 2-column layout (Quick Actions + Recent Projects/Files) and a 24-hour **Peak** work bar tracking how long you worked today. Time counts while a real code file is open, and while a timer runs in a work block. Break time does not count. The counter saves by itself.

### Animations & visual polish

- **Spotlight panel & menu motion:** floating panels and menus drop in cleanly with smooth opacity fade and subtle border accent gleam (`panelAnimations`: Instant / Subtle Glide / Flowing Spring).
- **Sidebar edge glow:** toggling the file sidebar pulses a theme-accent gleam along its separator without resizing the editor canvas (`panelTrailVfx`).
- **Reload transition:** `Ctrl+Shift+R` smoothly fades out and reveals your restored session (`reloadAnimation`).

### Settings, themes, and keys

- **Settings UI:** `Ctrl+,` or `:OpenSettings`. Searchable list of options with live effect. `:OpenSettingsJson` opens the raw file.
- **Keybindings editor:** `\kk` or `:KeybindingsEditor`. Change any key from a screen, no Lua needed.
- **Keybindings panel:** `:Keybindings`, `:MinimalKeybinds`, and `:Keymaps` show the full list.
- **Export and import keys:** `:ExportKeybindings` and `:ImportKeybindings` move your key set to another machine.
- **Themes:** `Ctrl+K Ctrl+T` or `:Themes`. 10 built-in themes. See [Themes](#themes).
- **Fonts:** `:FontSize` and `:FontPreset` change editor font size and preset.
- **Alt keys note:** some desktop systems reserve Alt chords. Run `:AltShortcuts` to check, or turn on "Disable Alt Shortcuts" in Settings.

### Zen mode, splits, and windows

- **Zen mode:** `:ZenMode` hides all chrome for full-screen writing.
- **Splits:** `<leader>vs` split right, `<leader>hs` split below, `<leader>vc` close split, `<leader>vo` only this split, `<leader>ve` equalize. `:SplitRight`, `:SplitBelow`, `:CloseSplit`, `:WindowOnly`, `:WindowEqualize` do the same.
- **Native window keys:** in Normal mode, `Ctrl+W` keeps its Vim window meaning (`Ctrl+W` then `h/j/k/l` moves between splits).
- **Close file:** `<leader>bd`. In Insert, Visual, or Select mode, `Ctrl+W` closes the file.
- **Tabs:** `:TabMoveLeft`, `:TabMoveRight`, `:TabMove <n>`, `:BufferMove <n>` reorder open files.
- **Sidebar size:** `:SidebarGrow` and `:SidebarShrink` adjust the tree width.
- **Snippets:** `:Snippets` inserts a snippet. `:SnippetNew` and `:SnippetEdit` manage your own.
- **Notes:** `:QuickNotes` toggles a scratch notes panel.
- **Command palette:** `Ctrl+Shift+P` or `:CommandPalette`. Type to search every command.
- **Quick open:** `Ctrl+P` for files. `>` in the palette searches commands, `@` searches symbols, `:` jumps to a line.

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Ship Check

Press one key. The app checks your work.

- Key: `<leader>sc` or in the Git panel press `S`.
- Command: `:ShipCheck`.
- Palette: search "Ship Check".

The panel shows a short list:

| Row             | What it checks                                                      |
| --------------- | ------------------------------------------------------------------- |
| **Errors**      | Problems in the workspace. Green when clean. Red when errors exist. |
| **Git changes** | Files changed since the last commit.                                |
| **Format**      | Whether the current file follows your format rules.                 |
| **Tests**       | Test files found in the project and their state.                    |

- Green means pass. Red means fail.
- Keys in the panel: `Up`/`Down` or `k`/`j` to move, `Enter` to open the item, `r` to refresh, `Esc` or `Ctrl+C` to close.

Fix every red row before you send code.

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Live demos

<table>
  <tr>
    <td width="50%" valign="top">
      <p align="center"><strong>Folding, multi-cursor, and format on save</strong></p>
      <img src="assets/readme/demo-workspace.gif" alt="Folding and multi-cursor demo" width="100%" />
      <p>Folds, <code>Ctrl+D</code> multi-cursor, sticky scope bar, and instant <code>Ctrl+S</code> format.</p>
    </td>
    <td width="50%" valign="top">
      <p align="center"><strong>Search, Git panel, Vim toggle, terminal</strong></p>
      <img src="assets/readme/demo-palette-terminal.gif" alt="Search, Git, Vim mode, and terminal demo" width="100%" />
      <p>Project search, Git and Problems panels, <code>Alt+;</code> Vim switch, terminal drawer.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <p align="center"><strong>Themes and Settings</strong></p>
      <img src="assets/readme/demo-themes-settings.gif" alt="Themes and Settings demo" width="100%" />
      <p>Switch themes live. Change 84 options in the Settings screen.</p>
    </td>
    <td width="50%" valign="top">
      <p align="center"><strong>Install and first boot</strong></p>
      <img src="assets/readme/demo-install-cli.gif" alt="Install demo" width="100%" />
      <p>One command installs the app, the icon, and all plugins.</p>
    </td>
  </tr>
</table>

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Install

Minimal installs with its own app icon on every system:

- Linux: a desktop entry named **Minimal** with the Minimal icon.
- macOS: a `Minimal.app` bundle in `~/Applications` with the Minimal icon.
- Windows: a Start menu shortcut named **Minimal** with the Minimal icon.

The installed command is always `minimal`. The app name inside is `minimal`. It never uses `minimal-backup`.

### Linux (recommended, GUI + terminal)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui.sh | bash
```

Works on x86_64 with the GUI and on aarch64/ARM (terminal mode). Works with glibc and musl systems.

### macOS (Apple Silicon and Intel)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/packaging/install-gui-macos.sh | bash
```

This creates `~/Applications/Minimal.app` with bundle id `com.indiedev.minimal` and the `minimal.icns` icon.

### Windows 10/11 (PowerShell)

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.ps1 | iex
```

This installs per-user under `%LOCALAPPDATA%`. It creates a Start menu shortcut with the Minimal icon. No admin rights are needed.

### Linux without the GUI bundle (system Neovim)

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/install.sh | bash
```

Options: `--clean` for a fresh reset, `--check` to verify parts, `--doctor` for a health report.

### Manual install from a clone

**Linux / macOS:**

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
bash install.sh        # Linux
# macOS: bash packaging/install-gui-macos.sh
```

**Windows (PowerShell):**

```powershell
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Add `-Clean` on Windows for a fresh reset.

### Portable, GUI bundle, and AppImage builds (Linux)

```bash
git clone https://github.com/utkarshIsAProgrammer/minimal.git
cd minimal

# Portable bundle (no system Neovim needed)
bash packaging/build-portable.sh 0.3.0
tar -xzf dist/minimal-0.3.0-linux-x86_64.tar.gz
./minimal-0.3.0-linux-x86_64/minimal

# GUI bundle (Neovide included)
bash packaging/build-gui.sh 0.3.0
tar -xzf dist/minimal-gui-0.3.0-linux-x86_64.tar.gz
./minimal-gui-0.3.0-linux-x86_64/minimal

# AppImage
bash packaging/build-appimage.sh 0.3.0
chmod +x dist/Minimal-*.AppImage
./dist/Minimal-*.AppImage
```

Replace `0.3.0` with the version you build. Packages under `packaging/` also cover `.deb`, Flatpak, and `.rpm` styles. See [Releases](https://github.com/utkarshIsAProgrammer/minimal/releases).

### First start

```bash
minimal                  # Home screen (GUI when available, else terminal)
minimal .                # Open this folder as the workspace
minimal src/main.go      # Open one file in its project root
minimal --tui            # Force terminal mode
minimal --gui            # Force GUI mode
minimal --version        # Show version
```

You can also launch Minimal from your app menu, or right-click a file and choose **Open with Minimal**.

On first run, Minimal shows a short onboarding check (`:MinimalOnboard`). It verifies your tools and tells you what is missing.

### Update

Inside the editor, run **`:MinimalUpdate`**. It syncs the newest config and plugins and clears the bytecode cache.

Or re-run the install command for your system. Add `--update-deps` (Linux/macOS) to refresh the bundled Neovim and Neovide. Add `--clean` (`-Clean` on Windows) for a full reset.

### Uninstall

**Linux / macOS:**

```bash
curl -fsSL https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.sh | bash -s -- -y
```

Or from a local clone: `bash uninstall.sh -y`.

**Windows (PowerShell):**

```powershell
irm https://raw.githubusercontent.com/utkarshIsAProgrammer/minimal/main/uninstall.ps1 | iex
```

Uninstall removes the app, its launcher, and its icon entry. Your project files are never touched.

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Shortcuts

<p align="center">
  <img src="assets/readme/shortcuts-deck.svg" alt="Minimal shortcuts overview" width="100%" />
</p>

### Every day

| Action              | Keys                      | What it does                                          |
| ------------------- | ------------------------- | ----------------------------------------------------- |
| Save (and format)   | `Ctrl+S`                  | Save the file, then format it                         |
| New file            | `Ctrl+N`                  | Create a new file                                     |
| Command palette     | `Ctrl+Shift+P`            | Search all commands (`>`), symbols (`@`), lines (`:`) |
| Fast open files     | `Ctrl+P`                  | Fuzzy-find project files                              |
| Open exact path     | `Ctrl+O`                  | Open any path you paste or pick                       |
| Drive / root switch | `Ctrl+K Ctrl+O`           | Switch drives or mount roots, then pick a folder      |
| Project search      | `Ctrl+Shift+F`            | Search text in all files, with replace                |
| Sidebar toggle      | `Ctrl+B`                  | Show or hide the file tree                            |
| Sidebar focus       | `Ctrl+Shift+E`            | Move focus between tree and editor                    |
| Settings            | `Ctrl+,`                  | Searchable settings screen                            |
| Themes              | `Ctrl+K Ctrl+T`           | Pick one of 10 themes                                 |
| Reload app          | `Ctrl+Shift+R`            | Restart the app, keep your session                    |
| Home screen         | `Ctrl+Alt+H` (or `:Home`) | Show the start screen                                 |
| Vim mode toggle     | `Alt+;`                   | Switch Insert-first and full Vim Normal mode          |

### Editing

| Action                     | Keys                                     | What it does                              |
| -------------------------- | ---------------------------------------- | ----------------------------------------- |
| Multi-cursor next          | `Ctrl+D`                                 | Add next same word as a cursor            |
| Multi-cursor all           | `Ctrl+Shift+L`                           | Add all same words as cursors             |
| Multi-cursor click         | `Alt+Click`                              | Add a cursor at the click point           |
| Delete word at all cursors | `Ctrl+Backspace`                         | Delete the word backwards at every cursor |
| Block select               | `Ctrl+Shift+B`                           | Select a rectangle of text                |
| Move line                  | `Alt+Up` / `Alt+Down`                    | Move current line up or down              |
| Copy line                  | `Alt+Shift+Up` / `Down`                  | Duplicate current line                    |
| Comment block              | `Shift+Alt+A`                            | Toggle multi-line block comment           |
| Fold toggle                | `Ctrl+Shift+[` / `]` or `za`, `zM`, `zR` | Fold or unfold blocks                     |
| Find in file               | `Ctrl+F`                                 | Find text (with replace: `Ctrl+H`)        |
| Quick fix                  | `Ctrl+.`                                 | Code actions, auto-import, spell fix      |
| Go to definition           | `F12` / `Ctrl+Click`                     | Jump to definition (works across files)   |
| Find references            | `Shift+F12`                              | Show all uses of the word                 |
| Rename                     | `F2`                                     | Rename symbol everywhere                  |

### Panels and modes

| Action                  | Keys                          | What it does                                                      |
| ----------------------- | ----------------------------- | ----------------------------------------------------------------- |
| Git panel               | `Ctrl+Shift+G`                | Stage, commit, discard; `d` = side-by-side diff, `S` = Ship Check |
| Problems panel          | `Ctrl+Shift+M`                | All errors and warnings                                           |
| Next / previous problem | `]d` / `[d`                   | Jump between diagnostics                                          |
| Terminal drawer         | <code>Ctrl+&#96;</code>       | Show or hide the bottom terminal                                  |
| Terminal new tab        | `Ctrl+J`                      | Open a new terminal tab                                           |
| Terminal tab switch     | `Ctrl+PgUp` / `Ctrl+PgDn`     | Switch terminal tabs                                              |
| Split right / below     | `<leader>vs` / `<leader>hs`   | Open a split pane                                                 |
| Close split / only      | `<leader>vc` / `<leader>vo`   | Close pane, or keep only this pane                                |
| Equalize splits         | `<leader>ve`                  | Make all panes equal size                                         |
| Close file              | `<leader>bd`                  | Close active file (`Ctrl+W` in Insert/Visual/Select too)          |
| Ship Check              | `<leader>sc`                  | Errors, Git changes, Format, Tests in one panel                   |
| Side-by-side diff       | `<leader>gD`                  | Your file vs last commit, side by side                            |
| Pomodoro start/stop     | `Alt+Shift+T` (Focus Mode on) | Start or stop the focus timer                                     |
| Pomodoro reset          | `Alt+Shift+C`                 | Reset the focus timer                                             |
| Set focus task          | `Alt+T`                       | Set the current task text                                         |
| Calm Timer              | `<leader>ct`                  | Toggle the quiet stopwatch                                        |
| Markdown preview        | `Ctrl+K Ctrl+V`               | Live Markdown preview                                             |
| Keybindings editor      | `\kk`                         | Edit keys on a screen                                             |

Full lists: [Keybindings cheatsheet](docs/keybindings-cheatsheet.md) · [Migrate from VS Code](docs/migration-from-vscode.md) · [All docs](docs/README.md)

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Commands

Type `:`, then the name. Or open the palette with `Ctrl+Shift+P` and type to search.

### App and health

`:Minimal` `:Home` `:MinimalReload` `:MinimalUpdate` `:MinimalCheck` `:MinimalDoctor` `:MinimalProfile` `:MinimalLogs` `:MinimalOnboard` / `:Onboard` `:MinimalLangStatus` `:MinimalDevStack`

### Files and workspace

`:FastOpen` `:QuickOpen` `:OpenPath` `:RecentFiles` `:WorkspaceAdd` `:WorkspaceRemove` `:WorkspaceList` `:WorkspaceSwitch` `:Save` / `:SaveFile` `:CloseSplit` `:WindowOnly` `:WindowEqualize` `:SplitRight` `:SplitBelow` `:SidebarGrow` `:SidebarShrink` `:TabMoveLeft` `:TabMoveRight` `:TabMove` `:BufferMove`

### Search

`:ProjectSearch` / `:FindInFiles` `:Grep` `:FindReplace` `:DocumentSymbols` `:Outline`

### Code and language

`:Format` / `:FormatDocument` `:DetectIndent` `:GoToDefinition` `:FindReferences` `:HoverDoc` `:CodeAction` `:Rename` `:TSInstallLang` `:NextProblem` `:PrevProblem` `:CycleInlineDiagnosticStyle` `:ToggleInlineDiagnostics` `:SpellToggle` `:ToggleWordWrap` `:ToggleRelativeNumbers` `:ToggleIndentGuides` `:ToggleBreadcrumbs`

### Git and panels

`:GitPanel` `:GitStatus` `:Problems` `:ShipCheck` `:GitDiffOff` `:DiffFile`

### Test, run, debug

`:RunFile` `:RunTests` `:RunNearestTest` `:RunNearestTestInline` `:DapStatus`

### Markdown

`:MdPreview` `:MdOutline` `:MdToggleCheckbox` `:MdTableAlign`

### Focus and timers

`:FocusMode` `:FocusTask` `:FocusTaskDone` `:FocusTaskClear` `:FocusTimer` `:FocusTimerReset` `:CalmTimer` `:CalmTimerReset` `:StopwatchStart` `:StopwatchPause` `:StopwatchToggle` `:StopwatchReset`

### Settings, keys, themes

`:OpenSettings` / `:Settings` / `:Preferences` `:OpenSettingsJson` `:Keybindings` / `:MinimalKeybinds` / `:Keymaps` `:KeybindingsEditor` / `:MinimalKeybindsEditor` `:ExportKeybindings` `:ImportKeybindings` `:Themes` / `:ThemePicker` `:FontSize` `:FontPreset` `:AltShortcuts` `:Bookmark` `:Bookmarks` `:QuickNotes` `:ZenMode` `:ModalVimToggle` / `:MinimalVimMode` `:AutoSaveToggle` `:SnippetNew` `:SnippetEdit` `:Snippets`

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Themes

Press `Ctrl+K Ctrl+T`. The change is live, with no restart.

| Theme                             | Type  | Accent            | Look                                                                                           |
| --------------------------------- | ----- | ----------------- | ---------------------------------------------------------------------------------------------- |
| Aurora (`cyberaurora`)            | Dark  | Cyan `#00d9ff`    | Electric aurora on deep midnight. Default.                                                     |
| Daylight (`daylight`)             | Light | Blue `#1e5bb8`    | Clean porcelain, high clarity.                                                                 |
| Nocturne (`nocturne`)             | Dark  | Ruby `#c93048`    | Black velvet and mahogany.                                                                     |
| Sakura (`sakura`)                 | Dark  | Pink `#c96aee`    | Plum night with cherry neon.                                                                   |
| Synthwave (`synthwave`)           | Dark  | Fuchsia `#ff00ff` | 1984 arcade neon.                                                                              |
| Mint Breeze (`mint_breeze`)       | Light | Teal `#0f8b8d`    | Seafoam porcelain, ocean cyan.                                                                 |
| Noctis Bordo (`bordo`)            | Dark  | Rose `#c93048`    | Warm rose dark.                                                                                |
| Noctis Lux (`noctis_lux`)         | Light | Amber `#a06a1a`   | Warm orange light.                                                                             |
| Material Ocean (`material_ocean`) | Dark  | Blue `#2468c8`    | Blue-black Material blend. Purple `#c792ea` and cyan `#89ddff` accents.                        |
| Retro Amber (`retro_crt`)         | Dark  | Mustard `#e8b64c` | Colorful retro only. Mustard, burnt orange, avocado, dusty teal, and dusty rose on dark brown. |

The status bar follows your theme. The mode word is cyan in Insert mode and blue in Normal mode. The file name and language get their own colours. In the **Minimal** status-bar preset, only the mode and the stopwatch show.

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Architecture

Minimal starts fast because heavy parts load only when you need them.

- `config/init.lua` is the entry point. It sets paths, finds bundled plugins, and loads the core.
- Core modules live in `config/lua/`:
  - `minimal_core.lua` — main wiring, reload, picker cursor handling.
  - `minimal_chrome.lua` — sidebar, tabs, focus and Pomodoro engine, startup.
  - `minimal_keys.lua` — keymaps, multi-cursor, diff, run commands.
  - `minimal_features.lua` — Fast Open, Outline, Calm Timer, Work today counter.
  - `minimal_panels.lua` — Git, Problems, TODO, and Ship Check panels.
  - `minimal_pickers.lua` — file and symbol pickers.
  - `minimal_terminal.lua` + `minimal_terminal_colors.lua` — terminal drawer and its colours.
  - `minimal_themes.lua` — 10 themes and theme engine.
  - `minimal_statusline.lua` — bottom status bar.
  - `minimal_lsp.lua` — language servers, format, hover, rename.
  - `minimal_homescreen.lua` — start screen.
  - `minimal_session.lua` — session save and restore.
  - `minimal_runtime.lua`, `minimal_ui_state.lua`, `minimal_ui.lua` — early keys and UI state.
  - `minimal_prefs.lua`, `minimal_settings.lua` — settings store and screen.
  - `minimal_folding.lua`, `minimal_icons*.lua`, `minimal_markdown.lua`, `minimal_diagnostics.lua` — folds, icons, Markdown, diagnostics.
- Plugins live under `site/pack/plugins/`:
  - **3 core** (load at start): `bufferline.nvim`, `nvim-tree.lua`, `nvim-web-devicons`.
  - **27 optional** (load on demand): completion (`nvim-cmp`, `cmp-nvim-lsp`, `cmp-buffer`, `cmp-path`, `cmp-nvim-lua`, `cmp_luasnip`, `LuaSnip`, `friendly-snippets`), LSP (`nvim-lspconfig`, `lazydev.nvim`), treesitter (`nvim-treesitter`, `nvim-ts-autotag`, `ts-comments.nvim`, `rainbow-delimiters.nvim`), format and lint (`conform.nvim`, `nvim-lint`), git (`gitsigns.nvim`), editing (`nvim-autopairs`, `multiple-cursors.nvim`, `emmet-vim`, `indent-blankline.nvim`, `nvim-colorizer.lua`, `color-picker.nvim`), debug and tests (`nvim-dap`, `nvim-dap-ui`, `nvim-nio`, `nvim-jdtls`).
- State lives outside the repo: config in `~/.config/minimal`, data in `~/.local/share/minimal`, cache and state in the matching XDG folders. On Windows the same idea holds under `%LOCALAPPDATA%`.
- CI runs on every push: Linux checks syntax and smokes the app, macOS checks icons and scripts, Windows parses the installer script.

<p align="center">
  <img src="assets/readme/architecture-flow.svg" alt="Minimal start flow" width="100%" />
</p>

### Supported platforms

| Platform            | Install step                               | Result                                                 |
| ------------------- | ------------------------------------------ | ------------------------------------------------------ |
| Linux x86_64        | `packaging/install-gui.sh` or `install.sh` | GUI + terminal, glibc or musl                          |
| Linux aarch64 / ARM | `packaging/install-gui.sh` or `install.sh` | Terminal mode, GUI when available                      |
| macOS Apple Silicon | `packaging/install-gui-macos.sh`           | `~/Applications/Minimal.app`, `com.indiedev.minimal`   |
| macOS Intel         | `packaging/install-gui-macos.sh`           | `~/Applications/Minimal.app`, `com.indiedev.minimal`   |
| Windows 10/11       | `install.ps1`                              | Per-user install, Start menu shortcut, icon            |
| Packages (Linux)    | `packaging/`                               | AppImage, portable bundle, GUI bundle, `.deb`, Flatpak |

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## FAQ

**The home screen does not show after reload.**

Press `Ctrl+Shift+R` once, then run `:Home` and press Enter. If the screen stays blank, run `:MinimalCheck` and note the output. Open an issue with that output (see [Support](#support)).

**An empty file named "minimal" appears on reload.**

Reload restarts the app. The restart adds a `-p` flag with no file, and Neovim once named that stray buffer `minimal`. Minimal now ignores `-p` and restores your session instead. If you still see it, update with `:MinimalUpdate`, then reload again. Tell us the exact name you see.

**I see two cursors in a search bar or the command palette.**

That was a known bug: a drawn cursor plus the real cursor. It is fixed in this release. If it returns, tell us which bar (palette, shortcuts panel, or search) and your theme name.

**Work today shows less time than I worked.**

Work today counts seconds while a real code file is open, plus work-block timer time. Break time and time with no file open do not count. Past time from before the counter existed cannot be recovered. The home screen line appears once the total reaches one minute.

**How do I start the Pomodoro timer?**

Turn Focus Mode on first (`:FocusMode` or Settings: `workbench.focusMode`). Then press `Alt+Shift+T`, run `:FocusTimer`, or left-click the tomato in the status bar. Right-click the tomato or press `Alt+Shift+C` to reset. Set your task with `Alt+T`.

**Terminal text is hard to read on a light theme.**

Terminal colours follow the active theme. Switch theme with `Ctrl+K Ctrl+T`. If text stays unreadable, note the theme name and open an issue.

**The terminal drawer height changes by itself.**

The drawer keeps a fixed height. Manual resize with `Alt+Up` / `Alt+Down` inside the terminal still works and is remembered. If the height jumps on its own, note what you opened just before (for example, a new split) and tell us.

**Language help (jump, rename) does not work for my file.**

Run `:MinimalLangStatus` and `:MinimalDevStack`. They show which servers and tools are present. Re-run the installer, or `:MinimalUpdate`, to fetch missing parts. Then reopen the file.

**Git panel is empty or diff does not open.**

Minimal needs `git` on your PATH and a folder that is a git repo. Run `git status` in the terminal drawer to check. The side-by-side diff needs a committed version: files never committed have no left side.

**My old `~/.config/nvim` setup broke.**

It should not. Minimal uses the app name `minimal`, so its config lives in `~/.config/minimal`. If anything changed in your own Neovim config, tell us at once with both folder listings.

**How do I update?**

Run `:MinimalUpdate` inside the editor, or re-run your install command. See [Update](#update).

**How do I uninstall?**

See [Uninstall](#uninstall). Your project files are never touched.

<p align="center">
  <img src="assets/readme/section-divider.svg" alt="" width="100%" />
</p>

## Support

- **Health check:** run `:MinimalCheck` or `:MinimalDoctor` in the editor, or `bash install.sh --doctor` from a clone. The output tells you what is missing.
- **Docs:** [docs/README.md](docs/README.md) · [Keybindings cheatsheet](docs/keybindings-cheatsheet.md) · [Migrate from VS Code](docs/migration-from-vscode.md)
- **Report a bug:** open an [issue](https://github.com/utkarshIsAProgrammer/minimal/issues). Include your OS and architecture, install method, exact steps, expected result, real result, and relevant output (for example `:MinimalCheck` output or `:MinimalLogs`).
- **Logs:** `:MinimalLogs` opens the app log. Attach it to issues about startup or reload.

## Contributing

- Keep changes small and focused.
- Keep the lazy load model: new plugins go to `opt/` (on demand), not core, unless every start needs them.
- Test on the path you changed (GUI and terminal where both apply).
- Run the syntax check before you push: `nvim --headless -u NONE -i NONE -n -S ci/check_syntax.lua +qa` should print `SYNTAX_PASS`.
- Update this README and `docs/` when you add commands, keys, or install steps.

License: [MIT](LICENSE). Crafted by **indiedev**.

<p align="center">
  <img src="assets/readme/footer-badge.svg" alt="Minimal — crafted by indiedev" width="100%" />
</p>
