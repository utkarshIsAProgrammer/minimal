# Minimal vs. other Neovim distributions

Compared as of December 2026. Minimal is a solo-developer project (9 GitHub stars, MIT, first release November 2026). The numbers below are approximate and change often.

Minimal's own strengths are listed first so the rest is read in context.

## What Minimal has that the others do not

- **VS Code keys by default.** Insert-first mode. `Ctrl+S`, `Ctrl+P`, `Ctrl+Shift+P`, `Ctrl+B`, multi-cursor, block select. Vim mode is opt-in (`Alt+;`).
- **A shipped GUI.** Neovide bundle included. Minimal is GUI-only — there is no terminal frontend (this is a limitation).
- **Isolated profile.** `NVIM_APPNAME=minimal`. `~/.config/nvim` is never read or changed.
- **Settings UI + visual keybindings editor.** 67 options, no Lua needed.
- **Home screen with a 24-hour Peak work bar** plus focus, Pomodoro, calm, stopwatch and quick notes.
- **Ship Check.** One gate: errors + Git + format + tests.
- **In-app updater.** `:MinimalUpdate` pulls config, refreshes plugins, clears bytecode cache.
- **SSH/remote support.** `:SshConnect`, saved hosts, OSC52 clipboard over SSH, SSHFS mount helpers.
- **Terminal color sync.** OSC 11 matches the terminal background to the theme.
- **MIT license.** LazyVim is Apache-2.0; AstroVim, NvChad and LunarVim are GPL-3.0.

## What every competitor has that Minimal lacks

- A large community and contributor base (thousands of stars, many maintainers).
- Deep documentation and tutorials.
- An "extras" or language-pack system (LazyVim `:LazyExtras`, AstroCommunity packs).
- AI assistant integration (Copilot, Codeium, Tabnine) — present in LunarVim and nvimdots.
- A wide theme catalog (NvChad ships ~70-90 compiled themes; Minimal ships 11).
- Faster startup in the best cases (NvChad targets 0.02-0.07s; Minimal is ~22ms).
- Mature, battle-tested LSP/DAP wiring and edge-case fixes.

---

## LazyVim

Stars: ~27.7k. License: Apache-2.0. Minimum Neovim: 0.11.2. Plugin manager: lazy.nvim. Maintainer: mostly one (folke).

**Better than Minimal**
- Maturity and stability. Years of use, pinned plugins via `lazy-lock.json`.
- Customization model: override plugin specs in `lua/plugins/`. Small, readable diffs.
- `:LazyExtras`: 115 extras, 49 language packs, toggled without editing Lua.
- Completion (blink.cmp), picker (snacks.picker), format-on-save, which-key menus.
- Documentation depth and community size.

**Extra (vs Minimal)**
- `:Lazy` plugin manager UI, `:Mason` tool installer, session restore (`:LazyExtras`).
- Snacks integration (dashboard, explorer, picker, terminal).
- Versioned, pinned plugin set.

**What Minimal lacks vs LazyVim**
- Extras/language-pack system.
- Community and docs.
- The "override specs" workflow Vim users expect.

**Minimal advantages over LazyVim**
- VS Code keys by default; GUI bundle; isolated profile; settings UI; Ship Check; in-app updater; SSH helpers.

## AstroNvim

Stars: ~14.5k. License: GPL-3.0. Minimum Neovim: 0.11+ (no nightly). Plugin manager: lazy.nvim.

**Better than Minimal**
- Polished default UI (Heirline statusline, bufferline, tabline).
- AstroCommunity: 40+ language packs and a community plugin marketplace.
- Modularity: AstroCore, AstroUI, AstroLSP as separate, well-defined layers.
- IDE breadth out of the box (Neo-tree, Toggleterm, Snacks Picker, None-ls, nvim-dap).

**Extra (vs Minimal)**
- AstroCommunity marketplace and packs.
- AstroLSP: centralized LSP configuration engine.
- Community-contributed niche language support.

**What Minimal lacks vs AstroNvim**
- Community plugin marketplace.
- UI polish maturity (statusline/tabline ecosystem).
- Modular LSP engine.

**Minimal advantages over AstroNvim**
- VS Code keys; GUI bundle; isolated profile; settings UI; MIT license; SSH helpers; focus/productivity widgets.

## NvChad

Stars: ~28.5k. License: GPL-3.0. Minimum Neovim: 0.11. Plugin manager: lazy.nvim. Last tagged release: v2.5 (2024).

**Better than Minimal**
- Startup speed: targets 0.02-0.07s; Minimal is ~22ms.
- Theme catalog: ~70-90 compiled themes via base46 vs Minimal's 10.
- Theme engine performance: base46 compiles highlights to bytecode.
- Visual identity and UI polish (statusline, tabufline, cheatsheets).

