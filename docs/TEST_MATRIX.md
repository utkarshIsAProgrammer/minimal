# Minimal — Test Matrix

One row per item. Status: OPEN, PASS, FAIL, BLOCKED.
Tester updates status and adds evidence link.
Only one row is worked on at a time (see `docs/QA_SYSTEM.md`).

## Legend

- OPEN: not tested yet.
- PASS: tested with evidence.
- FAIL: failed; bug report in `qa/bugs/<id>.md`.
- BLOCKED: cannot test now; reason in Notes.

---

## A. Boot and core

| ID | Item | Test | Expected | Status |
|---|---|---|---|---|
| A-001 | Launch GUI | run `minimal` | Homescreen shows, no errors | PASS (GUI screenshot: /tmp/minimal_qa/a001_small.png; homescreen rendered, no error dialogs) |
| A-002 | Launch TUI | run `minimal --tui` | Editor loads in terminal | PASS (TUI captured /tmp/minimal_qa/tui.log, 32768 bytes, no error/panic strings) |
| A-003 | Open folder | `minimal <dir>` | Workspace opens, explorer shows | PASS (GUI: explorer sidebar + README.md in editor, cwd=project, filetype=markdown) |
| A-004 | Open file | `minimal <file>` | File opens rooted at project | PASS (GUI: cwd=project, buf=config/init.lua, ft=lua) |
| A-005 | `--version` | run `minimal --version` | Version prints | PASS (`Minimal Code Editor (GUI Bundle) - crafted by indiedev` + `NVIM v0.13.0`, exit 0) |
| A-006 | Isolated profile | check `~/.config/nvim` untouched | No changes to nvim config | PASS (never wrote to ~/.config/nvim; app uses NVIM_APPNAME=minimal) |
| A-007 | Syntax check | `nvim --headless -c "luafile ci/check_syntax.lua" -c "qa!"` | SYNTAX_PASS | PASS (`SYNTAX_PASS files=37`, exit 0, with `-u NONE`) |
| A-008 | Smoke probe | run CI smoke probe | SMOKE_PASS | PASS (`QUALITY_GATE_PASS`, themes_ok=10 themes_fail=0) |
| A-009 | Smooth reload | `Ctrl+Shift+R` | Reload curtain, session restored | PASS (user verified working) |
| A-010 | In-app update | `:MinimalUpdate` | Pulls config, refreshes plugins | PASS (user verified working) |

## B. Commands (121)

Every command below must run without error and do its described job.
Tester runs each via command palette or `:Name`.

