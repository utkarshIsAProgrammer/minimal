# Windows 11 Performance Report

Scope: making the Windows build of Minimal feel native — no input latency, no
freezes, correct font/icon rendering — **without changing the Linux workflow**.
Every behaviour change below is either guarded by `vim.fn.has("win32")`, lives in
a Windows-only file (`bin/minimal.cmd`), or is a portable call that behaves
identically on Linux (list-form `git` instead of a shell string).

All numbers were measured on the affected machine with:

```bash
nvim --headless -u "$LOCALAPPDATA/minimal/init.lua" <file> \
  --cmd 'autocmd VimEnter * lua vim.defer_fn(function() ... end, 2500)'
```

and for the GUI-side checks by launching Neovide with `--log` and reading
`neovide_rCURRENT.log`.

---

## Summary of results

| Path | Before | After |
| --- | --- | --- |
| Sidebar header refresh (per buffer/focus change) | **1242 ms** | **2–8 ms** |
| `git` probe spawned through PowerShell | 443 ms each, and erroring | removed (list-form, cached) |
| First `i` / insert enter | **408 ms** block | **2 ms** |
| `Ctrl+S` save | **1024 ms** | **4–8 ms** |
| Font used by Neovide | `Cascadia Code,…,monospace` (family missing → warning) | `JetBrainsMono NFM:h11.5`, 0 errors |
| Cell grid | 11.49 × 23 px (fallback font metrics) | 11.5 × 26 px (configured font) |
| Check for files changed on disk | `checktime` on every `CursorHold`/`CursorHoldI` | Windows: focus/buffer switch only |
| Scrolling animation span | `neovide_scroll_animation_far_lines = 9999` | capped at 30 on Windows |
| Cursor position animation | 0.15 s glide | 0 on Windows |
| Worst case message log | Neovide "could not be loaded" font warnings | empty |

---

## Root causes

### 1. PowerShell was the shell (≈443 ms per process spawn)

`minimal_core.lua` set `shell = pwsh.exe` / `powershell.exe` on Windows. Every
shell-backed action — git probes, `:!`, formatters — paid a full PowerShell
start-up, and POSIX-style strings such as `2>/dev/null` broke under it, e.g.:

```
out-file : Could not find a part of the path 'C:\dev\null'.
```

**Fix:** Windows uses `cmd.exe` with Neovim's Windows defaults
(`/s /c`, `shellxquote = "`, `shellredir = >%s 2>&1`). PowerShell is no longer
spawned by the editor at all.

### 2. Sidebar header shelled out on every buffer/focus change

`_G.sidebar_header_text()` and `_G.refresh_sidebar_header()` each ran
`vim.fn.system("git … 2>/dev/null")` — four PowerShell spawns per refresh,
triggered by `DirChanged`, `VimEnter`, `BufEnter` and `FocusGained`.

**Fix:** a single shell-free helper runs `vim.fn.systemlist({ "git", … })`
(no shell at all, ~65 ms first call) and caches the result per directory for
10 s on Windows. The cache is invalidated on `DirChanged` (and by
`_G.invalidate_git_header_cache()`). Linux keeps its original uncached probe, so
branch information there is always live.

### 3. Neovide never used the configured font

The font was applied inside `minimal_runtime.boot_after_paint()`, i.e. after the
window existed, and `config/init.lua`'s early attempt was guarded by
`if vim.g.neovide`, a flag Neovide only sets **after** the UI attaches — so the
guard never fired. Neovide therefore started on its own default
`Cascadia Code,Cascadia Mono,Consolas,Courier New,monospace` chain. On Windows
the generic `monospace` family does not exist, producing:

```
WARN Some configured fonts could not be loaded and will be skipped:
     FontKey { family: "monospace", style: Some("Bold") }, …
```

Wrong metrics (23 px rows for an 18.67 px font) plus a full grid re-shape when
the real font landed looked like distorted, misaligned text and a redraw storm
at startup.

**Fix:**
- `config/init.lua` applies `guifont` at the very top of startup, unconditionally.
- On Windows the family is validated against `font_cache.json` and replaced by an
  installed Nerd/Mono face when the saved one is missing.
- `FontEngine.sanitize_family()` rejects non-installed **or proportional** faces
  (a saved `Arial Black` used to garble icons and break column alignment) and
  snaps to an installed monospace/Nerd font.
- On Windows the fallback chain is trimmed to the resolved family only, so the
  GUI does not log missing families and re-shape glyphs.

### 4. Insert mode blocked on LSP start-up

`BufReadPre` / `BufNewFile` / `InsertEnter` called `bootstrap_lsp_once()`
synchronously. Starting LSP clients on Windows (node/pyright/analysis child
processes) blocked the first `i` for ~400 ms.

**Fix:** on Windows the bootstrap is handed to `vim.schedule`, so the keypress is
processed first and the clients start on the next event-loop turn.

### 5. `checktime` on `CursorHold`

