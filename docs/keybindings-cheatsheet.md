# Minimal Keybindings Cheat Sheet

> **Tip:** Press `Ctrl+P` → "Shortcuts" for the live, searchable shortcut panel.  
> **Rebind:** `Ctrl+P` → "Keybindings Editor" (`<leader>kk`) to customize any shortcut.

---

## 📝 Editing

| Action | Shortcut |
|---|---|
| Save file | `Ctrl+S` |
| Undo / Redo | `Ctrl+Z` / `Ctrl+Y` |
| Cut / Copy / Paste | `Ctrl+X` / `Ctrl+C` / `Ctrl+V` |
| Select all | `Ctrl+A` |
| Select word | `Ctrl+D` (repeat to add next match) |
| Select all occurrences | `Ctrl+Shift+L` |
| Delete line | `Ctrl+Shift+K` |
| Move line up/down | `Alt+Up` / `Alt+Down` |
| Duplicate line up/down | `Shift+Alt+Up` / `Shift+Alt+Down` |
| Select word (keyboard) | `Ctrl+Shift+Left` / `Ctrl+Shift+Right` |
| Toggle line comment | `Ctrl+/` |
| Toggle block comment | `Alt+A` |
| Indent / Outdent | `Tab` / `Shift+Tab` |
| Format document | `Alt+F` |
| Format selection | `Ctrl+K Ctrl+F` |
| Go to bracket | `Ctrl+Shift+\` |
| Toggle word wrap | `Alt+Z` |
| Insert line below/above | `Ctrl+Enter` / `Ctrl+Shift+Enter` *(GUI — most terminals cannot send these)* |
| Join lines | `J` |
| Toggle case | `Ctrl+K Ctrl+U` (upper) / `Ctrl+K Ctrl+L` (lower) |
| Add cursor above/below | `Ctrl+Alt+Up` / `Ctrl+Alt+Down` |
| Add or remove cursor | `Alt+Click` *(Neovide/GUI only)* |
| Column (box) selection | `Ctrl+Shift+B` or `Shift+Alt+Drag` |
| Select inward/outward | `v` / `V` / `Ctrl+v` (native visual modes) |

---

## 🗂️ Folding

| Action | Shortcut |
|---|---|
| Toggle fold under cursor | `<leader>za` (or `za`) |
| Open fold under cursor | `<leader>zo` (or `zo`) |
| Close fold under cursor | `<leader>zc` (or `zc`) |
| Close all folds | `<leader>zM` (or `zM`) |
| Open all folds | `<leader>zR` (or `zR`) |

> Fold gutter uses large `▼` / `▶` markers. Enable folding and the fold column in Settings → Editor.

---

## 🔍 Navigation

| Action | Shortcut |
|---|---|
| Quick open (file finder) | `Ctrl+O` |
| Shortcuts editor | `Ctrl+P` |
| Open file / exact path | `Ctrl+O` / `:OpenPath` |
| Command palette | `Ctrl+Shift+P` |
| Go to line | `Ctrl+G` |
| Find in file | `Ctrl+F` |
| Project search & replace | `Ctrl+Shift+F` / `Ctrl+Shift+H` |
| Replace in file | `:%s/old/new/g` |
| Go to definition (all languages & stdlib) | `Ctrl+Click` *(GUI)* / `F12` / `gd` |
| Find references | `Shift+F12` |
| Go to references | `Shift+F12` / `gr` |
| Go to implementation | `Ctrl+F12` |
| Go to type definition | `Ctrl+K Ctrl+F12` (custom) |
| Rename symbol | `F2` |
| Quick fix / code action | `Ctrl+.` / `Alt+Enter` |
| Hover documentation | `Alt+H` / `Ctrl+K Ctrl+I` *(`Ctrl+K` chords are GUI-first; in terminals use `Alt+H`)* |
| Jump back | `Alt+-` |
| Go to symbol in file | `Ctrl+Shift+O` |
| Go to symbol in workspace | `Ctrl+T` |
| Next/prev error | `F8` / `Shift+F8` |
| Next/prev search match | `Enter` / `Shift+Enter` (in find) |
| Toggle breadcrumb | `Ctrl+Shift+.` (clickable) |

---

## 📂 Panels & Views

| Action | Shortcut |
|---|---|
| Toggle sidebar | `Ctrl+B` |
| Toggle terminal | `Ctrl+\`` |
| Explorer | `Ctrl+Shift+E` |
| Search across files | `Ctrl+Shift+F` |
| Source control (Git) | `Ctrl+Shift+G` |
| Debug panel | `Ctrl+Shift+D` |
| Command palette | `Ctrl+Shift+P` |
| Open folder / switch drives | `Ctrl+K Ctrl+O` |
| Problems panel | `Ctrl+Shift+M` |
| Cycle inline diagnostic style | `:CycleInlineDiagnosticStyle` |
| Output panel | `Ctrl+Shift+U` |
| Toggle maximized panel | *(planned — not yet bound)* |
| Focus editor | `Ctrl+1` |
| Focus sidebar | `Ctrl+0` |
| New terminal tab | `Ctrl+Shift+\`` |
| Kill terminal | `Ctrl+Shift+\`` (in terminal) |
| Split editor down / right (asks which file; Esc keeps duplicate) | `Ctrl+K Ctrl+\` / `Space vs` (`:SplitRight`) |
| Zen Mode | `F11` |
| Focus Mode | `:FocusMode` |
| Toggle word wrap | `Alt+Z` |

---

## 🐞 Debugging (DAP)

| Action | Shortcut |
|---|---|
| Start / Continue | `F5` |
| Step over | `F10` |
| Step into | `F11` (conflicts with Zen; use `<leader>di`) |
| Step out | `Shift+F11` |
| Stop debugging | `Shift+F5` |
| Restart | `Ctrl+Shift+F5` |
| Toggle breakpoint | `<leader>db` |
| Conditional breakpoint | `<leader>dB` |
| Logpoint | `<leader>dL` |
| Run last config | `<leader>dr` |
| Hover variables | `<leader>dh` |
| Evaluate expression | `<leader>de` |
| View call stack | `<leader>ds` |
| Toggle DAP UI | `<leader>du` |
| Repl console | `<leader>dR` |
| Breakpoint list | `<leader>dl` |
| **Keybindings editor** | `<leader>kk` / `Ctrl+P` → "Keybindings" |
| Reset all keybindings | `<leader>kr` (in editor) |

---

## 🌿 Git

| Action | Shortcut |
|---|---|
| Next / prev hunk | `]h` / `[h` |
| Preview hunk | `gp` |
| Stage hunk | `gs` |
| Reset hunk | `gr` |
| Stage buffer | `gS` |
| Undo stage hunk | `gu` |
| Blame line | `<leader>gb` |
| Blame toggle | `<leader>gB` |
| Diff this file | `<leader>gd` / `:GitDiffThis` |
| Git status panel | `Ctrl+Shift+G` |
| Commit | `Ctrl+Enter` (in SCM input) |
| Pull / Push | via Command Palette |
| Branch switch | via Command Palette |

---

## 🧪 Testing

| Action | Shortcut |
|---|---|
| Run nearest test | `<leader>tn` |
| Run nearest test (inline) | `<leader>tN` |
| Run nearest test (again) | `<Space>tn` |
| Run nearest test inline | `<Space>tN` |
| Keybindings editor | `<Space>kk` |
| Find references | `Shift+F12` |

---

## ✂️ Snippets

| Action | Shortcut |
|---|---|
| Accept suggestion / expand snippet | `Tab` |
| List snippets | `<leader>sn` / `:Snippets` |
| New snippet | `<leader>sp` / `:SnippetNew` |
| Edit snippet | `<leader>se` / `:SnippetEdit` |
| Next tab-stop | `Tab` |
| Prev tab-stop | `Shift+Tab` |

> Typing quotes or brackets (`"`, `'`, `` ` ``, `(`, `[`, `{`) on an active snippet placeholder replaces the placeholder instead of surrounding it.

---

## 🗂️ Workspaces (Multi-root)

| Action | Command |
|---|---|
| Add folder | `:WorkspaceAdd <path>` / `<leader>wa` |
| Remove folder | `:WorkspaceRemove <path>` / `<leader>wr` |
| List folders | `:WorkspaceList` / `<leader>wl` |
| Switch workspace | `:WorkspaceSwitch <name>` / `<leader>ws` |

---

## 🎨 Themes & Appearance

| Action | Shortcut |
|---|---|
| Theme picker | `Ctrl+K Ctrl+T` |
| Font picker | `Ctrl+K Ctrl+F` (custom) |
| Increase/decrease font size | `Ctrl+=` / `Ctrl+-` |
| Reset font size | `Ctrl+0` (when not sidebar) |
| Toggle zen mode | `F11` |
| Toggle high contrast | via Settings |
| Toggle OLED black | via Settings |
| Toggle reduced motion | via Settings |

---

## ⚙️ Settings & Config

| Action | Shortcut |
|---|---|
| Open Settings UI | `Ctrl+,` |
| Open settings.json | `:OpenSettingsJson` |
| Keybindings editor | `Ctrl+K Ctrl+S` / `<Space>kk` |
| Toggle Modal Vim Mode | `Alt+;` |
| Onboarding wizard | `:Onboard` |
| Crash recovery | Automatic on next launch |
| Alt shortcuts panel | `:AltShortcuts` |
| Disable Alt shortcuts | Settings → `disableAltShortcuts` |

---

## 🖥️ Terminal

| Action | Shortcut |
|---|---|
| Toggle terminal | `Ctrl+\`` |
| New terminal | `Ctrl+Shift+\`` |
| Split editor down / right (asks which file; Esc keeps duplicate) | `Ctrl+K Ctrl+\` / `Space vs` (`:SplitRight`) |
| Next/prev terminal | `Ctrl+PageDown` / `Ctrl+PageUp` |
| Kill terminal | `Ctrl+Shift+\`` (in terminal) |
| Clear terminal | `Ctrl+L` (in terminal) |
| Copy selection | `Ctrl+Shift+C` (in terminal) |
| Paste | `Ctrl+Shift+V` (in terminal) |
| Find in terminal | `Ctrl+Shift+F` (in terminal) |

---

## 📋 Misc

| Action | Shortcut |
|---|---|
| Close editor | `Ctrl+W` |
| Close all editors | `Ctrl+K Ctrl+W` |
| Reopen closed editor | `Ctrl+Shift+T` |
| Split editor right (asks which file; Esc keeps duplicate) | `Space vs` / `:SplitRight` |
| Split editor down (asks which file; Esc keeps duplicate) | `Ctrl+K Ctrl+\` |
| Focus next/prev group | `Ctrl+K Ctrl+Right/Left` |
| Move focus between all windows | `Ctrl+W` (prefix, native) |
| Toggle minimap | via Settings |
| Toggle breadcrumbs | via Settings |
| Toggle sticky scroll | via Settings |
| Show all commands | `Ctrl+Shift+P` |
| Show all symbols | `Ctrl+T` |
| Rename file | `F2` (in explorer) |
| Delete file | `Delete` (in explorer) |
| New file | `Ctrl+N` |
| New folder | via Explorer context menu |

---

## 🎹 Modal Vim Mode (optional)

Toggle with `Alt+;`. When enabled, standard Vim motions work:

`h/j/k/l`, `w/b/e`, `0/$`, `gg/G`, `dd/yy/p`, `ciw`, `v/V/Ctrl+V`, `/` search, `:command`, etc.

> **Note:** Alt+; conflicts with some OS/window managers. See `docs/migration-from-vscode.md` for OS-specific setup. Use `:AltShortcuts` to see sacrificed keys and fallbacks.

---

## 🔑 Leader Key

Default leader: `Space`. All `<leader>` shortcuts use Space as prefix.

Example: `<leader>kk` = Space, then k, then k.

---

*Last updated: December 2026. For the live, searchable list, press `Ctrl+P` → "Shortcuts".*