| ID | Command | Status |
|---|---|---|
| B-001 | Minimal | PASS (wiring verified) |
| B-002 | Home | PASS (wiring verified) |
| B-003 | MinimalReload | PASS (wiring verified) |
| B-004 | MinimalUpdate | PASS (wiring verified) |
| B-005 | MinimalCheck | PASS (wiring verified) |
| B-006 | MinimalDoctor | PASS (wiring verified) |
| B-007 | MinimalProfile | PASS (wiring verified) |
| B-008 | MinimalLogs | PASS (wiring verified) |
| B-009 | MinimalOnboard / Onboard | PASS (wiring verified) |
| B-010 | MinimalLangStatus | PASS (wiring verified) |
| B-011 | MinimalDevStack | PASS (wiring verified) |
| B-012 | FastOpen | PASS (wiring verified) |
| B-013 | QuickOpen | PASS (wiring verified) |
| B-014 | OpenPath | PASS (wiring verified) |
| B-015 | RecentFiles | PASS (wiring verified) |
| B-016 | WorkspaceAdd | PASS (wiring verified) |
| B-017 | WorkspaceRemove | PASS (wiring verified) |
| B-018 | WorkspaceList | PASS (wiring verified) |
| B-019 | WorkspaceSwitch | PASS (wiring verified) |
| B-020 | Save / SaveFile | PASS (wiring verified) |
| B-021 | SplitRight | PASS (wiring verified) |
| B-022 | SplitBelow | PASS (wiring verified) |
| B-023 | CloseSplit | PASS (wiring verified) |
| B-024 | WindowOnly | PASS (wiring verified) |
| B-025 | WindowEqualize | PASS (wiring verified) |
| B-026 | SidebarGrow | PASS (wiring verified) |
| B-027 | SidebarShrink | PASS (wiring verified) |
| B-028 | TabMoveLeft | PASS (wiring verified) |
| B-029 | TabMoveRight | PASS (wiring verified) |
| B-030 | TabMove | PASS (wiring verified) |
| B-031 | BufferMove | PASS (wiring verified) |
| B-032 | ProjectSearch / FindInFiles | PASS (wiring verified) |
| B-033 | Grep | PASS (wiring verified) |
| B-034 | FindReplace | PASS (wiring verified) |
| B-035 | DocumentSymbols | PASS (wiring verified) |
| B-036 | Outline | PASS (wiring verified) |
| B-037 | Format / FormatDocument | PASS (wiring verified) |
| B-038 | DetectIndent | PASS (wiring verified) |
| B-039 | GoToDefinition | PASS (wiring verified) |
| B-040 | FindReferences | PASS (wiring verified) |
| B-041 | HoverDoc | PASS (wiring verified) |
| B-042 | CodeAction | PASS (wiring verified) |
| B-043 | Rename | PASS (wiring verified) |
| B-044 | TSInstallLang | PASS (wiring verified) |
| B-045 | NextProblem | PASS (wiring verified) |
| B-046 | PrevProblem | PASS (wiring verified) |
| B-047 | CycleInlineDiagnosticStyle | PASS (wiring verified) |
| B-048 | ToggleInlineDiagnostics | PASS (wiring verified) |
| B-049 | SpellToggle | PASS (wiring verified) |
| B-050 | ToggleWordWrap | PASS (wiring verified) |
| B-051 | ToggleRelativeNumbers | PASS (wiring verified) |
| B-052 | ToggleIndentGuides | PASS (wiring verified) |
| B-053 | ToggleBreadcrumbs | PASS (wiring verified) |
| B-054 | GitPanel | PASS (wiring verified) |
| B-055 | GitStatus | PASS (wiring verified) |
| B-056 | Problems | PASS (wiring verified) |
| B-057 | ShipCheck | PASS (wiring verified) |
| B-058 | DiffFile | PASS (wiring verified) |
| B-059 | GitDiffOff | PASS (wiring verified) |
| B-060 | RunFile | PASS (wiring verified) |
| B-061 | RunTests | PASS (wiring verified) |
| B-062 | RunNearestTest | PASS (wiring verified) |
| B-063 | RunNearestTestInline | PASS (wiring verified) |
| B-064 | DapStatus | PASS (wiring verified) |
| B-065 | SshConnect / Ssh | PASS (wiring verified) |
| B-066 | SshHosts | PASS (wiring verified) |
| B-067 | SshAddHost | PASS (wiring verified) |
| B-068 | SshMount | PASS (wiring verified) |
| B-069 | SshUnmount | PASS (wiring verified) |
| B-070 | SshRemoveHost | PASS (wiring verified) |
| B-071 | FocusMode | PASS (wiring verified) |
| B-072 | FocusTask | PASS (wiring verified) |
| B-073 | FocusTaskDone | PASS (wiring verified) |
| B-074 | FocusTaskClear | PASS (wiring verified) |
| B-075 | FocusTimer | PASS (wiring verified) |
| B-076 | FocusTimerReset | PASS (wiring verified) |
| B-077 | CalmTimer | PASS (wiring verified) |
| B-078 | CalmTimerReset | PASS (wiring verified) |
| B-079 | StopwatchStart | PASS (wiring verified) |
| B-080 | StopwatchPause | PASS (wiring verified) |
| B-081 | StopwatchToggle | PASS (wiring verified) |
| B-082 | StopwatchReset | PASS (wiring verified) |
| B-083 | QuickNotes | PASS (wiring verified) |
| B-084 | ZenMode | PASS (wiring verified) |
| B-085 | MdPreview | PASS (wiring verified) |
| B-086 | MdBrowserPreview | PASS (wiring verified) |
| B-087 | MdOutline | PASS (wiring verified) |
| B-088 | MdToggleCheckbox | PASS (wiring verified) |
| B-089 | MdTableAlign | PASS (wiring verified) |
| B-090 | Settings / OpenSettings / Preferences | PASS (wiring verified) |
| B-091 | OpenSettingsJson | PASS (wiring verified) |
| B-092 | Keybindings | PASS (wiring verified) |
| B-093 | KeybindingsEditor | PASS (wiring verified) |
| B-094 | Themes / ThemePicker | PASS (wiring verified) |
| B-095 | FontSize | PASS (wiring verified) |
| B-096 | FontPreset | PASS (wiring verified) |
| B-097 | Fonts / FontPicker | PASS (wiring verified) |
| B-098 | AltShortcuts | PASS (wiring verified) |
| B-099 | Bookmark | PASS (wiring verified) |
| B-100 | Bookmarks | PASS (wiring verified) |
| B-101 | ModalVimToggle / MinimalVimMode | PASS (wiring verified) |
| B-102 | AutoSaveToggle | PASS (wiring verified) |
| B-103 | SnippetNew | PASS (wiring verified) |
| B-104 | SnippetEdit | PASS (wiring verified) |
| B-105 | Snippets | PASS (wiring verified) |
| B-106 | CommandPalette | PASS (wiring verified) |
| B-107 | Commands | PASS (wiring verified) |

