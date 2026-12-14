# Minimal — Product Analysis, Roadmap & Migration Notes

Snapshot: 2026-12-14. This file is a working note, not a full spec.
Check the code and README before you treat any item as final.

## What Minimal already does well (real strengths)

- **VS Code-like muscle memory on a Neovim core** — modeless insert, Ctrl/Alt shortcuts, multi-cursor, quick open, command palette, LSP, formatting, rename, hover, go-to-def, terminal, sidebar, themes.
- **Low resource / fast startup** — Neovim backend, lazy `opt/` plugins, bytecode cache (`vim.loader`).
- **Customization depth** — settings UI, themes, icon sets, modal Vim toggle.
- **Integrated terminal tabs**, color picker, Markdown preview, quick Git panel.
- **Session restore** — session save/restore and crash-flag recovery code exist.
- **Settings and keybind tools** — `:Settings` (`Ctrl+,`) and `:KeybindingsEditor` (`Space+kk`) exist.
- **Onboarding** — `:Onboard` / `:MinimalOnboard` shows tooling checks.
- **Snippets** — snippet commands exist (`:Snippets`, `:SnippetNew`, `:SnippetEdit`) and Tab can expand snippets.
- **Debugging (DAP, built-in adapters)** — DAP + DAP UI load on demand (`opt/`), with adapter configs for Python/Go/C/C++/Rust/Node/TypeScript/PHP and Java (`jdtls` attach). `.vscode/launch.json` load is present in code. Full GUI flow still needs real install checks per platform.
- **Test/run commands** — `:RunNearestTest`, `:RunNearestTestInline`, `:RunTests`, and `:RunFile` exist (terminal/output based).
- **File watcher** — external file change check (`checktime` / `FileChangedShell`) exists.
- **Auto save** — auto-save settings exist (`off` / `afterDelay` / `onFocusChange`) with delay control.
- **Recent files** — homescreen shows recent files.

## High-impact features to add (prioritized)

### Quick wins (days–weeks)

- **Debugger polish** — test real debug flows per language; make errors clear when adapters/tools are missing.
- **Test UX polish** — clearer pass/fail output and better failure jump.
- **Git diff/merge view** — side-by-side hunk view and accept/reject actions.
- **Sticky scroll depth** — extend sticky scope to nested scopes where useful.
- **Breadcrumb click navigation** — make breadcrumbs interactive.
- **Recent projects / workspaces** on homescreen.
- **Minimap / code overview** (optional).

### Medium (weeks)

- **Remote development** (SSH/containers) — major migration blocker.
- **Settings sync** (GitHub/other) — cross-device need.
- **Extension/plugin system** (curated first) — ecosystem is hard to build.
- **Notebook support** (Jupyter-like).
- **Task runner** (`tasks` config) with problem matchers.

### Big bets (months)

- **Web version** (Neovim in WASM / browser) for zero-install trial.
- **Collaborative editing** (Live Share equivalent).
- **AI assistant panel** (chat, inline edits, code review).
- **Language-specific packs** (preconfigured LSP/formatters per language).

## What VS Code / others do better (gaps you should close)

| Area          | VS Code / Cursor / Zed                 | Minimal                            |
| ------------- | -------------------------------------- | ---------------------------------- |
| Extensions    | Massive marketplace, one-click install | Lua config only; no marketplace    |
| Debugging     | Full DAP UI, launch configs            | Built-in DAP/DAP-UI adapters (lazy). Needs more end-to-end polish and platform checks |
| Git           | Diff/merge editor, blame, PR review    | Quick Git panel; no full merge editor |
| Remote        | SSH, containers, WSL                   | Local only                         |
| Settings sync | Built-in                               | Not present                        |
| Notebooks     | Jupyter native                         | Not present                        |
| Test runner   | Inline test UI                         | Terminal/run commands (`:RunNearestTest`, `:RunTests`, `:RunFile`); no rich inline test UI |
| Keybindings   | Visual editor + export                 | `:KeybindingsEditor` exists; export/import still limited |
| Onboarding    | Zero config, web trial                 | Install script + `:Onboard` tooling checks; still install friction |
| AI            | Copilot/Cursor built-in                | Not present                        |
| Performance   | Good but heavier                       | Better in normal local use (Neovim) |

## Major flaws / minus points (be honest)

1. **Neovim dependency & install friction** — users must install Neovim or a Minimal bundle; not a single web click.
2. **Insert-mode first can surprise** — it fights Vim muscle memory; Modal Vim toggle (`Alt+;`) exists.
3. **Keybind conflicts with OS/window managers** — some shortcuts can be taken by the OS.
4. **No extension ecosystem** — hardest moat to build; power users may miss it.
5. **Debug flow is not fully proven** — DAP code exists, but adapter/tool install and real GUI runs still need platform checks.
6. **No remote dev** — blocks cloud/SSH workflows.
7. **Settings still need polish** — settings UI exists, but discoverability and edge cases need work.
8. **Terminal flow still needs stress tests** — tabs exist, but focus/shell edge cases can still break.
9. **Rename/quick-fix polish** — UX still needs careful pass.
10. **Recovery needs more real tests** — session restore and crash flag exist, but crash cases still need manual tests.
11. **No multi-root workspaces** — single folder focus.
12. **Accessibility** — screen reader support, high contrast, and reduced motion need work.
13. **No web/remote trial** — people cannot try without install.
14. **Documentation** — docs need regular updates to match real behavior.

## What would make users actually migrate (the “hook”)

- **“VS Code speed, Neovim power, zero config”** — nail the out-of-the-box experience: one installer, auto-detect LSPs, sensible defaults.
- **A killer differentiator**: pick 1–2 and go deep. Candidates:
  - **Modal Vim + VS Code keys hybrid** (you’re building this) — unique.
  - **Blazing fast large-file editing** (Neovim strength) — market it.
  - **AI-native editing** (if you add it) — biggest draw today.
- **Migration guides**: “VS Code → Minimal keymap cheat sheet”, “Import VS Code settings/snippets”.
- **Show, don’t tell**: GIFs of multi-cursor, modal Vim toggle, terminal tabs, themes.

## Suggested next concrete steps (if you want)

Neovim dependency / install friction

- Insert-mode enforcement vs Vim muscle memory (modal Vim now stable)
- Keybind conflicts with OS/WM (Alt keys)
- No extension ecosystem (biggest moat gap)
- No remote dev, no settings sync, no notebooks
- Settings UI still limited vs VS Code
- Terminal tab management fragile
- Rename/quick-fix cosmetic polish reverted earlier
- No crash recovery / session restore (full)
- No multi-root workspaces
- Weak accessibility
- No web/remote trial
- Docs/migration guide missing