**Extra (vs Minimal)**
- base46 compiled theme engine with ~70-90 themes.
- Tabufline (tabline + bufferline manager).
- Cheatsheet UI, theme switcher with live reload.

**What Minimal lacks vs NvChad**
- Speed (startup and theme switching).
- Theme breadth.
- Mature UI components.

**Minimal advantages over NvChad**
- VS Code keys; GUI bundle; isolated profile; settings UI; Ship Check; in-app updater; SSH helpers; active release cadence (beta 2026); MIT license.

## LunarVim

Stars: ~19.3k. Status: maintenance/coast mode since 2025 (original creator moved to AstroNvim). License: GPL-3.0.

**Better than Minimal**
- Completeness out of the box: DAP, AI assistants (Copilot, Tabnine, Codeium), terminal, file explorer, fuzzy finder.
- Isolated install story: ships its own `lvim` binary, like Minimal's `NVIM_APPNAME=minimal`. Your `~/.config/nvim` stays untouched.
- Abstraction layer reduces boilerplate for LSP/completion setup.

**Extra (vs Minimal)**
- `lvim` command (separate binary).
- AI assistant plugins built in.
- Toggle plugins on/off in `config.lua`.

**What Minimal lacks vs LunarVim**
- AI assistant integration.
- Abstraction layer (LunarVim wraps LSP/completion; Minimal wires plugins directly).
- Documentation and community (though both are shrinking for LunarVim).

**Minimal advantages over LunarVim**
- Actively developed (2026 releases, SSH support, TUI fixes).
- VS Code keys by default; GUI bundle; settings UI; Ship Check; in-app updater.
- Does not depend on a fragile abstraction layer that breaks on upstream API changes.
- MIT license.

**Why LunarVim is the nearest target:** it is unmaintained, and Minimal offers a similar "isolated, doesn't touch your config" story plus modern features. Users leaving LunarVim are the most likely to try Minimal.

## kickstart.nvim

Stars: ~31.7k. License: MIT. Not a distribution (explicitly states so). Single `init.lua`, fully documented.

**Better than Minimal**
- Teaches Neovim end to end. Readable in one file.
- MIT license, tiny footprint.

**Extra (vs Minimal)**
- Nothing: it is a starter, not a product.

**What Minimal lacks vs kickstart.nvim**
- Nothing meaningful. Different goal.

**Minimal advantages over kickstart.nvim**
- Ready-to-use product: GUI, settings UI, themes, Git panel, updater, SSH helpers.

## SpaceVim

Status: archived February 2025. Vim Script. Layer-based.

**Better than Minimal**
- Vim + Neovim compatibility (legacy).

**Extra (vs Minimal)**
- Layer system (language/feature bundles).

**What Minimal lacks vs SpaceVim**
- Nothing. SpaceVim is archived and slower.

**Minimal advantages over SpaceVim**
- Pure Lua, modern Neovim (0.12/0.13), active development, faster.

## nvimdots (ayamir)

Stars: ~3.4k. License: BSD-3. Structured Lua config with a branch per Neovim version.

**Better than Minimal**
- AI adapter settings (CodeCompanion, Copilot/OpenAI prediction).
- Version-branch strategy (main = 0.12, separate branches for 0.10/0.11/0.13 nightly).
- Mature, structured config.

**Extra (vs Minimal)**
- AI integration.
- Branch-per-version support.

**What Minimal lacks vs nvimdots**
- AI integration.
- Version-branch strategy.

**Minimal advantages over nvimdots**
- VS Code keys; GUI bundle; settings UI; isolated profile; SSH helpers; in-app updater.

---

## Nearest to beat

**LunarVim.** It is in maintenance/coast mode (unmaintained since 2025), and Minimal shares its "isolated install, your config stays untouched" positioning. Minimal adds VS Code keys, a GUI bundle, a settings UI, Ship Check, an in-app updater and SSH support. The gap that remains is AI assistant integration and documentation/community size.

## Minimal's biggest gaps vs. the field

1. **Community and docs.** 9 stars vs 14k-28k. Single maintainer.
2. **Theme breadth.** 11 themes vs 60-90.
3. **Startup speed.** ~22ms (competitive with NvChad's 0.02-0.07s).
4. **AI integration.** None yet (Copilot/Codeium/Tabnine).
5. **Extras/language-pack system.** No `:LazyExtras`-style toggles.
6. **Extension marketplace.** No marketplace at all; Neovim plugins only.
7. **GUI polish.** Border/padding, motion and Ctrl+Shift keybind handling in the Neovide window.

## Honest summary

Minimal is not trying to out-feature LazyVim or out-speed NvChad. It targets a different user: someone coming from VS Code who wants familiar keys, a fast native GUI, zero config, and an isolated profile. Against that goal, the closest competitor to displace is LunarVim, which is unmaintained and shares the isolation story. The main work left is community growth, docs, themes, AI integration and GUI polish.