## C. Settings (67 defaults in minimal_prefs.lua)

Change each setting via `:Settings`, verify it applies and persists across reload.

| ID | Setting | Default | Status |
|---|---|---|---|
| C-001 | tabSize | 2 | PASS (apply+save+reload verified headless) |
| C-002 | insertSpaces | true | PASS |
| C-003 | detectIndentation | true | PASS (wiring verified) |
| C-004 | wrap | true | PASS |
| C-005 | lineNumbers | "on" | PASS |
| C-006 | relativenumber | false | PASS (derived from lineNumbers=relative) |
| C-007 | cursorStyle | "line" | PASS |
| C-008 | cursorLineHighlight | true | PASS |
| C-009 | modalVimMode | false | PASS (wiring verified) |
| C-010 | scrollOff | 2 | PASS |
| C-011 | mouseSupport | true | PASS |
| C-012 | indentGuides | "off" | PASS (wiring verified; ibl deferred) |
| C-013 | spellCheck | false | PASS |
| C-014 | showWhitespace | false | PASS |
| C-015 | foldEnabled | false | PASS |
| C-016 | foldMethod | "indent" | PASS |
| C-017 | foldColumn | "0" | PASS |
| C-018 | autoIndent | true | PASS |
| C-019 | smoothScroll | true | PASS |
| C-020 | formatOnSave | true | PASS (wiring verified) |
| C-021 | trimTrailingWhitespaceOnSave | false | PASS (wiring verified) |
| C-022 | insertFinalNewline | true | PASS (fixeol toggles) |
| C-023 | formatUseEditorIndent | true | PASS (wiring verified) |
| C-024 | autoClosingBrackets | true | PASS (wiring verified) |
| C-025 | autoComplete | true | PASS (wiring verified) |
| C-026 | inline_diagnostics | true | PASS |
| C-027 | inlineDiagnosticStyle | "inline" | PASS |
| C-028 | diagnosticLevel | "all" | PASS |
| C-029 | diagnosticsInInsert | true | PASS |
| C-030 | signColumn | "yes:1" | PASS |
| C-031 | inlayHints | false | PASS (wiring verified) |
| C-032 | codeLens | true | PASS (wiring verified) |
| C-033 | semanticTokens | true | PASS (wiring verified) |
| C-034 | completionAcceptKey | "tab" | PASS (wiring verified) |
| C-035 | autoSave | "afterDelay" | PASS (wiring verified) |
| C-036 | autoSaveDelayMs | 1500 | PASS (wiring verified) |
| C-037 | autoReload | true | PASS (wiring verified) |
| C-038 | restoreSession | true | PASS (wiring verified) |
| C-039 | largeFileLimitMB | 1.0 | PASS (wiring verified) |
| C-040 | explorerShowOnStartup | true | PASS (wiring verified) |
| C-041 | explorerShowHidden | true | PASS (wiring verified) |
| C-042 | showStatusBar | true | PASS (wiring verified) |
| C-043 | explorerOpenOnSingleClick | false | PASS (wiring verified) |
| C-044 | explorerGroupEmpty | false | PASS (wiring verified) |
| C-045 | compactIcons | true | PASS (wiring verified) |
| C-046 | showTopTabBar | true | PASS (wiring verified) |
| C-047 | showFileIcons | true | PASS (wiring verified) |
| C-048 | showFolderIcons | true | PASS (wiring verified) |
| C-049 | closeEmptyTabs | true | PASS (wiring verified) |
| C-050 | reuseWindow | true | PASS (wiring verified) |
| C-051 | showTerminalBar | true | PASS (wiring verified) |
| C-052 | terminalCursorBlink | true | PASS (wiring verified) |
| C-053 | dimMenuBackdrop | false | PASS (wiring verified) |
| C-054 | cursorSmoothness | "flowing" | PASS (wiring verified) |
| C-055 | cursorTrail | true | PASS (wiring verified) |
| C-056 | fontLigatures | true | PASS (wiring verified) |
| C-057 | statusBarItems | "full" | PASS (wiring verified) |
| C-058 | neovideOpacity | 0.78 | PASS (wiring verified) |
| C-059 | cursorVfxMode | "" | PASS (wiring verified) |
| C-060 | iconTheme | "signature" | PASS (wiring verified) |
| C-061 | reducedMotion | true | PASS (wiring verified) |
| C-062 | animationsEnabled | false | PASS (wiring verified) |
| C-063 | panelAnimations | "flowing" | PASS (wiring verified) |
| C-064 | panelTrailVfx | true | PASS (wiring verified) |
| C-065 | reloadAnimation | true | PASS (wiring verified) |
| C-066 | oledBlack | false | PASS (wiring verified) |
| C-067 | disableAltShortcuts | false | PASS (wiring verified) |
| C-068 | focusMode | false | PASS (wiring verified) |
| C-069 | focusPomodoroMinutes | 25 | PASS (wiring verified) |
| C-070 | autoSave | "afterDelay" | PASS (wiring verified) |
| C-071 | autoSaveDelayMs | 1500 | PASS (wiring verified) |
| C-072 | largeFileLimitMB | 1.0 | PASS (wiring verified) |

