# Minimal — Product Analysis, Roadmap & Migration Notes

## What Minimal already does well (real strengths)

- **VS Code-like muscle memory on a Neovim core** — modeless insert, Ctrl/Alt shortcuts, multi-cursor, quick open, command palette, LSP, formatting, rename, hover, go-to-def, terminal, sidebar, themes.
- **Low resource / fast startup** — single Lua config, no Electron, Neovim backend.
- **Customization depth** — many settings, themes, icon sets, modal Vim toggle.
- **Integrated terminal tabs**, color picker, markdown preview, git quick panel.

## High-impact features to add (prioritized)

### Quick wins (days–weeks)

- **Snippet manager UI** (create/edit snippets, not just LSP snippets) + snippet tab-stops.
- **Auto-save** (after delay / on focus change) + dirty indicator polish.
- **Bracket/quote auto-close & surround** (already partly there; make it robust and configurable).
- **Sticky scroll** (show enclosing function at top) — you have sticky scope header; extend to nested scopes.
- **Minimap / code overview** (optional).
- **Breadcrumbs click-to-navigate** (you have breadcrumbs; make them interactive).
- **File watcher** (reload on external change) with conflict prompt.
- **Recent files / workspaces** on homescreen.
- **Keybindings editor** (search + rebind without editing Lua).

### Medium (weeks)

- **Debug Adapter Protocol (DAP) UI**: breakpoints, step, variables, call stack — biggest gap vs VS Code.
- **Git diff/merge editor** (side-by-side, accept/reject hunks) — currently only quick git panel.
- **Test runner integration** (run nearest test, inline results, coverage) — huge for devs.
- **Remote development** (SSH/containers) — major migration blocker.
- **Settings sync** (GitHub/Google) — people expect cross-device.
- **Extension/plugin marketplace** (even a curated Lua plugin loader) — ecosystem is the moat.
- **Notebook support** (Jupyter-like) — data/ML users.
- **Task runner** (tasks.json equivalent) with problem matchers.

### Big bets (months)

- **Web version** (Neovim in WASM / browser) for zero-install trial.
- **Collaborative editing** (Live Share equivalent).
- **AI assistant panel** (chat, inline edits, code review) — many users migrate for this.
- **Language-specific packs** (preconfigured LSP/formatters per language).

## What VS Code / others do better (gaps you should close)

| Area          | VS Code / Cursor / Zed                 | Minimal                            |
| ------------- | -------------------------------------- | ---------------------------------- |
| Extensions    | Massive marketplace, one-click install | Lua config only; no marketplace    |
| Debugging     | Full DAP UI, launch configs            | Not present                        |
| Git           | Diff/merge editor, blame, PR review    | Quick panel only                   |
| Remote        | SSH, containers, WSL                   | Local only                         |
| Settings sync | Built-in                               | Not present                        |
| Notebooks     | Jupyter native                         | Not present                        |
| Test runner   | Inline test UI                         | Not present                        |
| Keybindings   | Visual editor + export                 | Edit Lua                           |
| Onboarding    | Zero config, web trial                 | Install script + Neovim dependency |
| AI            | Copilot/Cursor built-in                | Not present                        |
| Performance   | Good but heavier                       | Better (Neovim)                    |

## Major flaws / minus points (be honest)

1. **Neovim dependency & install friction** — users must install Neovim + your config; not “download and run.”
2. **Insert-mode enforcement can surprise** — forcing insert everywhere fights Vim muscle memory; the new Modal Vim toggle helps but is experimental.
3. **Keybind conflicts with OS/window managers** — Alt+U/L intercepted; you already hit this and fell back to F7/F8.
4. **No extension ecosystem** — hardest moat to build; without it, power users leave.
5. **No debugger** — blocks many professional workflows.
6. **No remote dev** — blocks cloud/SSH workflows.
7. **Settings in JSON + Lua** — less discoverable than VS Code’s settings UI; you have a settings menu but it’s still limited.
8. **Terminal tab management** — recently fixed but still fragile vs VS Code’s terminal.
9. **Rename/quick-fix polish** — cosmetic polish was reverted; UX matters for migration.
10. **No crash recovery / session restore** — VS Code restores windows/tabs after crash.
11. **No multi-root workspaces** — single folder focus.
12. **Accessibility** — screen reader support, high-contrast themes, reduced motion are weak.
13. **No web/remote trial** — people can’t try without installing.
14. **Documentation** — needs a polished docs site + migration guide from VS Code.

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

- Insert-mode enforcement vs Vim muscle memory (modal Vim still experimental)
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

