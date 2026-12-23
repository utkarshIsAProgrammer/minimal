# Minimal — System Architecture

This is the map of the app. Read it before changing code.

## What Minimal is

Minimal is a Neovim distribution. It does not have its own editor engine.
It configures Neovim, adds plugins, and ships defaults.
The engine is Neovim. The plugin manager is lazy.nvim. The GUI is Neovide.

## Isolation

- App name: `minimal`.
- State dirs: `~/.config/minimal`, `~/.local/share/minimal`, `~/.cache/minimal`
  (Unix); `%LOCALAPPDATA%\minimal*` (Windows).
- `~/.config/nvim` is never read or changed.

## Entry point

- `config/init.lua` resolves runtime paths and bootstraps.
- It sets `NVIM_APPNAME=minimal` paths and loads `config/lua/minimal_core.lua`.

## Core modules (`config/lua/`)

- `minimal_core.lua`, `minimal_core_utils.lua`, `minimal_runtime.lua`:
  bootstrap, reload, `:MinimalUpdate`, shared palette/gradient/diff utilities.
- `minimal_chrome.lua`, `minimal_statusline.lua`, `minimal_homescreen.lua`:
  sidebar explorer, tabline, focus/Pomodoro bar, 2-column homescreen,
  24-hour Peak tracker.
- `minimal_ui.lua`, `minimal_ui_state.lua`: Spotlight panel, border gleam,
  reload curtain, toasts, focus restore.
- `minimal_keys.lua`, `minimal_fresh.lua`, `minimal_pickers.lua`: keymaps,
  multi-cursor, side-by-side Git diff, command palette,
  `:KeybindingsEditor`.
- `minimal_panels.lua`, `minimal_features.lua`, `minimal_terminal.lua`:
  Git panel, Problems, project search, multi-buffer, Ship Check, Fast Open,
  Outline, test runners, terminal drawer.
- `minimal_lsp.lua`, `minimal_diagnostics.lua`, `minimal_folding.lua`,
  `minimal_markdown.lua`: language tooling, inline/multiline diagnostics,
  code folding, Markdown workflows.
- `minimal_prefs.lua`, `minimal_settings.lua`, `minimal_session.lua`,
  `minimal_themes.lua`, `minimal_icons*.lua`: 94 settings store + UI,
  session persistence, 10 color themes, dynamic icon packs.

## Preferences and settings

- Defaults live in `minimal_prefs.lua` (`M.defaults`).
- Persisted to `~/.config/minimal/editor_prefs.json` (state path).
- Hot-reload: `minimal_prefs.lua` watches file mtime and applies changes.
- Type check on load: a persisted value is applied only if its type matches
  the default type.
- Settings UI: `minimal_settings.lua` (94 options).

## Themes

- Engine: `minimal_themes.lua` (`ThemeEngine`).
- 10 built-in themes. Apply with `ThemeEngine.apply_theme(id)`.
- Terminal color sync via OSC 11.

## Keymaps

- Leader key: backslash `\` (space also works).
- Defined in `minimal_keys.lua` via a `map()` helper.
- `:Keybindings` shows the live list. `:KeybindingsEditor` edits them.

## Plugin loading

- 3 core plugins + 27 optional plugins.
- Optional plugins load on demand (LSP, completion, git signs, DAP, etc.).
- This keeps boot at ~160 ms.

## Commands

- 121 user commands, registered with `vim.api.nvim_create_user_command`.
- Full list in `docs/TEST_MATRIX.md` and README.

## CI

- `ci/check_syntax.lua`: Lua syntax check in Neovim.
- `ci/smoke_probe.lua`: headless smoke test (commands exist, modules load,
  themes apply).

## Data flow (high level)

1. User launches `minimal` (wrapper sets `NVIM_APPNAME=minimal`).
2. `config/init.lua` bootstraps paths and loads core modules.
3. `minimal_prefs.lua` loads persisted prefs and applies them.
4. `minimal_keys.lua` registers keymaps.
5. Optional plugins load on first use.
6. State persists to `~/.config/minimal/` and `~/.local/share/minimal/`.