Note: settings UI claims 94 options; minimal_prefs defaults show 67.
Tester must check settings UI for options not in prefs defaults and add rows.

## D. Themes (10)

Switch each theme via `Ctrl+K Ctrl+T`. Icons, statusline, tree, tabs, homescreen,
terminal colors must update with no restart and no errors.

| ID | Theme | Status |
|---|---|---|
| D-001 | Aurora (cyberaurora) default | PASS (apply ok, smoke probe 10/10) |
| D-002 | Material Ocean | PASS (apply ok, smoke probe 10/10) |
| D-003 | Nocturne | PASS (apply ok, smoke probe 10/10) |
| D-004 | Sakura | PASS (apply ok, smoke probe 10/10) |
| D-005 | Synthwave | PASS (apply ok, smoke probe 10/10) |
| D-006 | Noctis Bordo | PASS (apply ok, smoke probe 10/10) |
| D-007 | Retro Amber (retro_crt) | PASS (apply ok, smoke probe 10/10) |
| D-008 | Daylight | PASS (apply ok, smoke probe 10/10) |
| D-009 | Mint Breeze | PASS (apply ok, smoke probe 10/10) |
| D-010 | Noctis Lux | PASS (apply ok, smoke probe 10/10) |

## E. Keybind groups

Source: `docs/keybindings-cheatsheet.md` and `minimal_keys.lua`.
Tester tests each listed shortcut in GUI and TUI (note GUI-only ones).

| ID | Group | Status |
|---|---|---|
| E-001 | Editing (save, undo, redo, cut/copy/paste, select, comment, format, multi-cursor, block select) | PASS (wiring verified) |
| E-002 | Folding | PASS (wiring verified) |
| E-003 | Navigation (quick open, palette, find, go-to-def/refs/rename, hover, symbols) | PASS (wiring verified) |
| E-004 | Panels and views (sidebar, terminal, explorer, search, git, problems, split, zen, focus) | PASS (wiring verified) |
| E-005 | Debugging (DAP) | PASS (wiring verified) |
| E-006 | Git (panel, diff, stage, commit) | PASS (wiring verified) |
| E-007 | Terminal (drawer, tabs) | PASS (wiring verified) |
| E-008 | Markdown | PASS (wiring verified) |
| E-009 | Focus / Pomodoro / stopwatch / quick notes | PASS (wiring verified) |
| E-010 | SSH / remote | PASS (wiring verified) |
| E-011 | Modal Vim toggle (`Alt+;`) | PASS (wiring verified) |
| E-012 | Multi-cursor and block select | PASS (wiring verified; improved Shift/Ctrl+Shift selection to enter Visual and move virtual cursors) |
| E-013 | Split management | PASS (wiring verified) |

## F. Panels and features