The file watcher ran `checktime` on `FocusGained`, `BufEnter`, `CursorHold` and
`CursorHoldI`. Inside OneDrive/Dropbox-backed folders (this profile lives in
OneDrive) every typing pause re-stats cloud placeholders, which stalls for
seconds — the classic "I press a key, then it hangs" pattern.

**Fix:** on Windows `checktime` runs on `FocusGained` and `BufEnter` only.
External-change handling still works through `FileChangedShell`.

### 6. Animation and compositing defaults tuned for Wayland

- `neovide_scroll_animation_far_lines` was `9999` in the default "flowing"
  motion preset — long jumps animated over thousands of lines.
- `neovide_position_animation_length` was `0.15`.
- `neovide_opacity` was set even when it equalled `1`.

**Fix (Windows only):** far-lines capped at 30, position animation `0`, cursor
animation capped at `0.12`. The opacity option is not written at all when it is
`1`, because setting it makes Neovide composite through a layered surface, which
is markedly slower on Win32/D3D.

### 7. Tree-sitter tried to build parsers without a compiler

`maybe_install_treesitter_parser()` ran whenever the `tree-sitter` CLI was
present. On Windows the CLI existed (installed by `install.ps1` via npm) but there
is no C toolchain, so each first-open of a new filetype cloned a parser
repository and then failed to compile it.

**Fix:** auto-install and `:TSInstallLang` now require a C toolchain
(`zig`, `gcc`, `clang`, `cc`, `cl`) and say so instead of failing silently.

### 8. Startup ordering

- Keymaps were registered *after* NvimTree/bufferline/session setup, so shortcuts
  were dead until the tree finished.
- The "keyboard safety" sweep (hundreds of `maparg` lookups) ran 5 ms after paint,
  landing in the middle of first render (measured 119 ms in one chunk).

**Fix:** `minimal_runtime.boot_after_paint()` loads `minimal_keys` first, then the
chrome; the safety sweep is deferred 200 ms.

### 9. Windows-only commands pointed at Linux paths

`:MinimalCheck`, `:MinimalUpdate` and `:MinimalProfile` used
`~/.local/share/minimal` and `/tmp/minimal-startup.log`, so on Windows they
reported everything missing or wrote nowhere.

**Fix:** they resolve through `stdpath()` (`%LOCALAPPDATA%\minimal-data`,
`stdpath("cache")`) on Windows.

### 10. Launcher opened the editor in its own folder

A shortcut launch runs `bin/minimal.cmd` with its own directory as CWD, so the
editor opened `%LOCALAPPDATA%\minimal-bin`.

**Fix:** when CWD is the launcher folder, `minimal.cmd` switches to
`%USERPROFILE%`.

---

## Files changed

| File | Change |
| --- | --- |
| `config/init.lua` | Early `guifont` application + Windows family validation |
| `config/lua/minimal_core.lua` | `cmd.exe` shell, Windows animation caps, no opacity pipeline at 1.0, scheduled LSP bootstrap, Windows `checktime` events, `stdpath()`-based commands |
| `config/lua/minimal_chrome.lua` | Shell-free cached git header probe |
| `config/lua/minimal_themes.lua` | `FontEngine.sanitize_family()`, Windows fallback-chain trimming |
| `config/lua/minimal_lsp.lua` | C toolchain guard for Tree-sitter builds |
| `config/lua/minimal_runtime.lua` | Keymaps registered before chrome |
| `config/lua/minimal_keys.lua` | Key-safety sweep deferred 200 ms |
| `bin/minimal.cmd` | Shortcut CWD guard |

## Verification

- `loadfile()` syntax check on every touched Lua file.
- Headless boot with a JavaScript and a Lua buffer: no messages, no errors,
  810 normal-mode maps, `<C-s>` / `<C-b>` bound, keymaps ready ~0.4–0.6 s after
  `VimEnter`.
- Shell sanity under `cmd.exe`: `:echo system("echo hello")` → `hello`,
  `systemlist("dir /b")` → 13 rows.
- GUI flags simulated with `let g:neovide=1`: `far_lines=30`,
  `position_anim=0`, `guifont = JetBrainsMono NFM:h11.5`.
- Neovide `--log`: final font is `JetBrainsMono NFM:h11.5`, zero `ERROR` lines.
- `minimal.cmd --version` → `Minimal Code Editor (Windows)` + `NVIM v0.12.7`.

## Known gaps

- **Neovide's GPU backend is not measured.** If the editor is still slow, the
  remaining suspect is the adapter path Neovide picks. Test with:

  ```bat
  neovide.exe --opengl -- -u "%LOCALAPPDATA%\minimal\init.lua"
  ```

  If that is smoother, make it the launcher default.
- **Neovide still applies its built-in default font for the very first frames**
  before switching to the configured one; this is Neovide's own initialisation
  order and cannot be avoided from the Lua side.
- **No Tree-sitter parsers are pre-built on Windows** because no C compiler is
  installed. Install one (`winget install zig.zig`) and run
  `:TSInstallLang javascript typescript python lua` to enable parser-based
  highlighting; without it the regex syntax fallback is used.