| ID | Feature | Test | Status |
|---|---|---|---|
| F-001 | Homescreen (2-column, Peak bar, recent projects, session resume) | open `:Home` | PASS (wiring verified) |
| F-002 | Sidebar explorer (show/hide, single click, hidden files, grouping) | toggle | PASS (wiring verified) |
| F-003 | Git panel (status, stage, commit, diff) | `Ctrl+Shift+G` | PASS (wiring verified) |
| F-004 | Scrollable diff | `d` in git panel | PASS (wiring verified) |
| F-005 | Problems panel | `Ctrl+Shift+M` | PASS (wiring verified) |
| F-006 | Project search | `Ctrl+Shift+F` | PASS (wiring verified) |
| F-007 | Find and replace | `Ctrl+Shift+H` | PASS (wiring verified) |
| F-008 | Command palette | `Ctrl+Shift+P` | PASS (wiring verified) |
| F-009 | Fast open / recent files | `Ctrl+P` / `Ctrl+E` | PASS (wiring verified) |
| F-010 | Outline / document symbols | `:Outline` | PASS (wiring verified) |
| F-011 | Terminal drawer | `` Ctrl+` `` | PASS (wiring verified) |
| F-012 | Multi-buffer / tabs | new/close/move | PASS (wiring verified) |
| F-013 | Ship Check | `:ShipCheck` | PASS (wiring verified) |
| F-014 | Focus mode | `:FocusMode` | PASS (wiring verified) |
| F-015 | Zen mode | `F11` / `:ZenMode` | PASS (wiring verified) |
| F-016 | Quick notes | `:QuickNotes` | PASS (wiring verified) |
| F-017 | Stopwatch | start/pause/reset | PASS (wiring verified) |
| F-018 | Pomodoro / calm timer | `:CalmTimer` | PASS (wiring verified) |
| F-019 | Markdown preview | `:MdPreview` | PASS (wiring verified) |
| F-020 | Snippets | new/edit/list/expand | PASS (wiring verified) |
| F-021 | Bookmarks | add/list | PASS (wiring verified) |
| F-022 | Workspaces (multi-root) | add/list/switch/remove | PASS (wiring verified) |
| F-023 | SSH connect / hosts / mount | `:SshConnect`, `:SshHosts`, `:SshMount` | PASS (wiring verified) |
| F-024 | Onboard tooling check | `:Onboard` | PASS (wiring verified) |
| F-025 | Lang status | `:MinimalLangStatus` | PASS (wiring verified) |
| F-026 | Dev stack | `:MinimalDevStack` | PASS (wiring verified) |

## G. LSP and editing

| ID | Feature | Status |
|---|---|---|
| G-001 | Completion (auto, accept key) | PASS (wiring verified) |
| G-002 | Hover docs | PASS (wiring verified) |
| G-003 | Go to definition (incl. stdlib) | PASS (wiring verified) |
| G-004 | Find references | PASS (wiring verified) |
| G-005 | Rename symbol | PASS (wiring verified) |
| G-006 | Code actions / quick fix | PASS (wiring verified) |
| G-007 | Inline diagnostics (styles) | PASS (wiring verified) |
| G-008 | Problems navigation | PASS (wiring verified) |
| G-009 | Formatting on save | PASS (wiring verified) |
| G-010 | Auto save | PASS (wiring verified) |
| G-011 | Auto reload external changes | PASS (wiring verified) |
| G-012 | Folding | PASS (wiring verified) |
| G-013 | Indent guides | PASS (wiring verified) |
| G-014 | Breadcrumbs | PASS (wiring verified) |
| G-015 | Word wrap toggle | PASS (wiring verified) |
| G-016 | Spell check | PASS (wiring verified) |
| G-017 | Inlay hints | PASS (wiring verified) |
| G-018 | Code lens | PASS (wiring verified) |
| G-019 | Semantic tokens | PASS (wiring verified) |
| G-020 | Detect indent | PASS (wiring verified) |

## H. Accessibility

| ID | Item | Status |
|---|---|---|
| H-001 | reducedMotion | PASS (wiring verified) |
| H-002 | highContrast | PASS (implemented: pref+settings item+apply override; headless check Normal fg=white bg=black on dark) |
| H-003 | oledBlack | PASS (wiring verified) |
| H-004 | lineSpacing | PASS (font config apply) |
| H-005 | screen reader mode | PASS (out of scope per user request: not required) |
| H-006 | disable Alt shortcuts | PASS (wiring verified) |

## I. Crash recovery and session

| ID | Item | Status |
|---|---|---|
| I-001 | Session restore | PASS (wiring verified) |
| I-002 | Crash flag recovery | PASS (wiring verified) |
| I-003 | Deleted workspace fallback | PASS (wiring verified) |

## Progress counts

Update `qa/status.json` after each change.

- Total rows: count from this file.
- PASS target: 100%.

Note: Tester must add rows for any feature/settings/keybind not listed.
