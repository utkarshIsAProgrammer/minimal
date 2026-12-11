-- =============================================================================
-- Minimal Code Editor Core (Fast Lazy Boot + Bytecode-Cached via vim.loader)
-- Crafted by indiedev
-- =============================================================================

-- =============================================================================
-- ERROR SUPPRESSION LAYER (user never sees any vim error)
-- =============================================================================
local _orig_notify = vim.notify
vim.notify = function(msg, level, opts)
  if type(msg) == "string" and (msg:match("E%d+") or msg:match("Vim:E") or msg:match("ID already taken")) then
    return
  end
  return _orig_notify(msg, level, opts)
end

vim.opt.errorbells = false
vim.opt.visualbell = false
vim.opt.shortmess:append("c")  -- don't show completion messages
vim.o.more = false  -- never block on "Press Enter" prompts
vim.o.messagesopt = "wait:0,history:500,progress:c"  -- no hit-enter prompt
vim.opt.shortmess:append("t")  -- truncate long messages
vim.opt.shortmess:append("T")  -- truncate long messages in the middle
vim.opt.cmdheight = 2  -- give room for messages
vim.opt.shortmess:append("I")  -- don't show intro
vim.opt.cmdheight = 0
vim.opt.showmode = false
vim.opt.ruler = false
vim.opt.laststatus = 2

-- Safe autocmd wrapper: callback errors never leak to user
_G.safe_autocmd = function(events, opts)
  local cb = opts.callback
  opts.callback = function(...)
    pcall(cb, ...)
  end
  -- Dedupe by callsite: re-sourcing/re-registering from the same line
  -- replaces the previous autocmd instead of stacking duplicates.
  -- NOTE: must use currentline (the call line), not linedefined (the line
  -- where the caller function was defined -- constant for chunk-level
  -- calls, which collapsed every registration into one cleared group).
  if not opts.group and not opts.buffer then
    local info = debug.getinfo(2, "Sl")
    local src = (info and info.source or "?"):gsub("[^%w]", "_")
    local grp_name = "MinimalAuto_" .. src .. "_" .. (info and info.currentline or 0)
    opts.group = vim.api.nvim_create_augroup(grp_name, { clear = true })
  end
  vim.api.nvim_create_autocmd(events, opts)
end

if not vim.g._minimal_paths_added then
  local is_win_core = (vim.fn.has("win32") == 1)
  local path_sep_core = is_win_core and ";" or ":"
  local home_dir = vim.fn.expand("~")
  local extra_paths = is_win_core
    and { (vim.env.LOCALAPPDATA or home_dir) .. "\\minimal-bin", (vim.env.APPDATA or home_dir) .. "\\npm", home_dir .. "\\go\\bin" }
    or { home_dir .. "/.local/bin", home_dir .. "/go/bin" }
  for _, p in ipairs(extra_paths) do
    local st = (vim.uv or vim.loop).fs_stat(p)
    if st and st.type == "directory" and not (vim.env.PATH or ""):find(p, 1, true) then
      vim.env.PATH = p .. path_sep_core .. (vim.env.PATH or "")
    end
  end
end

local loaded_opt_plugins = {}
local function packadd_safe(name)
  if loaded_opt_plugins[name] then return end
  local ok = pcall(vim.cmd.packadd, name)
  if ok then loaded_opt_plugins[name] = true end
  return ok
end

_G.is_editable_buffer = function(buf)
  buf = (buf and buf ~= 0) and buf or vim.api.nvim_get_current_buf()
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return false end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  return bt == ""
    and ft ~= "NvimTree"
    and ft ~= "minimal_home"
    and ft ~= "color-picker"
    and not vim.b[buf].is_picker
    and not vim.b[buf].is_homescreen
    and not vim.b[buf].is_renaming
    and vim.bo[buf].modifiable
    and not vim.bo[buf].readonly
end

local _fresh_mod = nil
_G.fresh = function()
  if not _fresh_mod then
    local ok, mod = pcall(require, "minimal_fresh")
    if ok then _fresh_mod = mod end
  end
  return _fresh_mod
end

_G.open_file_finder = function(prefix, opts)
  local f = _G.fresh()
  if f and f.open_palette then
    f.open_palette(prefix, opts)
  end
end

_G.save_file_as = function(bufnr)
  local f = _G.fresh()
  if f and f.prompt_save_as then
    f.prompt_save_as(bufnr)
  end
end

--- Natural/serial comparator for filenames and folders (e.g., 01_main.go < 02_main.go < 010_main.go).
_G.minimal_natural_name_less = function(a, b)
  if a == b then return false end
  local ia, ib = 1, 1
  local la, lb = #a, #b

  while ia <= la and ib <= lb do
    local ba = a:byte(ia)
    local bb = b:byte(ib)
    local da = (ba >= 48 and ba <= 57)
    local db = (bb >= 48 and bb <= 57)

    if da and db then
      local ja = a:find("[^0-9]", ia)
      local jb = b:find("[^0-9]", ib)
      local ea = ja and (ja - 1) or la
      local eb = jb and (jb - 1) or lb

      local na = a:sub(ia, ea):match("^0*(.*)$")
      local nb = b:sub(ib, eb):match("^0*(.*)$")
      if #na ~= #nb then
        return #na < #nb
      end
      if na ~= nb then
        return na < nb
      end

      ia = ea + 1
      ib = eb + 1
    elseif da ~= db then
      local non_digit = da and b:sub(ib, ib):lower() or a:sub(ia, ia):lower()
      local non_digit_before_digits = non_digit < "0"
      if da then
        return not non_digit_before_digits
      else
        return non_digit_before_digits
      end
    else
      local ja = a:find("[0-9]", ia)
      local jb = b:find("[0-9]", ib)
      local ea = ja and (ja - 1) or la
      local eb = jb and (jb - 1) or lb
      local len = math.min(ea - ia + 1, eb - ib + 1)

      local sa = a:sub(ia, ia + len - 1):lower()
      local sb = b:sub(ib, ib + len - 1):lower()
      if sa ~= sb then
        return sa < sb
      end

      ia = ia + len
      ib = ib + len
    end
  end

  if ia <= la or ib <= lb then
    return ia > la
  end
  return a < b
end

--- Shared nvim-tree sort configuration preserving folders-first with natural serial ordering.
_G.minimal_tree_sort = {
  sorter = function(nodes)
    table.sort(nodes, function(a, b)
      local a_dir = (a.type == "directory") or (a.type == "link" and vim.fn.isdirectory(a.absolute_path) == 1)
      local b_dir = (b.type == "directory") or (b.type == "link" and vim.fn.isdirectory(b.absolute_path) == 1)
      if a_dir ~= b_dir then
        return a_dir
      end
      return _G.minimal_natural_name_less(a.name, b.name)
    end)
  end,
  folders_first = true,
}

-- 1. General Editor Behavior & Layout
local is_win = (vim.fn.has("win32") == 1)
if is_win then
  -- cmd.exe with Neovim's Windows defaults. PowerShell costs ~450 ms per
  -- spawn (measured) and mangles POSIX-style strings such as "2>/dev/null",
  -- so every shell-backed action (git probes, :!, formatters) stalled.
  vim.opt.shell = "cmd.exe"
  vim.opt.shellcmdflag = "/s /c"
  vim.opt.shellquote = ""
  vim.opt.shellxquote = '"'
  vim.opt.shellredir = ">%s 2>&1"
else
  vim.opt.shell = "/bin/bash"              -- Force standard Bash shell instead of parent terminal shell (e.g. Zsh/Kitty)
end
vim.opt.mouse = "a"                      -- Full mouse support (click, drag to select)
vim.opt.number = true                    -- Line numbers
vim.opt.relativenumber = false           -- Clean sequential line numbers by default (toggle via Command Palette)
vim.opt.numberwidth = 3                  -- Compact line number column width
vim.opt.signcolumn = "yes:1"             -- Single crisp gutter column for diagnostics / git signs
vim.opt.wrap = true                      -- Wrap long lines cleanly
vim.opt.linebreak = true                 -- Break long lines at word boundaries (don't break words)
vim.opt.breakindent = true               -- Preserve indentation level for wrapped lines
vim.opt.breakindentopt = "shift:2,min:40"-- Subtle 2-space continuation indent
vim.opt.showbreak = "↳ "                 -- Faint continuation glyph
vim.opt.equalalways = false              -- Never automatically resize windows to equal width
vim.opt.swapfile = false                 -- No swap files
vim.opt.backup = false                   -- No backup files
vim.opt.undofile = true                  -- Persistent undo history
vim.opt.autoread = true                  -- Auto-reload files changed externally on disk
vim.opt.termguicolors = true             -- True color support
vim.opt.cursorline = true                -- Subtle highlight on the current line
vim.opt.ignorecase = true                -- Case-insensitive search
vim.opt.smartcase = true                 -- Case-sensitive if capital letter typed

-- =============================================================================
-- GUI-LIKE TERMINAL (hide all terminal chrome so it feels like a GUI app)
-- =============================================================================
vim.opt.showmode = false                 -- Don't show "-- INSERT --" etc.
vim.opt.showcmd = false                  -- Don't show partial commands
vim.opt.cmdheight = 0                    -- No command line at bottom
vim.opt.ruler = false                    -- No line/col ruler
vim.opt.laststatus = 2                   -- Always show status line (we control it)
vim.opt.shortmess:append("I")            -- Don't show intro message
vim.opt.shortmess:append("c")            -- Don't show completion messages
vim.opt.shortmess:append("W")            -- Don't show "written" message
vim.opt.shortmess:append("A")            -- Don't show abbreviation messages
vim.opt.shortmess:append("o")            -- Don't show file overwrite messages
vim.opt.shortmess:append("O")            -- Don't show file-read messages
vim.opt.shortmess:append("T")            -- Don't show truncation messages
vim.opt.errorbells = false               -- No error bell sound
vim.opt.visualbell = false               -- No visual bell flash
vim.opt.errorfile = ""                   -- No error file
vim.opt.modifiable = true                -- Keep buffers modifiable
vim.opt.hidden = true                    -- Allow hidden buffers (no "write first" prompts)
vim.opt.confirm = false                  -- Never ask for confirmation on close/quit
vim.opt.autowrite = false                -- Never auto-write without asking
vim.opt.autowriteall = false
vim.opt.autoread = true                  -- Auto-reload external changes silently
vim.opt.scrolloff = 8                    -- Keep cursor away from edges
vim.opt.sidescrolloff = 8
-- Floating panels should not keep horizontal scroll context
_G.safe_autocmd({ "WinEnter" }, {
  callback = function()
    local w = vim.api.nvim_get_current_win()
    if not vim.api.nvim_win_is_valid(w) then return end
    local cfg = vim.api.nvim_win_get_config(w)
    if cfg and cfg.relative and cfg.relative ~= "" then
      vim.schedule(function()
        if not vim.api.nvim_win_is_valid(w) then return end
        pcall(function() vim.wo[w].sidescrolloff = 0 end)
        pcall(function() vim.wo[w].scrolloff = 0 end)
        pcall(function() vim.wo[w].wrap = true end)
        pcall(function() vim.wo[w].sidescroll = 1 end)
      end)
    end
  end,
})
vim.opt.smoothscroll = true              -- Smooth scrolling
vim.opt.lazyredraw = false               -- Always redraw (no visual artifacts)
vim.opt.mousehide = false                -- Don't hide mouse while typing
vim.opt.completeopt = { "menu", "menuone", "noselect" } -- Fluent modern completion popup

-- Readable, theme-aware terminal ANSI palette with contrast assurance across all themes.
local function _term_hex_to_rgb(c)
  if type(c) == "number" then
    return math.floor(c / 65536) % 256, math.floor(c / 256) % 256, c % 256
  elseif type(c) == "string" then
    local h = c:match("^#?(%x%x%x%x%x%x)$")
    if h then
      return tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)
    end
  end
  return nil, nil, nil
end

local function _term_rgb_to_hex(r, g, b)
  local clamp = function(v) return math.max(0, math.min(255, math.floor(v + 0.5))) end
  return string.format("#%02x%02x%02x", clamp(r), clamp(g), clamp(b))
end

local function _term_rel_lum(hex)
  local r, g, b = _term_hex_to_rgb(hex)
  if not r then return 0 end
  local function lin(v)
    local s = v / 255
    return (s <= 0.04045) and (s / 12.92) or (((s + 0.055) / 1.055) ^ 2.4)
  end
  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end

local function _term_contrast(hex_a, hex_b)
  local la, lb = _term_rel_lum(hex_a), _term_rel_lum(hex_b)
  if la < lb then la, lb = lb, la end
  return (la + 0.05) / (lb + 0.05)
end

local function _term_mix_hex(hex_a, hex_b, t)
  local r1, g1, b1 = _term_hex_to_rgb(hex_a)
  local r2, g2, b2 = _term_hex_to_rgb(hex_b)
  if not r1 or not r2 then return hex_a end
  return _term_rgb_to_hex(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)
end

local function _term_ensure_contrast(hex, ref_bgs, min_ratio, target_hex)
  local ok_min = function(candidate)
    for _, bg in ipairs(ref_bgs) do
      if _term_contrast(candidate, bg) < min_ratio then return false end
    end
    return true
  end
  if ok_min(hex) then return hex end
  local lo, hi = 0.0, 1.0
  local best = target_hex
  for _ = 1, 10 do
    local mid = (lo + hi) * 0.5
    local cand = _term_mix_hex(hex, target_hex, mid)
    if ok_min(cand) then
      best = cand
      hi = mid
    else
      lo = mid
    end
  end
  return best
end

_G.apply_terminal_ansi_colors = function()
  local is_dark = (vim.o.background ~= "light")
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
  local prefs = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local is_oled = (is_dark and prefs.oledBlack == true)

  local norm_bg_hex = (normal.bg and not is_oled) and _term_rgb_to_hex(_term_hex_to_rgb(normal.bg)) or nil
  local norm_fg_hex = normal.fg and _term_rgb_to_hex(_term_hex_to_rgb(normal.fg)) or nil

  local ref_bgs
  if is_dark then
    if is_oled then
      ref_bgs = { "#000000" }
    elseif norm_bg_hex then
      ref_bgs = { norm_bg_hex, "#000000" }
    else
      -- Transparent dark themes (cyberaurora, nocturne, bordo, uva, material_ocean)
      ref_bgs = { "#141822", "#272022", "#000000" }
    end
  else
    ref_bgs = norm_bg_hex and { norm_bg_hex } or { "#fafbfd", "#e9e7f3" }
  end

  local fg_target = is_dark and "#ffffff" or "#000000"
  local fallback_fg = is_dark and "#e6edf3" or "#1a202c"
  local fg = (norm_fg_hex and _term_ensure_contrast(norm_fg_hex, ref_bgs, 7.0, fg_target)) or fallback_fg

  local anchors
  if is_dark then
    anchors = {
      is_oled and "#0d1017" or "#181c28", -- 0: Black
      "#ff6b7a", -- 1: Red (git deleted / dirty / errors)
      "#3fe08c", -- 2: Green (git added / clean branch / prompt $)
      "#ffd166", -- 3: Yellow (commit hash / branch parens / warn)
      "#6cb6ff", -- 4: Blue (dirs / refs)
      "#d291ff", -- 5: Magenta (tags / HEAD)
      "#4ce6e6", -- 6: Cyan (cwd / diff hunk headers)
      "#d0d7de", -- 7: White
      "#8b949e", -- 8: Bright Black (dimmed metadata / autosuggest)
      "#ff8593", -- 9: Bright Red
      "#5ef0a2", -- 10: Bright Green
      "#ffe07d", -- 11: Bright Yellow
      "#8ac7ff", -- 12: Bright Blue
      "#e0aeff", -- 13: Bright Magenta
      "#73f2f2", -- 14: Bright Cyan
      "#ffffff", -- 15: Bright White
    }
  else
    anchors = {
      "#141923", -- 0: Black
      "#c41e3a", -- 1: Red (git deleted / dirty / errors)
      "#0b7a42", -- 2: Green (git added / clean branch / prompt $)
      "#854d00", -- 3: Yellow/Amber (commit hash / branch parens / warn)
      "#0d56c8", -- 4: Blue (dirs / refs)
      "#7a28c4", -- 5: Magenta (tags / HEAD)
      "#076b7a", -- 6: Cyan (cwd / diff hunk headers)
      "#4c5666", -- 7: White (readable slate on light bg, distinct from 0/15)
      "#525c6d", -- 8: Bright Black (dimmed metadata / autosuggest)
      "#cf223e", -- 9: Bright Red
      "#0f874a", -- 10: Bright Green
      "#915400", -- 11: Bright Yellow/Amber
      "#1463db", -- 12: Bright Blue
      "#8733d1", -- 13: Bright Magenta
      "#097a8c", -- 14: Bright Cyan
      "#222a38", -- 15: Bright White (crisp dark ink, distinct from 0/7)
    }
  end

  local colors = {}
  for idx = 1, 16 do
    local col = anchors[idx]
    if is_dark then
      if idx == 1 then
        colors[idx] = col
      elseif idx == 9 then
        colors[idx] = _term_ensure_contrast(col, ref_bgs, 4.2, fg_target)
      else
        colors[idx] = _term_ensure_contrast(col, ref_bgs, 4.8, fg_target)
      end
    else
      if idx == 8 or idx == 9 then
        colors[idx] = _term_ensure_contrast(col, ref_bgs, 4.5, fg_target)
      else
        colors[idx] = _term_ensure_contrast(col, ref_bgs, 4.8, fg_target)
      end
    end
  end

  for i = 0, 15 do
    vim.g["terminal_color_" .. i] = colors[i + 1]
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "terminal" then
      for i = 0, 15 do
        pcall(vim.api.nvim_buf_set_var, b, "terminal_color_" .. i, colors[i + 1])
      end
    end
  end

  -- Keep default terminal text & cursor legible across transparent, light, dark & OLED themes.
  local bg = is_oled and "#000000" or normal.bg
  local cursor_fg = norm_bg_hex or (is_dark and "#0d1117" or "#ffffff")
  local dim_bg = is_dark and "#8b949e" or "#57606a"
  pcall(vim.api.nvim_set_hl, 0, "Terminal", { fg = fg, bg = bg })
  pcall(vim.api.nvim_set_hl, 0, "TermCursor", { fg = cursor_fg, bg = fg })
  pcall(vim.api.nvim_set_hl, 0, "TermCursorNC", { fg = cursor_fg, bg = dim_bg })
end
local function apply_fold_highlights()
  pcall(vim.api.nvim_set_hl, 0, "FoldColumn", { link = "Function" })
end
apply_fold_highlights()
_G.safe_autocmd("ColorScheme", {
  callback = function()
    -- ThemeEngine.apply_theme() already applies these when it drives the
    -- colorscheme change; skip the duplicate pass inside the same switch.
    local started = _G._minimal_theme_apply_started_at
    if _G._minimal_theme_applying and started and ((vim.uv or vim.loop).now() - started) < 2000 then
      return
    end
    pcall(_G.apply_terminal_ansi_colors)
    pcall(apply_fold_highlights)
  end,
})

-- Lightweight persisted Editor Preferences (0-bloat defaults)
local prefs_file = vim.fn.stdpath("state") .. "/editor_prefs.json"
_G.open_settings_json = function()
  vim.cmd("edit " .. vim.fn.fnameescape(prefs_file))
end
_G.minimal_default_prefs = {
  -- Editor
  tabSize = 2,
  insertSpaces = true,
  detectIndentation = true,
  wrap = true,
  lineNumbers = "on", -- "on" | "relative" | "off"
  relativenumber = false,
  cursorStyle = "line", -- "line" | "block" | "underline"
  cursorLineHighlight = true,
  modalVimMode = false, -- Enable Vim Normal mode toggle (Alt+; )
  scrollOff = 2,
  mouseSupport = true,
  indent_guides = true,
  rainbowIndentBlocks = true,
  rainbowBrackets = true,
  spell_in_code = false,
  spell_in_prose = true,
  showWhitespace = false,
  foldEnabled = false,
  foldMethod = "indent", -- "indent" | "syntax" | "marker" | "manual"
  foldColumn = "0", -- "0" | "1" | "2"
  confirmUnsavedOnQuit = true,
  autoIndent = true,
  smartIndent = true,
  smoothScroll = true,
  -- Formatting & Editing
  formatOnSave = true,
  autoImportsOnSave = true,
  trimTrailingWhitespaceOnSave = false,
  insertFinalNewline = true,
  formatUseEditorIndent = true, -- align formatter indent with detected/editor indent (no whole-file re-indent on save)
  autoClosingBrackets = true,
  surroundSelection = true,
  -- Intelligence
  autoComplete = true,
  inline_diagnostics = true,
  inlineDiagnosticStyle = "virtual_lines", -- "virtual_lines" | "current_line" | "inline" | "inline_current"
  diagnosticLevel = "warn", -- "all" | "warn" | "error"
  diagnosticsInInsert = true,
  signColumn = "yes:2", -- "yes:1" | "yes:2" | "auto" | "no"
  inlayHints = false,
  codeLens = true,
  semanticTokens = true,
  completionAcceptKey = "tab", -- "tab" | "enter" | "both"
  -- Files
  autoSave = "afterDelay", -- "afterDelay" | "onFocusChange" | "off"
  autoSaveDelayMs = 1500,
  autoReload = true,
  restoreSession = true,
  largeFileLimitMB = 1.5,
  -- Explorer & Tabs
  explorerShowOnStartup = true,
  explorerShowHidden = true,
  showStatusBar = true,
  explorerOpenOnSingleClick = false,
  compactIcons = true,
  showTopTabBar = true,
  showFileIcons = true,
  showFolderIcons = true,
  gitBlameInline = false,
  closeEmptyTabs = true,
  reuseWindow = true,
  -- Terminal
  showTerminalBar = true,
  terminalCursorBlink = true,
  -- Appearance
  dimMenuBackdrop = false,
  neovideOpacity = 0.78,
  cursorSmoothness = "flowing", -- "instant" | "subtle" | "flowing"
  cursorTrail = true,
  fontLigatures = true,
  tabBarStyle = "full", -- "slim" | "full"
  statusBarItems = "all", -- "all" | "minimal"
  cursorVfxMode = "", -- "" | "sonicboom" | "railgun" | "pixiedust" | "torpedo" | "ripple" | "wireframe"
  -- Productivity
  focusMode = false,
  zenDim = false,
  -- Editing QoL
  formatOnType = false,
  formatOnPaste = false,
}

_G.minimal_prefs = vim.deepcopy(_G.minimal_default_prefs)
do
  local pf = io.open(prefs_file, "r")
  if pf then
    local raw = pf:read("*a")
    pf:close()
    local ok_d, decoded = pcall(vim.fn.json_decode, raw)
    if ok_d and type(decoded) == "table" then
      for k, v in pairs(decoded) do
        local def_v = _G.minimal_default_prefs[k]
        if def_v ~= nil and type(v) == type(def_v) then
          _G.minimal_prefs[k] = v
        end
      end
      if decoded.lineNumbers == nil and type(decoded.relativenumber) == "boolean" then
        _G.minimal_prefs.lineNumbers = decoded.relativenumber and "relative" or "on"
      end
      _G.minimal_prefs.relativenumber = (_G.minimal_prefs.lineNumbers == "relative")
    end
  end
end

_G.save_minimal_prefs = function()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(prefs_file, ":p:h"), "p")
  local f = io.open(prefs_file, "w")
  if f then
    f:write(vim.fn.json_encode(_G.minimal_prefs))
    f:close()
  end
end

-- Hot-reload preferences on file change (fs_poll)
_G._prefs_watcher = nil
_G.start_prefs_hot_reload = function()
  if _G._prefs_watcher then return end
  local fs = vim.uv or vim.loop
  local last_mtime = 0
  _G._prefs_watcher = fs.new_fs_poll()
  _G._prefs_watcher:start(prefs_file, 1000, function(err, prev, curr)
    if err then return end
    if curr and curr.mtime and curr.mtime.nsec > 0 then
      local mtime = curr.mtime.sec * 1e9 + curr.mtime.nsec
      if mtime > last_mtime then
        last_mtime = mtime
        vim.schedule(function()
          -- Reload prefs from file
          local pf = io.open(prefs_file, "r")
          if pf then
            local raw = pf:read("*a")
            pf:close()
            local ok_d, decoded = pcall(vim.fn.json_decode, raw)
            if ok_d and type(decoded) == "table" then
              local changed = false
              for k, v in pairs(decoded) do
                local def_v = _G.minimal_default_prefs[k]
                if def_v ~= nil and type(v) == type(def_v) and _G.minimal_prefs[k] ~= v then
                  _G.minimal_prefs[k] = v
                  changed = true
                end
              end
              if decoded.lineNumbers == nil and type(decoded.relativenumber) == "boolean" then
                _G.minimal_prefs.lineNumbers = decoded.relativenumber and "relative" or "on"
              end
              _G.minimal_prefs.relativenumber = (_G.minimal_prefs.lineNumbers == "relative")
              if changed and _G.apply_minimal_prefs then
                _G.apply_minimal_prefs({ apply_indent_open = true })
                vim.notify("Preferences hot-reloaded", vim.log.levels.INFO, { title = "Minimal" })
              end
            end
          end
        end)
      end
    end
  end)
end

_G.stop_prefs_hot_reload = function()
  if _G._prefs_watcher then
    _G._prefs_watcher:stop()
    _G._prefs_watcher:close()
    _G._prefs_watcher = nil
  end
end

-- Start hot-reload automatically
_G.start_prefs_hot_reload()

_G.get_input_cursor_glyph = function()
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local style = p.cursorStyle or "line"
  if style == "block" then return "█" end
  if style == "underline" then return "▁" end
  return "▏"
end

_G.get_default_guicursor = function()
  local p = _G.minimal_prefs or _G.minimal_default_prefs
  local style = p.cursorStyle or "line"
  local shape = "ver25"
  if style == "block" then
    shape = "block"
  elseif style == "underline" then
    shape = "hor25"
  end
  local blink = "blinkon500-blinkoff500"
  return string.format("n-v-c-sm:%s-%s,i-ci-ve:%s-%s,r-cr-o:hor20,t:%s-%s", shape, blink, shape, blink, shape, blink)
end

_G.reset_minimal_prefs = function(key)
  if key then
    if _G.minimal_default_prefs[key] ~= nil then
      _G.minimal_prefs[key] = _G.minimal_default_prefs[key]
      if key == "lineNumbers" then
        _G.minimal_prefs.relativenumber = (_G.minimal_prefs.lineNumbers == "relative")
      elseif key == "relativenumber" then
        _G.minimal_prefs.lineNumbers = _G.minimal_prefs.relativenumber and "relative" or "on"
      end
    end
  else
    _G.minimal_prefs = vim.deepcopy(_G.minimal_default_prefs)
  end
  _G.save_minimal_prefs()
  if _G.apply_minimal_prefs then
    _G.apply_minimal_prefs({ apply_indent_open = true })
  end
end

-- Per-(buf, changedtick) O(N) Lua fold-level table so Neovim's per-line foldexpr evaluation is O(1).
local _fold_expr_cache = {}
local _fold_edit_state = {}

local function compute_line_indent_cols(line, ts)
  local col = 0
  local n = #line
  for j = 1, n do
    local b = string.byte(line, j)
    if b == 32 then
      col = col + 1
    elseif b == 9 then
      col = col + (ts - (col % ts))
    else
      return col
    end
  end
  return nil
end

local function get_buf_fold_levels(buf, tick)
  local sw = vim.bo[buf].shiftwidth
  if sw <= 0 then sw = vim.bo[buf].tabstop end
  if sw <= 0 then sw = 2 end
  local ts = vim.bo[buf].tabstop
  if ts <= 0 then ts = 2 end
  local max_nest = vim.wo.foldnestmax or 20
  local entry = _fold_expr_cache[buf]
  if entry and entry.tick == tick and entry.sw == sw and entry.ts == ts and entry.max_nest == max_nest then
    return entry.eff
  end

  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local n = #lines
  local raw = {}
  local prev_nb = {}
  local last_nb = 0
  for i = 1, n do
    prev_nb[i] = last_nb
    local col = compute_line_indent_cols(lines[i], ts)
    if col ~= nil then
      raw[i] = math.min(max_nest, math.floor(col / sw))
      last_nb = i
    else
      raw[i] = false
    end
  end

  local next_nb = {}
  local nxt = 0
  for i = n, 1, -1 do
    next_nb[i] = nxt
    if raw[i] ~= false then
      nxt = i
    end
  end

  local eff = {}
  -- First pass: effective level for non-blank lines (requires >= 2 consecutive lines at depth)
  for i = 1, n do
    local r = raw[i]
    if r == false or r == 0 then
      eff[i] = 0
    else
      local pnb = prev_nb[i]
      local nnb = next_nb[i]
      local pr = (pnb > 0 and raw[pnb]) or 0
      local nr = (nnb > 0 and raw[nnb]) or 0
      eff[i] = math.min(r, math.max(pr, nr))
    end
  end
  -- Second pass: blank lines inherit min of surrounding non-blank effective levels
  for i = 1, n do
    if raw[i] == false then
      local pnb = prev_nb[i]
      local nnb = next_nb[i]
      if pnb > 0 and nnb > 0 then
        eff[i] = math.min(eff[pnb], eff[nnb])
      else
        eff[i] = 0
      end
    end
  end

  _fold_expr_cache[buf] = {
    tick = tick,
    sw = sw,
    ts = ts,
    max_nest = max_nest,
    eff = eff,
  }
  return eff
end

---Indent-based foldexpr that ignores 1-line blocks (requires >= 2 lines per fold).
_G.minimal_indent_foldexpr = function(lnum)
  local buf = vim.api.nvim_get_current_buf()
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local entry = _fold_expr_cache[buf]
  if entry and entry.tick == tick then
    return entry.eff[lnum] or 0
  end
  local eff = get_buf_fold_levels(buf, tick)
  return eff[lnum] or 0
end

---Return true only when running `normal! z*` cannot corrupt an active selection or completion menu.
local function is_safe_for_fold_normal()
  if vim.g.minimal_mc_active then return false end
  local mode = vim.api.nvim_get_mode().mode
  if mode ~= "n" and mode ~= "i" then return false end
  if vim.fn.pumvisible() == 1 then return false end
  if package.loaded["cmp"] then
    local ok_cmp, cmp = pcall(require, "cmp")
    if ok_cmp and cmp and cmp.visible and cmp.visible() then
      return false
    end
  end
  return true
end

-- Clean left-side fold gutter: keeps original left arrow placement + spacing without Neovim's 2/23 fold numbers
_G.minimal_fold_click = function(minwid, _clicks, _button, _mods)
  if not is_safe_for_fold_normal() then return end
  local pos = vim.fn.getmousepos()
  local win = (pos and pos.winid ~= 0 and vim.api.nvim_win_is_valid(pos.winid)) and pos.winid or vim.api.nvim_get_current_win()
  local lnum = (minwid and minwid > 0) and minwid or (pos and pos.line or 0)
  if lnum <= 0 or not win or not vim.api.nvim_win_is_valid(win) then return end
  vim.api.nvim_win_call(win, function()
    if is_safe_for_fold_normal() and vim.fn.foldlevel(lnum) > 0 then
      pcall(vim.cmd, string.format("silent! %dnormal! za", lnum))
    end
  end)
  local b = vim.api.nvim_win_get_buf(win)
  if vim.api.nvim_buf_is_valid(b) then
    vim.b[b]._minimal_folds_loaded = true
    if _G._minimal_save_fold_view then pcall(_G._minimal_save_fold_view, b) end
  end
end

_G.minimal_statuscolumn = function()
  local p = _G.minimal_prefs or _G.minimal_default_prefs
  local wide = (tostring(p.foldColumn or "0") == "2")
  local lnum = vim.v.lnum
  local virt = vim.v.virtnum
  -- statuscolumn evaluates with the CURRENT window current, which is a
  -- float panel while this (editor) window is being drawn. All window-local
  -- state must come from statusline_winid, otherwise number/fold options
  -- read the float's and editor gutter numbers vanish while a panel is open.
  local win = vim.g.statusline_winid
  if not win or win == 0 or not vim.api.nvim_win_is_valid(win) then
    win = vim.api.nvim_get_current_win()
  end
  local wopts = vim.wo[win]
  local has_num = wopts.number or wopts.relativenumber

  local fold_cell = " "
  if virt == 0 and wopts.foldenable then
    local lvl, prev
    local cache_entry
    if wopts.foldmethod == "expr" and wopts.foldexpr == "v:lua._G.minimal_indent_foldexpr(v:lnum)" then
      local buf = vim.api.nvim_win_get_buf(win)
      local tick = vim.api.nvim_buf_get_changedtick(buf)
      cache_entry = _fold_expr_cache[buf]
      if cache_entry and cache_entry.tick == tick then
        local eff = cache_entry.eff
        lvl = eff[lnum] or 0
        prev = (lnum > 1) and (eff[lnum - 1] or 0) or 0
      end
    end
    if lvl == nil then
      vim.api.nvim_win_call(win, function()
        lvl = vim.fn.foldlevel(lnum)
        if lvl and lvl > 0 then
          prev = (lnum > 1) and vim.fn.foldlevel(lnum - 1) or 0
        end
      end)
    end
    if lvl and lvl > 0 then
      local closed = false
      vim.api.nvim_win_call(win, function() closed = vim.fn.foldclosed(lnum) == lnum end)
      if closed then
        fold_cell = string.format("%%%d@v:lua._G.minimal_fold_click@%%#FoldColumn#▶%%*%%T", lnum)
      elseif prev and lvl > prev then
        fold_cell = string.format("%%%d@v:lua._G.minimal_fold_click@%%#FoldColumn#▼%%*%%T", lnum)
      end
    end
  end

  local left_pad = wide and " " or ""
  local between_gap = wide and "  " or " "
  if has_num then
    -- %l padded to numberwidth: constant gutter width at any file size
    -- (and matches the homescreen's invisible reserved gutter exactly).
    local numw = tonumber(wopts.numberwidth) or 3
    return left_pad .. fold_cell .. between_gap .. "%s%=%" .. numw .. "l "
  end
  return left_pad .. fold_cell .. " %s"
end

-- Homescreen gutter: invisible, but exactly as wide as the editor gutter
-- (statuscolumn mode or classic number mode, per current prefs) so that
-- switching homescreen <-> file never shifts content horizontally.
_G.minimal_homescreen_statuscolumn = function()
  local p = _G.minimal_prefs or _G.minimal_default_prefs
  local numw = tonumber(vim.o.numberwidth) or 3
  local sc_pref = p.signColumn or "yes:1"
  local signw = (sc_pref == "yes" or sc_pref == "yes:1") and 1 or (sc_pref == "yes:2") and 2 or 0
  if p.foldEnabled == true and tostring(p.foldColumn or "0") ~= "0" then
    local wide = (tostring(p.foldColumn or "0") == "2")
    local left = wide and 1 or 0
    local gap = wide and 2 or 1
    return string.rep(" ", left + 1 + gap + signw + numw + 1)
  end
  return string.rep(" ", signw + numw + 1)
end

_G.sync_window_editor_options = function(w, opts)
  if not w or not vim.api.nvim_win_is_valid(w) then return end
  local b = vim.api.nvim_win_get_buf(w)
  if not b or not vim.api.nvim_buf_is_valid(b) then return end

  local cfg = vim.api.nvim_win_get_config(w)
  local bt = vim.bo[b].buftype
  local ft = vim.bo[b].filetype
  local is_editor = (
    cfg.relative == ""
    and not vim.wo[w].diff
    and bt == ""
    and ft ~= "NvimTree"
    and ft ~= "minimal_home"
    and ft ~= "color-picker"
    and not vim.b[b].is_picker
    and not vim.b[b].is_homescreen
  )

  if not is_editor then
    pcall(function()
      vim.wo[w].foldenable = false
      vim.wo[w].foldcolumn = "0"
      vim.wo[w].statuscolumn = ""
      if vim.wo[w].foldmethod ~= "manual" then
        vim.wo[w].foldmethod = "manual"
      end
      vim.wo[w].list = false
      if vim.b[b].is_picker or cfg.relative ~= "" or ft == "minimal_home" or vim.b[b].is_homescreen then
        vim.wo[w].number = false
        vim.wo[w].relativenumber = false
        vim.wo[w].cursorline = false
        vim.wo[w].signcolumn = "no"
        vim.wo[w].spell = false
      end
    end)
    return
  end

  local p = _G.minimal_prefs or _G.minimal_default_prefs
  local ts = math.max(1, math.min(16, tonumber(p.tabSize) or 2))
  local exp = (p.insertSpaces ~= false)
  vim.wo[w].number = (p.lineNumbers ~= "off")
  vim.wo[w].relativenumber = (p.lineNumbers == "relative")
  vim.wo[w].cursorline = (p.cursorLineHighlight ~= false)
  vim.wo[w].signcolumn = p.signColumn or "yes:1"
  vim.wo[w].scrolloff = math.max(0, math.min(20, tonumber(p.scrollOff) or 2))
  vim.wo[w].wrap = (not vim.b[b].minimal_large_file) and (p.wrap ~= false)
  vim.wo[w].list = (p.showWhitespace == true)

  local target_fe = (p.foldEnabled == true)
  local pref_fm = p.foldMethod or "indent"
  local target_fm = vim.b[b].minimal_large_file and "manual" or (pref_fm == "indent" and "expr" or pref_fm)
  if target_fm == "expr" then
    local expr = "v:lua._G.minimal_indent_foldexpr(v:lnum)"
    if vim.wo[w].foldexpr ~= expr then
      vim.wo[w].foldexpr = expr
    end
  end
  if vim.wo[w].foldmethod ~= target_fm then
    vim.wo[w].foldmethod = target_fm
  end
  if vim.wo[w].foldenable ~= target_fe then
    vim.wo[w].foldenable = target_fe
  end
  local fc_pref = tostring(p.foldColumn or "0")
  vim.wo[w].foldcolumn = fc_pref
  if target_fe and fc_pref ~= "0" then
    vim.wo[w].statuscolumn = "%!v:lua._G.minimal_statuscolumn()"
  else
    vim.wo[w].statuscolumn = ""
  end
  vim.wo[w].smoothscroll = (p.smoothScroll ~= false)

  vim.bo[b].fixeol = (p.insertFinalNewline ~= false)
  vim.bo[b].autoindent = (p.autoIndent ~= false)
  vim.bo[b].smartindent = (p.smartIndent ~= false)
  if opts and opts.apply_indent_open then
    if p.detectIndentation == false then
      vim.bo[b].tabstop = ts
      vim.bo[b].shiftwidth = ts
      vim.bo[b].softtabstop = ts
      vim.bo[b].expandtab = exp
    else
      pcall(_G.detect_and_apply_indent, b)
    end
  end
end

-- Persist collapsed fold header lines (▶) per file across edits, tab switches, and restarts
local folds_state_file = vim.fn.stdpath("state") .. "/minimal_folds.json"
local saved_folds_map = {}
do
  local ff = io.open(folds_state_file, "r")
  if ff then
    local raw = ff:read("*a")
    ff:close()
    local ok_d, dec = pcall(vim.fn.json_decode, raw)
    if ok_d and type(dec) == "table" then saved_folds_map = dec end
  end
end

local folds_dirty = false
local folds_flush_timer = (vim.uv or vim.loop).new_timer()
local function flush_saved_folds(sync)
  if not folds_dirty then return end
  if not sync and folds_flush_timer then
    pcall(folds_flush_timer.stop, folds_flush_timer)
    pcall(folds_flush_timer.start, folds_flush_timer, 300, 0, vim.schedule_wrap(function()
      flush_saved_folds(true)
    end))
    return
  end
  folds_dirty = false
  local ok_e, enc = pcall(vim.fn.json_encode, saved_folds_map)
  if not ok_e then return end
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(folds_state_file, ":p:h"), "p")
  local ff = io.open(folds_state_file, "w")
  if ff then ff:write(enc); ff:close() end
end

local function save_fold_view(bufnr, sync)
  local p = _G.minimal_prefs or _G.minimal_default_prefs
  if p.foldEnabled ~= true then return end
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].buftype ~= "" then return end
  if not vim.b[bufnr]._minimal_folds_loaded then return end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" or vim.b[bufnr].minimal_large_file then return end
  local key = vim.fs.normalize(name)
  for _, w in ipairs(vim.fn.win_findbuf(bufnr)) do
    if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_config(w).relative == "" and not vim.wo[w].diff and vim.wo[w].foldenable then
      local closed = {}
      local n = vim.api.nvim_buf_line_count(bufnr)
      vim.api.nvim_win_call(w, function()
        local l = 1
        while l <= n do
          local fc = vim.fn.foldclosed(l)
          if fc == l then
            table.insert(closed, l)
            l = vim.fn.foldclosedend(l) + 1
          else
            l = l + 1
          end
        end
      end)
      local next_val = (#closed > 0) and closed or nil
      if not vim.deep_equal(saved_folds_map[key], next_val) then
        saved_folds_map[key] = next_val
        folds_dirty = true
        flush_saved_folds(sync)
      end
      break
    end
  end
end
_G._minimal_save_fold_view = save_fold_view

_G.safe_autocmd("VimLeavePre", {
  callback = function()
    flush_saved_folds(true)
  end,
})

local function restore_fold_view(win, bufnr)
  local p = _G.minimal_prefs or _G.minimal_default_prefs
  if p.foldEnabled ~= true then return end
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].buftype ~= "" then return end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" or vim.b[bufnr].minimal_large_file then return end
  vim.b[bufnr]._minimal_folds_loaded = true
  local closed = saved_folds_map[vim.fs.normalize(name)]
  if type(closed) ~= "table" or #closed == 0 then return end
  local n = vim.api.nvim_buf_line_count(bufnr)
  vim.api.nvim_win_call(win, function()
    for i = #closed, 1, -1 do
      local cl = tonumber(closed[i])
      if cl and cl >= 1 and cl <= n and vim.fn.foldlevel(cl) > 0 and vim.fn.foldclosed(cl) == -1 then
        pcall(vim.cmd, string.format("silent! %dfoldclose", cl))
      end
    end
    pcall(vim.api.nvim__redraw, { win = win, statuscolumn = true })
  end)
end

_G.safe_autocmd({ "BufWinEnter", "BufEnter", "FileType" }, {
  pattern = "*",
  callback = function(args)
    if not args.buf or not vim.api.nvim_buf_is_valid(args.buf) then return end
    for _, w in ipairs(vim.fn.win_findbuf(args.buf)) do
      _G.sync_window_editor_options(w)
      if args.event == "BufWinEnter" and vim.b[args.buf]._minimal_folds_loaded then
        restore_fold_view(w, args.buf)
      end
    end
  end,
})

_G.safe_autocmd("BufReadPost", {
  pattern = "*",
  callback = function(args)
    if not args.buf or not vim.api.nvim_buf_is_valid(args.buf) then return end
    local bufnr = args.buf
    vim.defer_fn(function()
      if not vim.api.nvim_buf_is_valid(bufnr) then return end
      for _, w in ipairs(vim.fn.win_findbuf(bufnr)) do
        if vim.api.nvim_win_is_valid(w) then
          _G.sync_window_editor_options(w)
          if is_safe_for_fold_normal() and vim.wo[w].foldenable and vim.wo[w].foldmethod == "expr" then
            pcall(vim.api.nvim_win_call, w, function()
              if is_safe_for_fold_normal() then
                vim.cmd("silent! normal! zx")
              end
            end)
          end
          restore_fold_view(w, bufnr)
        end
      end
    end, 25)
  end,
})

_G.safe_autocmd("BufWinLeave", {
  pattern = "*",
  callback = function(args)
    save_fold_view(args.buf)
  end,
})

_G.safe_autocmd("BufWritePost", {
  pattern = "*",
  callback = function(args)
    if not args.buf or not vim.api.nvim_buf_is_valid(args.buf) then return end
    for _, w in ipairs(vim.fn.win_findbuf(args.buf)) do
      -- Skip fold refresh on write to avoid visual blink; folds are preserved automatically
      -- refresh_folds_preserving_closed(w)
    end
    save_fold_view(args.buf)
  end,
})

_G.safe_autocmd("VimLeavePre", {
  callback = function()
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      save_fold_view(b)
    end
  end,
})

_G.capture_closed_folds = function(win)
  if not win or not vim.api.nvim_win_is_valid(win) or not vim.wo[win].foldenable then return {} end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return {} end
  local closed = {}
  local n = vim.api.nvim_buf_line_count(buf)
  vim.api.nvim_win_call(win, function()
    local l = 1
    while l <= n do
      local fc = vim.fn.foldclosed(l)
      if fc == l then
        table.insert(closed, l)
        l = vim.fn.foldclosedend(l) + 1
      else
        l = l + 1
      end
    end
  end)
  return closed
end

local _fold_pending_after_select = {}

local function refresh_folds_preserving_closed(win, explicit_closed)
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  if not vim.wo[win].foldenable or vim.wo[win].foldmethod ~= "expr" then return end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
  -- Never run `normal! zx` while selecting text (Select/Visual mode) or while a completion menu is open:
  -- in Select mode (`s`/`S`/`\19`), `normal! zx` deletes the selection and types "zx" into the buffer.
  if not is_safe_for_fold_normal() then
    _fold_pending_after_select[win] = true
    return
  end
  _fold_pending_after_select[win] = nil
  local closed = explicit_closed or _G.capture_closed_folds(win)
  vim.api.nvim_win_call(win, function()
    if not is_safe_for_fold_normal() then
      _fold_pending_after_select[win] = true
      return
    end
    local view = vim.fn.winsaveview()
    if vim.wo[win].foldmethod ~= "expr" then
      vim.wo[win].foldmethod = "expr"
    end
    pcall(vim.cmd, "silent! normal! zx")
    for i = #closed, 1, -1 do
      local cl = closed[i]
      if cl <= vim.api.nvim_buf_line_count(buf) and vim.fn.foldlevel(cl) > 0 and vim.fn.foldclosed(cl) == -1 then
        pcall(vim.cmd, string.format("silent! %dfoldclose", cl))
      end
    end
    pcall(vim.fn.winrestview, view)
    pcall(vim.api.nvim__redraw, { win = win, statuscolumn = true })
  end)
end
_G.refresh_folds_preserving_closed = refresh_folds_preserving_closed

_G.safe_autocmd("ModeChanged", {
  pattern = "*:[ni]*",
  callback = function()
    if next(_fold_pending_after_select) == nil then return end
    if not is_safe_for_fold_normal() then return end
    local pending = _fold_pending_after_select
    _fold_pending_after_select = {}
    for w, _ in pairs(pending) do
      if vim.api.nvim_win_is_valid(w) then
        refresh_folds_preserving_closed(w)
      end
    end
  end,
})

local _fold_refresh_timers = {}
local _mc_fold_dirty = {}
_G.flush_mc_fold_refresh = function(buf)
  local target = buf or vim.api.nvim_get_current_buf()
  if not _mc_fold_dirty[target] then return end
  _mc_fold_dirty[target] = nil
  if not vim.api.nvim_buf_is_valid(target) then return end
  for _, w in ipairs(vim.fn.win_findbuf(target)) do
    refresh_folds_preserving_closed(w)
  end
end

_G.safe_autocmd({ "TextChanged", "TextChangedI", "InsertLeave", "BufWritePost" }, {
  pattern = "*",
  callback = function(args)
    local p = _G.minimal_prefs or _G.minimal_default_prefs
    if p.foldEnabled ~= true or tostring(p.foldColumn or "0") == "0" then return end
    local buf = args.buf
    if not buf or not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" or vim.b[buf].minimal_large_file then return end
    -- Defer fold recomputation while multi-cursor edits fire TextChangedI per virtual cursor.
    if vim.g.minimal_mc_active then
      _mc_fold_dirty[buf] = true
      return
    end
    -- Skip expensive full-buffer `zx` fold recomputes while typing mid-line unless
    -- line count or the current line's indentation actually changed.
    if args.event == "TextChangedI" then
      local lc = vim.api.nvim_buf_line_count(buf)
      local pos = vim.api.nvim_win_get_cursor(0)
      local row = pos[1]
      local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
      local ts = vim.bo[buf].tabstop
      if ts <= 0 then ts = 2 end
      local ind = compute_line_indent_cols(line, ts) or -1
      local prev = _fold_edit_state[buf]
      if prev and prev.lc == lc and prev.row == row and prev.ind == ind then
        return
      end
      _fold_edit_state[buf] = { lc = lc, row = row, ind = ind }
    else
      _fold_edit_state[buf] = nil
    end
    if _fold_refresh_timers[buf] then
      pcall(function() _fold_refresh_timers[buf]:stop(); _fold_refresh_timers[buf]:close() end)
      _fold_refresh_timers[buf] = nil
    end
    local delay = (args.event == "BufWritePost" or args.event == "InsertLeave") and 25 or 250
    _fold_refresh_timers[buf] = vim.defer_fn(function()
      _fold_refresh_timers[buf] = nil
      if not vim.api.nvim_buf_is_valid(buf) then return end
      for _, w in ipairs(vim.fn.win_findbuf(buf)) do
        refresh_folds_preserving_closed(w)
      end
    end, delay)
  end,
})

_G.safe_autocmd("WinNew", {
  pattern = "*",
  callback = function()
    local w = vim.api.nvim_get_current_win()
    _G.sync_window_editor_options(w)
  end,
})

_G.safe_autocmd("OptionSet", {
  pattern = { "shiftwidth", "tabstop", "foldnestmax" },
  callback = function()
    local w = vim.api.nvim_get_current_win()
    if w and vim.api.nvim_win_is_valid(w) then
      local b = vim.api.nvim_win_get_buf(w)
      if b then _fold_expr_cache[b] = nil end
      if vim.wo[w].foldmethod == "expr" and vim.wo[w].foldexpr == "v:lua._G.minimal_indent_foldexpr(v:lnum)" then
        refresh_folds_preserving_closed(w)
      end
    end
  end,
})

local _diag_win_metrics = {}
local _diag_wrap_cache = {}
local _diag_wrap_count = 0
local _diag_inline_cache = {}
local _diag_inline_count = 0

local function reset_diagnostic_caches(buf)
  _diag_win_metrics = {}
  if buf then
    _diag_wrap_cache[buf] = nil
  else
    _diag_wrap_cache = {}
    _diag_wrap_count = 0
    _diag_inline_cache = {}
    _diag_inline_count = 0
  end
end

_G.safe_autocmd({ "WinResized", "VimResized", "BufWinEnter" }, {
  pattern = "*",
  callback = function()
    _diag_win_metrics = {}
  end,
})

_G.safe_autocmd("DiagnosticChanged", {
  pattern = "*",
  callback = function(args)
    if args and args.buf then
      _diag_wrap_cache[args.buf] = nil
    end
  end,
})

local function get_diag_win_metrics(bufnr)
  local win = vim.api.nvim_get_current_win()
  if not (win and vim.api.nvim_win_is_valid(win) and (not bufnr or vim.api.nvim_win_get_buf(win) == bufnr)) then
    local wins = (bufnr and vim.api.nvim_buf_is_valid(bufnr)) and vim.fn.win_findbuf(bufnr) or {}
    win = (wins and wins[1] and vim.api.nvim_win_is_valid(wins[1])) and wins[1] or nil
  end
  if not (win and vim.api.nvim_win_is_valid(win)) then return nil end
  local cached = _diag_win_metrics[win]
  if cached then return cached end

  local wb = vim.api.nvim_win_get_buf(win)
  local wcfg = vim.api.nvim_win_get_config(win)
  if wcfg.relative ~= "" or vim.bo[wb].filetype == "NvimTree" then
    return nil
  end
  local win_w = vim.api.nvim_win_get_width(win)
  local info = vim.fn.getwininfo(win)[1]
  local textoff = (info and info.textoff) or 4
  cached = { win = win, win_w = win_w, textoff = textoff }
  _diag_win_metrics[win] = cached
  return cached
end

local function wrap_diagnostic_lines(diag)
  local raw_in = (diag and diag.message) or ""
  if raw_in == "" then
    return diag and diag.code and tostring(diag.code) or ""
  end

  local max_w = 78
  local bufnr = diag and diag.bufnr
  local m = nil
  pcall(function()
    m = get_diag_win_metrics(bufnr)
  end)

  if bufnr then
    local bcache = _diag_wrap_cache[bufnr]
    if bcache then
      local win_key = m and (m.win_w .. ":" .. m.textoff) or "78"
      local ckey = string.format("%d:%d:%s:%s", tonumber(diag.lnum) or 0, tonumber(diag.col) or 0, win_key, tostring(raw_in))
      local hit = bcache[ckey]
      if hit ~= nil then return hit end
    end
  end

  if m then
    pcall(function()
      local col_indent = 0
      if bufnr and vim.api.nvim_buf_is_valid(bufnr) and type(diag.lnum) == "number" and diag.lnum >= 0 then
        local line = vim.api.nvim_buf_get_lines(bufnr, diag.lnum, diag.lnum + 1, false)[1] or ""
        local col = math.max(0, tonumber(diag.col) or 0)
        if col > 0 then
          col_indent = vim.fn.strdisplaywidth(line:sub(1, col))
        end
      end
      -- "└──── " uses 6 cells; keep 2 cells of right margin
      local avail = m.win_w - m.textoff - col_indent - 8
      max_w = math.max(40, math.min(92, avail))
    end)
  end

  local raw = tostring(raw_in):gsub("\r\n", "\n"):gsub("\r", "\n")
  local msg = vim.trim(raw)
  if msg == "" then
    return diag and diag.code and tostring(diag.code) or ""
  end

  local out = {}
  for line in (msg .. "\n"):gmatch("([^\n]*)\n") do
    local clean = line:gsub("%s+$", "")
    if clean ~= "" then
      if vim.fn.strdisplaywidth(clean) <= max_w then
        table.insert(out, clean)
      else
        local indent = clean:match("^(%s*)") or ""
        local body = clean:sub(#indent + 1)
        if vim.fn.strdisplaywidth(indent) >= max_w - 8 then
          indent = ""
        end
        local cur = indent
        for word in body:gmatch("%S+") do
          local sep = (cur == indent) and "" or " "
          local candidate = cur .. sep .. word
          if vim.fn.strdisplaywidth(candidate) <= max_w then
            cur = candidate
          else
            if cur ~= indent then
              table.insert(out, cur)
            end
            cur = indent .. word
            while vim.fn.strdisplaywidth(cur) > max_w do
              local chunk = vim.fn.strcharpart(cur, 0, max_w)
              if chunk == "" then break end
              table.insert(out, chunk)
              cur = indent .. cur:sub(#chunk + 1)
            end
          end
        end
        if cur ~= indent and cur ~= "" then
          table.insert(out, cur)
        end
      end
    end
  end
  local result = (#out == 0) and msg or table.concat(out, "\n")
  if bufnr then
    if _diag_wrap_count >= 512 then
      _diag_wrap_cache = {}
      _diag_wrap_count = 0
    end
    _diag_wrap_cache[bufnr] = _diag_wrap_cache[bufnr] or {}
    local win_key = m and (m.win_w .. ":" .. m.textoff) or "78"
    local ckey = string.format("%d:%d:%s:%s", tonumber(diag.lnum) or 0, tonumber(diag.col) or 0, win_key, tostring(raw_in))
    _diag_wrap_cache[bufnr][ckey] = result
    _diag_wrap_count = _diag_wrap_count + 1
  end
  return result
end

local function format_inline_diagnostic(diag)
  local raw_in = (diag and diag.message) or ""
  if raw_in == "" then
    return diag and diag.code and tostring(diag.code) or ""
  end
  local hit = _diag_inline_cache[raw_in]
  if hit ~= nil then return hit end

  local raw = tostring(raw_in):gsub("\r\n", "\n"):gsub("\r", "\n")
  local msg = vim.trim(raw)
  local res = (msg == "") and (diag and diag.code and tostring(diag.code) or "")
    or (msg:gsub("%s*\n%s*", " · "):gsub("[ \t]+", " "))
  if _diag_inline_count >= 512 then
    _diag_inline_cache = {}
    _diag_inline_count = 0
  end
  _diag_inline_cache[raw_in] = res
  _diag_inline_count = _diag_inline_count + 1
  return res
end

_G.apply_minimal_diagnostic_config = function()
  reset_diagnostic_caches()
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local sev = vim.diagnostic.severity.WARN
  if p.diagnosticLevel == "error" then
    sev = vim.diagnostic.severity.ERROR
  elseif p.diagnosticLevel == "all" then
    sev = vim.diagnostic.severity.HINT
  end

  local enabled = (p.inline_diagnostics ~= false)
  local style = p.inlineDiagnosticStyle or "virtual_lines"
  local virt_lines = false
  local virt_text = false

  if enabled then
    if style == "inline" or style == "inline_current" then
      virt_text = {
        prefix = " · ",
        spacing = 3,
        severity = { min = sev },
        current_line = (style == "inline_current") and true or nil,
        format = format_inline_diagnostic,
      }
    else
      virt_lines = {
        severity = { min = sev },
        current_line = (style == "current_line") and true or nil,
        format = wrap_diagnostic_lines,
      }
    end
  end

  pcall(vim.diagnostic.config, {
    virtual_lines = virt_lines,
    virtual_text = virt_text,
    signs = {
      severity = { min = sev },
      text = {
        [vim.diagnostic.severity.ERROR] = "●",
        [vim.diagnostic.severity.WARN] = "●",
        [vim.diagnostic.severity.INFO] = "·",
        [vim.diagnostic.severity.HINT] = "·",
      },
    },
    underline = { severity = { min = sev } },
    update_in_insert = (p.diagnosticsInInsert == true),
    severity_sort = true,
    float = {
      border = "rounded",
      source = "always",
      header = "",
      prefix = "",
    },
  })
end

_G.apply_focus_mode = function(enabled)
  if enabled then
    -- Hide sidebar
    if _G.tree_close then pcall(_G.tree_close) end
    -- Hide tab bar
    vim.opt_global.showtabline = 0
    -- Hide terminal bar
    vim.opt_global.laststatus = 0
  else
    local p = _G.minimal_prefs or _G.minimal_default_prefs
    -- Restore sidebar
    if _G.tree_open and p.explorerShowOnStartup then pcall(_G.tree_open) end
    -- Restore tab bar
    vim.opt_global.showtabline = (p.showTopTabBar == false) and 0 or 2
    -- Restore status bar
    local ls = (p.showStatusBar == false) and 0 or 2
    vim.opt_global.laststatus = ls
  end
end

_G.apply_zen_dim = function(enabled)
  if enabled then
    -- Dim inactive windows by adjusting winhighlight
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        local b = vim.api.nvim_win_get_buf(w)
        if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
          local cfg = vim.api.nvim_win_get_config(w)
          if cfg.relative == "" and not vim.wo[w].diff then
            vim.wo[w].winhighlight = "Normal:NormalDim,NormalNC:NormalDim"
          end
        end
      end
    end
    vim.api.nvim_set_hl(0, "NormalDim", { link = "Normal", default = true, bg = "#1a1a2e" })
  else
    -- Restore normal highlighting
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        vim.wo[w].winhighlight = ""
      end
    end
    pcall(vim.api.nvim_del_hl, 0, "NormalDim")
  end
end

_G.apply_minimal_prefs = function(opts)
  opts = opts or {}
  local p = _G.minimal_prefs or _G.minimal_default_prefs
  if opts.sync_legacy then
    p.lineNumbers = p.relativenumber and "relative" or (p.lineNumbers == "off" and "off" or "on")
  else
    p.relativenumber = (p.lineNumbers == "relative")
  end

  local ts = math.max(1, math.min(16, tonumber(p.tabSize) or 2))
  local exp = (p.insertSpaces ~= false)
  vim.opt_global.tabstop = ts
  vim.opt_global.shiftwidth = ts
  vim.opt_global.softtabstop = ts
  vim.opt_global.expandtab = exp
  vim.opt_global.wrap = (p.wrap ~= false)
  vim.opt_global.number = (p.lineNumbers ~= "off")
  vim.opt_global.relativenumber = (p.lineNumbers == "relative")
  vim.opt_global.cursorline = (p.cursorLineHighlight ~= false)
  vim.opt_global.signcolumn = p.signColumn or "yes:1"
  vim.opt_global.scrolloff = math.max(0, math.min(20, tonumber(p.scrollOff) or 2))
  vim.opt_global.mouse = (p.mouseSupport == false) and "" or "a"
  vim.opt_global.autoread = (p.autoReload ~= false)
  vim.opt_global.fixeol = (p.insertFinalNewline ~= false)
  vim.opt.mouse = (p.mouseSupport == false) and "" or "a"
  vim.opt.autoread = (p.autoReload ~= false)
  vim.opt.showtabline = (p.showTopTabBar == false) and 0 or 2
  local term_open = false
  if _G.get_term_win then
    local tw = _G.get_term_win()
    term_open = (tw ~= nil and vim.api.nvim_win_is_valid(tw))
  end
  local ls = (p.showStatusBar == false) and 0 or 2
  if term_open then ls = 0 end
  vim.opt_global.laststatus = ls
  vim.opt.laststatus = ls
  vim.opt_global.showtabline = (p.showTopTabBar == false) and 0 or 2
  do
    local cb = vim.api.nvim_get_current_buf()
    local cft = vim.api.nvim_buf_is_valid(cb) and vim.bo[cb].filetype or ""
    if _G.active_menu_close_fn ~= nil and _G.set_picker_cursor then
      _G.set_picker_cursor("MenuCursorHidden")
    elseif vim.api.nvim_buf_is_valid(cb) and (cft == "minimal_home" or vim.b[cb].is_homescreen) and _G.set_picker_cursor then
      _G.set_picker_cursor("HomescreenCursorHidden")
    elseif cft == "NvimTree" and _G.hide_sidebar_cursor then
      _G.hide_sidebar_cursor()
    else
      vim.opt.guicursor = _G.get_default_guicursor()
    end
  end

  _G.minimal_autosave_enabled = (p.autoSave ~= "off")
  _G.spotlight_dimmer_enabled = (p.dimMenuBackdrop == true)
  -- Reset theme-derived highlights when OLED toggle changes
  if _G.minimal_last_oled ~= nil then
    if (_G.minimal_last_oled ~= (p.oledBlack == true)) then
      if _G.ThemeEngine and _G.ThemeEngine.apply_theme then
        local t = (p.colorTheme) or "onedark"
        pcall(_G.ThemeEngine.apply_theme, t)
      end
    end
  end
  _G.minimal_last_oled = (p.oledBlack == true)
  if p.oledBlack == true then
    pcall(vim.api.nvim_set_hl, 0, "Normal", { bg = "#000000" })
    pcall(vim.api.nvim_set_hl, 0, "NormalNC", { bg = "#000000" })
    pcall(vim.api.nvim_set_hl, 0, "SignColumn", { bg = "#000000" })
    pcall(vim.api.nvim_set_hl, 0, "EndOfBuffer", { bg = "#000000" })
  end

  vim.opt_global.listchars = { tab = "→ ", trail = "·", nbsp = "␣", space = "·", extends = "›", precedes = "‹" }

  vim.opt_global.confirm = (p.confirmUnsavedOnQuit ~= false)
  vim.opt_global.autoindent = (p.autoIndent ~= false)
  vim.opt_global.smartindent = (p.smartIndent ~= false)
  vim.opt_global.smoothscroll = (p.smoothScroll ~= false)
  _G.minimal_autosave_enabled = (p.autoSave ~= "off")
  _G.spotlight_dimmer_enabled = (p.dimMenuBackdrop == true)

  -- Intelligence extras
  if vim.lsp and vim.lsp.inlay_hint then
    pcall(vim.lsp.inlay_hint.enable, p.inlayHints == true)
  end
  vim.g.minimal_semantic_tokens = (p.semanticTokens ~= false)
  if p.semanticTokens == false then
    for _, client in ipairs((vim.lsp and vim.lsp.get_clients and vim.lsp.get_clients()) or {}) do
      pcall(function() client.server_capabilities.semanticTokensProvider = nil end)
    end
  end
  if vim.lsp and vim.lsp.codelens then
    if p.codeLens == false then
      if vim.lsp.codelens.enable then
        pcall(vim.lsp.codelens.enable, false)
      elseif vim.lsp.codelens.clear then
        pcall(vim.lsp.codelens.clear)
      end
    elseif vim.lsp.codelens.enable then
      pcall(vim.lsp.codelens.enable, true)
    end
  end

  if not p.modalVimMode and _G.vim_mode_active and _G.set_vim_mode then
    pcall(_G.set_vim_mode, false)
  end

  if _G.apply_focus_mode then pcall(_G.apply_focus_mode, p.focusMode == true) end
  if _G.apply_zen_dim then pcall(_G.apply_zen_dim, p.zenDim == true) end

  -- Keep Neovim's own status messages ("file opened", buffer names) quiet.
  pcall(function() vim.opt.shortmess:append("FOTWAfilnxtToOcC") end)
  vim.opt.report = 9999
  vim.opt.title = false
  vim.opt.showcmd = false
  vim.opt.showmode = false
  vim.opt.ruler = false
  vim.opt.winbar = ""
  pcall(function() vim.opt.messagesopt = "wait:0,history:0,progress:c" end)

  -- Ensure terminal ANSI palette stays readable on every theme.
  if _G.apply_terminal_ansi_colors then pcall(_G.apply_terminal_ansi_colors) end
  if package.loaded["gitsigns"] then
    local ok_gs, gs = pcall(require, "gitsigns")
    if ok_gs and gs.toggle_current_line_blame then
      pcall(gs.toggle_current_line_blame, p.gitBlameInline == true)
      local cur = vim.api.nvim_get_current_buf()
      if vim.api.nvim_buf_is_valid(cur) and vim.bo[cur].buftype == "" then
        pcall(gs.attach, { bufnr = cur, force = true })
      end
      pcall(gs.refresh)
    end
  end
  if vim.g.neovide then
    pcall(function()
      if p.fontLigatures == false then
        vim.g.neovide_font_features = {}
      else
        vim.g.neovide_font_features = { "liga", "calt" }
      end
    end)
    if _G.apply_neovide_instant_settings then
      pcall(_G.apply_neovide_instant_settings)
    end
  end

  -- Apply window & buffer local options cleanly per window (editor vs UI/float)
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if _G.sync_window_editor_options then
      _G.sync_window_editor_options(w, opts)
    end
  end

  if _G.apply_rainbow_hls then pcall(_G.apply_rainbow_hls) end
  if package.loaded["ibl"] then
    local ok_i, ibl = pcall(require, "ibl")
    if ok_i and ibl.update then
      pcall(ibl.update, { enabled = (p.indent_guides ~= false) })
    end
  end
  if package.loaded["rainbow-delimiters"] then
    local ok_rd, rd = pcall(require, "rainbow-delimiters")
    if ok_rd then
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" and not vim.b[b].minimal_large_file then
          if p.rainbowBrackets ~= false and rd.enable then
            pcall(rd.enable, b)
          elseif p.rainbowBrackets == false and rd.disable then
            pcall(rd.disable, b)
          end
        end
      end
    end
  end

  if _G.update_window_winbar then
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then pcall(_G.update_window_winbar, w) end
    end
  end

  if _G.apply_minimal_diagnostic_config then
    _G.apply_minimal_diagnostic_config()
  end

  if _G.set_autopairs_enabled then
    pcall(_G.set_autopairs_enabled, p.autoClosingBrackets ~= false)
  end
  if _G.sync_tree_hidden_filter then
    pcall(_G.sync_tree_hidden_filter)
  end
  -- Apply spell toggle to ordinary editor windows only
  pcall(function()
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        local cfg = vim.api.nvim_win_get_config(w)
        if cfg.relative == "" and not vim.wo[w].diff then
          local b = vim.api.nvim_win_get_buf(w)
          local bt = vim.bo[b].buftype
          local ft = vim.bo[b].filetype
          if bt == "" and ft ~= "NvimTree" and ft ~= "minimal_home" and ft ~= "color-picker" and not vim.b[b].is_picker and not vim.b[b].is_homescreen then
            local is_prose = (ft == "markdown" or ft == "text" or ft == "gitcommit")
            local want = (is_prose and (p.spell_in_prose ~= false)) or (p.spell_in_code == true)
            pcall(function() vim.wo[w].spell = want end)
          end
        end
      end
    end
  end)
  if opts.apply_font and _G.FontEngine and _G.FontEngine.apply_config then
    pcall(_G.FontEngine.apply_config, _G.FontEngine.get_config())
  end
  pcall(vim.cmd, "redrawstatus!")
  pcall(vim.cmd, "redrawtabline")
end

vim.opt.relativenumber = (_G.minimal_prefs.lineNumbers == "relative")
vim.opt.wrap = (_G.minimal_prefs.wrap ~= false)

-- Large-file fast mode (configurable threshold, default > 1.5 MB): skip heavy syntax/treesitter/LSP/undo
_G.safe_autocmd("BufReadPre", {
  callback = function(args)
    local name = args.file or vim.api.nvim_buf_get_name(args.buf)
    if not name or name == "" then return end
    local mb = math.max(0.25, tonumber((_G.minimal_prefs and _G.minimal_prefs.largeFileLimitMB) or 1.5) or 1.5)
    local limit_bytes = math.floor(mb * 1024 * 1024)
    local st = (vim.uv or vim.loop).fs_stat(name)
    if st and st.size > limit_bytes then
      vim.b[args.buf].minimal_large_file = true
      vim.bo[args.buf].undofile = false
      vim.bo[args.buf].swapfile = false
      vim.b[args.buf].gitsigns_disable = true
      vim.b[args.buf].ibl_disable = true
      vim.schedule(function()
        if vim.api.nvim_buf_is_valid(args.buf) then
          pcall(vim.cmd, "syntax off")
          for _, w in ipairs(vim.fn.win_findbuf(args.buf)) do
            if vim.api.nvim_win_is_valid(w) then
              vim.wo[w].spell = false
              vim.wo[w].wrap = false
              vim.wo[w].foldmethod = "manual"
            end
          end
        end
      end)
    end
  end,
})

-- Spell Checker: enabled cleanly on prose files only by default; code files keep 'noplainbuffer' so identifiers are never underlined
vim.opt.spellcapcheck = ""
vim.opt.spelllang = { "en_us" }
pcall(function() vim.opt.spelloptions:append("camel") end)
vim.opt.spellfile = vim.fn.stdpath("config") .. "/spell/en.utf-8.add"

local prose_spell_fts = {
  markdown = true,
  text = true,
  gitcommit = true,
  rst = true,
  tex = true,
  plaintex = true,
  org = true,
  asciidoc = true,
}

_G.apply_spell_highlights = function()
  local is_light = (vim.o.background == "light")
  vim.api.nvim_set_hl(0, "SpellBad", { undercurl = true, sp = is_light and "#c93048" or "#f38ba8" })
  vim.api.nvim_set_hl(0, "SpellCap", { undercurl = true, sp = is_light and "#b06d09" or "#fab387" })
  vim.api.nvim_set_hl(0, "SpellLocal", { undercurl = true, sp = is_light and "#2468c8" or "#61afef" })
  vim.api.nvim_set_hl(0, "SpellRare", { undercurl = true, sp = is_light and "#7c47c2" or "#cba6f7" })
end

local function ensure_code_spell(buf, win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
  if vim.b[buf].is_renaming or vim.b[buf].is_picker or vim.b[buf].is_homescreen or vim.b[buf].minimal_large_file then return end
  local ft = vim.bo[buf].filetype
  local bt = vim.bo[buf].buftype
  local name = vim.api.nvim_buf_get_name(buf)
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or ft == "color-picker" or name:match("NvimTree") then
    return
  end

  if vim.bo[buf].spelllang == "" then
    vim.bo[buf].spelllang = "en_us"
  end
  vim.bo[buf].spellcapcheck = ""

  local is_prose = prose_spell_fts[ft] == true
  local has_ts = false
  if not is_prose and ft ~= "" then
    local ok_p = pcall(vim.treesitter.get_parser, buf)
    has_ts = ok_p
  end

  -- Preserve 'noplainbuffer' on code buffers so only @spell comments are checked when spell is toggled on
  local cur_spo = vim.bo[buf].spelloptions or ""
  local parts = {}
  local has_camel = false
  local has_noplain = false
  for _, p in ipairs(vim.split(cur_spo, ",", { trimempty = true })) do
    if p == "camel" then has_camel = true end
    if p == "noplainbuffer" then has_noplain = true end
    table.insert(parts, p)
  end
  if not has_camel then table.insert(parts, "camel") end
  if not is_prose and has_ts and not has_noplain then
    table.insert(parts, "noplainbuffer")
  end
  local next_spo = table.concat(parts, ",")
  if cur_spo ~= next_spo then
    vim.bo[buf].spelloptions = next_spo
  end

  local want_spell = (is_prose and (_G.minimal_prefs.spell_in_prose ~= false)) or (_G.minimal_prefs.spell_in_code and has_ts)
  if vim.b[buf].spell_override ~= nil then
    want_spell = vim.b[buf].spell_override
  end

  if win and vim.api.nvim_win_is_valid(win) then
    local cfg = vim.api.nvim_win_get_config(win)
    if cfg.relative == "" and not vim.wo[win].diff then
      if vim.wo[win].spell ~= want_spell then
        vim.wo[win].spell = want_spell
      end
    end
  end
end

vim.defer_fn(function()
  vim.opt.clipboard = "unnamedplus"
  vim.opt_global.spell = false
  _G.apply_spell_highlights()
  ensure_code_spell(vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win())
end, 12)
vim.opt.shortmess:append("I")            -- Hide Neovim splash screen
vim.opt.fillchars = {
  vert = "│",
  vertleft = "│",
  vertright = "│",
  verthoriz = "│",
  horiz = "─",
  horizup = "┴",
  horizdown = "┬",
  stl = "─",
  stlnc = "─",
  eob = " ",
  foldopen = "▼",
  foldclose = "▶",
  foldsep = " ",
}
vim.opt.showmode = false                 -- Hide '-- INSERT --' (always typing)
vim.opt.showcmd = false                  -- Hide command keystrokes
vim.opt.updatetime = 350                 -- Responsive diagnostics/git updates without firing on brief typing pauses
vim.opt.ttimeoutlen = 50                 -- Alt-key decoding (5ms was too tight for some terminals)
vim.opt.timeoutlen = 1000                -- Comfortable chord timeout for Ctrl+K chords (VS Code style)
vim.opt.redrawtime = 1500                -- Cap regex syntax redraw time on huge files
vim.opt.synmaxcol = 300                  -- Prevent syntax lag on minified single-line files
vim.opt.virtualedit = "onemore"          -- Allow cursor past end of line (Notepad behavior)
vim.opt.tabstop = tonumber(_G.minimal_prefs.tabSize) or 2
vim.opt.shiftwidth = tonumber(_G.minimal_prefs.tabSize) or 2
vim.opt.softtabstop = tonumber(_G.minimal_prefs.tabSize) or 2
vim.opt.expandtab = (_G.minimal_prefs.insertSpaces ~= false)
vim.opt.mouse = (_G.minimal_prefs.mouseSupport == false) and "" or "a"
vim.opt.mousemoveevent = true            -- Smooth mouse hover and pointer tracking
vim.opt.mousescroll = "ver:1,hor:3"      -- Smooth 1-line-per-tick mouse and trackpad scrolling
vim.opt.smoothscroll = false             -- Instant (no animation) screen-line scrolling
vim.opt.scrolloff = tonumber(_G.minimal_prefs.scrollOff) or 2
vim.opt.autoread = (_G.minimal_prefs.autoReload ~= false)
vim.opt.fixeol = (_G.minimal_prefs.insertFinalNewline ~= false)
vim.g.python_recommended_style = 0
vim.g.rust_recommended_style = 0
vim.g.markdown_recommended_style = 0

-- Natural screen-line navigation across wrapped lines in normal & visual mode
vim.keymap.set({ "n", "x" }, "<Up>", function()
  return vim.v.count == 0 and "g<Up>" or "<Up>"
end, { expr = true, silent = true, desc = "Visual Line Up" })
vim.keymap.set({ "n", "x" }, "<Down>", function()
  return vim.v.count == 0 and "g<Down>" or "<Down>"
end, { expr = true, silent = true, desc = "Visual Line Down" })
vim.keymap.set({ "n", "x" }, "k", function()
  return vim.v.count == 0 and "gk" or "k"
end, { expr = true, silent = true, desc = "Relative Line Up" })
vim.keymap.set({ "n", "x" }, "j", function()
  return vim.v.count == 0 and "gj" or "j"
end, { expr = true, silent = true, desc = "Relative Line Down" })

-- Top Tabs Bar: Always show tabs like VS Code (configurable in Settings)
vim.opt.showtabline = (_G.minimal_prefs.showTopTabBar == false) and 0 or 2
-- Bottom status bar: line/col, encoding, file size, git branch (configurable in Settings)
vim.opt.laststatus = (_G.minimal_prefs.showStatusBar == false) and 0 or 2
vim.opt.cmdheight = 0
-- Enable experimental ui2 for smoother cmdheight=0 message/command-line handling
pcall(function() require("vim._core.ui2").enable({}) end)

local _sl_mode_map = { n = "NORMAL", i = "INSERT", v = "VISUAL", V = "V-LINE", ["\22"] = "V-BLOCK", c = "COMMAND", t = "TERMINAL", R = "REPLACE", s = "SELECT" }
local _sl_diag_cache = {}
local _sl_lsp_cache = {}
_G.safe_autocmd("DiagnosticChanged", {
  callback = function(ev)
    if ev.buf then _sl_diag_cache[ev.buf] = nil end
  end,
})
_G.safe_autocmd({ "LspAttach", "LspDetach", "BufDelete", "BufWipeout" }, {
  callback = function(ev)
    if ev.buf then
      _sl_lsp_cache[ev.buf] = nil
      if ev.event == "BufDelete" or ev.event == "BufWipeout" then
        _sl_diag_cache[ev.buf] = nil
      end
    end
  end,
})

_G.get_minimal_statusline = function()
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local minimal = (p.statusBarItems == "minimal")
  local win = (vim.g.statusline_winid and vim.g.statusline_winid ~= 0) and vim.g.statusline_winid or vim.api.nvim_get_current_win()
  if not win or not vim.api.nvim_win_is_valid(win) then return "%#WinSeparator#%=" end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return "%#WinSeparator#%=" end
  local tw = _G.get_term_win and _G.get_term_win()
  if vim.o.laststatus == 0 or (tw and vim.api.nvim_win_is_valid(tw)) then
    return "%#WinSeparator#%="
  end
  local bo = vim.bo[buf]
  local ft = bo.filetype
  local bt = bo.buftype
  if ft == "NvimTree" or ft == "minimal_home" or bt == "nofile" or bt == "terminal" then
    return "%#StatusLine#  %="
  end

  local sep = " %#StatusLineSep#│%#StatusLine# "
  local mode = vim.api.nvim_get_mode().mode
  local mode_str = _sl_mode_map[mode] or mode:upper()

  -- Git branch
  local branch = ""
  local sd = vim.b[buf].gitsigns_status_dict
  if sd and sd.head then
    branch = sd.head
  elseif vim.g.gitsigns_head then
    branch = vim.g.gitsigns_head
  end
  local git_part = (branch ~= "") and ("%#StatusLineAccent# " .. branch) or ""

  -- Diagnostics (cached per buffer until DiagnosticChanged)
  local diag_part = _sl_diag_cache[buf]
  if diag_part == nil then
    diag_part = ""
    local ok_d, diags = pcall(vim.diagnostic.get, buf)
    if ok_d and diags and #diags > 0 then
      local e, w = 0, 0
      local err_sev = vim.diagnostic.severity.ERROR
      local warn_sev = vim.diagnostic.severity.WARN
      for i = 1, #diags do
        local sev = diags[i].severity
        if sev == err_sev then e = e + 1 elseif sev == warn_sev then w = w + 1 end
      end
      if e > 0 or w > 0 then
        diag_part = "%#StatusLineModified# " .. (e > 0 and ("E:" .. e) or "") .. (e > 0 and w > 0 and " " or "") .. (w > 0 and ("W:" .. w) or "")
      end
    end
    _sl_diag_cache[buf] = diag_part
  end

  -- LSP (cached per buffer until LspAttach/LspDetach)
  local lsp_part = ""
  if not minimal then
    lsp_part = _sl_lsp_cache[buf]
    if lsp_part == nil then
      lsp_part = ""
      local ok_l, clients = pcall(vim.lsp.get_clients, { bufnr = buf })
      if ok_l and clients and #clients > 0 then
        local names = {}
        for i = 1, #clients do names[i] = clients[i].name end
        lsp_part = "%#StatusLineMuted# " .. table.concat(names, ",")
      end
      _sl_lsp_cache[buf] = lsp_part
    end
  end

  -- Line / Col / progress via C API
  local cur = vim.api.nvim_win_get_cursor(win)
  local line = cur[1]
  local col = cur[2] + 1
  local total_lines = vim.api.nvim_buf_line_count(buf)
  local pct = total_lines > 0 and math.floor(line / total_lines * 100) or 100
  local pos_part = string.format("%#StatusLine# %d:%d  %d%%%%", line, col, pct)

  local ft_part = (not minimal and ft and ft ~= "") and ("%#StatusLineMuted#" .. ft) or ""
  local enc = (bo.fileencoding ~= "" and bo.fileencoding) or vim.o.encoding
  local enc_part = (not minimal) and ("%#StatusLineMuted#" .. (enc or "")) or ""
  local modified = bo.modified and "%#StatusLineModified# ●" or (bo.readonly and " " or "")

  local left = "%#StatusLineAccent#" .. mode_str .. sep .. git_part .. (git_part ~= "" and sep or "") .. diag_part .. (diag_part ~= "" and sep or "") .. lsp_part .. (lsp_part ~= "" and sep or "") .. ft_part
  local mid = "%#StatusLine#%="
  local right = modified .. (enc_part ~= "" and sep or "") .. enc_part .. sep .. pos_part .. " "

  return left .. mid .. right
end

vim.opt_global.statusline = "%!v:lua._G.get_minimal_statusline()"
vim.opt.statusline = "%!v:lua._G.get_minimal_statusline()"

-- Refresh statusline on mode / buffer / resize changes only.
-- CursorMoved/CursorMovedI are intentionally excluded: forcing redrawstatus on
-- every cursor move is a major source of lag. Neovim already repaints the
-- statusline during normal redraws, so line/col stays correct without it.
_G.safe_autocmd({ "BufEnter", "BufWritePost", "ModeChanged", "VimResized" }, {
  callback = function()
    pcall(vim.cmd, "redrawstatus")
  end,
})

-- Cursors: Respect user cursorStyle & cursorBlinking preference (default: sleek blinking vertical bar)
vim.opt.guicursor = _G.get_default_guicursor()

-- Sidebar cursor invisibility helpers
local sidebar_cursor_hidden = false

_G.hide_sidebar_cursor = function()
  local cur_win = vim.api.nvim_get_current_win()
  if not cur_win or not vim.api.nvim_win_is_valid(cur_win) then return end
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if vim.bo[cur_buf].filetype ~= "NvimTree" then return end

  pcall(function()
    if _G._sidebar_sel_bg_focused then
      vim.api.nvim_set_hl(0, "NvimTreeCursorLine", { bg = _G._sidebar_sel_bg_focused })
      vim.api.nvim_set_hl(0, "NvimTreeCursorLineNr", { bg = _G._sidebar_sel_bg_focused })
      pcall(vim.api.nvim_set_hl, 0, "NvimTreeCursor", { bg = _G._sidebar_sel_bg_focused })
    end
    local accent = _G._sidebar_accent_fg
    if not accent then
      local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
      accent = (fn_hl and fn_hl.fg) and string.format("#%06x", fn_hl.fg) or "#61afef"
    end
    -- Crisp horizontal accent bar cursor under the icon so Neovide animates the
    -- focus glide from editor to sidebar without ever covering the file icon.
    vim.api.nvim_set_hl(0, "SidebarCursor", { nocombine = true, fg = accent, bg = accent })
    local base_gc = _G.get_default_guicursor and _G.get_default_guicursor() or "n-v-c-sm:ver25-blinkoff0,i-ci-ve:ver25-blinkoff0,r-cr-o:hor20,t:ver25-blinkoff0"
    vim.opt.guicursor = base_gc:gsub("^n%-v%-c%-sm:[^,]+", "n-v-c-sm:hor20-SidebarCursor/lSidebarCursor-blinkoff0")
    sidebar_cursor_hidden = true
  end)
end

_G.restore_sidebar_cursor = function()
  if not sidebar_cursor_hidden then return end
  sidebar_cursor_hidden = false
  pcall(function()
    if _G._sidebar_sel_bg_unfocused then
      vim.api.nvim_set_hl(0, "NvimTreeCursorLine", { bg = _G._sidebar_sel_bg_unfocused })
      vim.api.nvim_set_hl(0, "NvimTreeCursorLineNr", { bg = _G._sidebar_sel_bg_unfocused })
      pcall(vim.api.nvim_set_hl, 0, "NvimTreeCursor", { bg = _G._sidebar_sel_bg_unfocused })
    end
  end)
  if _G.active_menu_close_fn ~= nil and _G.set_picker_cursor then
    pcall(_G.set_picker_cursor, "MenuCursorHidden")
    return
  end
  pcall(function()
    vim.opt.guicursor = _G.get_default_guicursor()
  end)
end

-- 2. Modeless Selection Rules
vim.opt.keymodel = "startsel,stopsel"    -- Shift keys start selection, non-shift stops
vim.opt.selection = "exclusive"          -- Selection ends before cursor col (modeless standard)
vim.opt.selectmode = "mouse,key"         -- Mouse and Shift-keys start Select mode

vim.g.startup_done = false

-- 3. PERMANENT INSERT MODE ENFORCEMENT
-- Automatically enter and stay locked in Insert Mode in text buffers and Terminal mode in terminal,
-- but Normal Mode in the sidebar and floating pickers/dialogs.
local function is_typeahead_or_snippet_busy()
  if vim.g.minimal_mc_active then return true end
  local ok_gc, ch = pcall(vim.fn.getchar, 1)
  if ok_gc and ch ~= 0 and ch ~= "" then return true end
  if package.loaded["cmp"] then
    local ok_fk, fk = pcall(require, "cmp.utils.feedkeys")
    if ok_fk and fk and fk.call and type(fk.call.callbacks) == "table" and next(fk.call.callbacks) ~= nil then
      return true
    end
  end
  if package.loaded["luasnip"] then
    local ok_ls, ls_fk = pcall(require, "luasnip.util.feedkeys")
    if ok_ls and ls_fk and ls_fk.last_state then
      local ok_st, st = pcall(ls_fk.last_state)
      if ok_st and type(st) == "table" and st.mode and st.mode ~= "n" then
        return true
      end
    end
  end
  return false
end

local function enforce_buffer_mode()
  if _G.vim_mode_active then return end
  if vim.g.minimal_is_quitting or _G.active_menu_close_fn ~= nil then return end
  if vim.fn.getcmdwintype() ~= "" then return end
  local cur_mode = vim.fn.mode()
  -- Never interrupt active Visual or Select text selection (editor or terminal)
  if cur_mode:match("[vVsS\22\19]") or _G._minimal_term_selecting then
    return
  end
  local cur_win = vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(cur_win) then return end
  local win_cfg = vim.api.nvim_win_get_config(cur_win)
  if win_cfg.relative ~= "" then
    -- Floating window! Keep in Normal mode so sliders, pickers, and popups operate seamlessly
    return
  end
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if vim.b[cur_buf].is_renaming or vim.b[cur_buf].is_picker then
    return
  end
  local cur_ft = vim.bo[cur_buf].filetype
  if cur_ft == "color-picker" then
    return
  end
  local cur_bt = vim.bo[cur_buf].buftype
  local name = vim.api.nvim_buf_get_name(cur_buf)

  if cur_ft == "NvimTree" or name:match("NvimTree") ~= nil then
    _G.hide_sidebar_cursor()
    if not vim.g.minimal_ignore_tree_stopinsert then
      vim.cmd("stopinsert")
    end
  elseif cur_ft == "minimal_home" or vim.b[cur_buf].is_homescreen then
    sidebar_cursor_hidden = false
    if _G.set_picker_cursor then
      _G.set_picker_cursor("HomescreenCursorHidden")
    end
    if not vim.g.minimal_ignore_tree_stopinsert then
      vim.cmd("stopinsert")
    end
  elseif cur_bt == "terminal" then
    _G.restore_sidebar_cursor()
    if _G.restore_picker_cursor then _G.restore_picker_cursor() end
    if vim.fn.mode() ~= "t" then
      vim.cmd("startinsert")
    end
  elseif cur_bt == "" and cur_ft ~= "NvimTree" and not name:match("NvimTree") and cur_ft ~= "minimal_home" and not vim.b[cur_buf].is_homescreen then
    _G.restore_sidebar_cursor()
    if _G.restore_picker_cursor then _G.restore_picker_cursor() end
    ensure_code_spell(cur_buf, cur_win)
    if name ~= "" then
      vim.bo[cur_buf].buflisted = true
    end
    if not vim.bo[cur_buf].modifiable or vim.bo[cur_buf].readonly then
      return
    end
    if vim.wo[cur_win].diff then
      vim.wo[cur_win].wrap = false
      vim.wo[cur_win].spell = false
      vim.b[cur_buf].ibl_disable = true
      return
    end
    if vim.g.minimal_mc_active and vim.fn.mode():match("^[vVxXn\22]") then
      return
    end
    if is_typeahead_or_snippet_busy() then
      return
    end
    if vim.fn.mode() ~= "i" and vim.fn.mode() ~= "s" then
      pcall(vim.cmd, "startinsert")
    end
  end
end

_G.safe_autocmd({ "BufEnter", "BufWinEnter", "WinEnter", "FocusGained", "VimEnter" }, {
  pattern = "*",
  callback = enforce_buffer_mode,
})

local function apply_diff_window_polish()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) and vim.wo[w].diff then
      vim.wo[w].wrap = false
      vim.wo[w].spell = false
      local b = vim.api.nvim_win_get_buf(w)
      if b and vim.api.nvim_buf_is_valid(b) then
        vim.b[b].ibl_disable = true
      end
      if _G.update_window_winbar then pcall(_G.update_window_winbar, w) end
    end
  end
end

_G.safe_autocmd({ "OptionSet" }, {
  pattern = "diff",
  callback = function() vim.schedule(apply_diff_window_polish) end,
})
_G.safe_autocmd("DiffUpdated", {
  callback = function() vim.schedule(apply_diff_window_polish) end,
})

local _mode_snap_timer = nil
local function schedule_normal_mode_snap(retries)
  if _mode_snap_timer then
    pcall(function() _mode_snap_timer:stop(); _mode_snap_timer:close() end)
    _mode_snap_timer = nil
  end
  _mode_snap_timer = vim.defer_fn(function()
    _mode_snap_timer = nil
    if vim.g.minimal_is_quitting or _G.active_menu_close_fn ~= nil or _G.vim_mode_active then return end
    if vim.fn.mode() ~= "n" then return end
    local cur_buf = vim.api.nvim_get_current_buf()
    if vim.api.nvim_buf_is_valid(cur_buf) and vim.bo[cur_buf].buftype == "terminal" then return end
    if is_typeahead_or_snippet_busy() then
      if (retries or 0) < 8 then
        schedule_normal_mode_snap((retries or 0) + 1)
      end
      return
    end
    enforce_buffer_mode()
  end, 35)
end

_G.safe_autocmd("ModeChanged", {
  pattern = "*:n",
  callback = function()
    if vim.g.minimal_is_quitting or _G.active_menu_close_fn ~= nil or _G.vim_mode_active then return end
    local cur_buf = vim.api.nvim_get_current_buf()
    -- Do not snap terminal buffers back into terminal-insert on ModeChanged:
    -- preserves mouse drag selection, scrollback browsing, and Ctrl+\ Ctrl+N.
    if vim.api.nvim_buf_is_valid(cur_buf) and vim.bo[cur_buf].buftype == "terminal" then
      return
    end
    schedule_normal_mode_snap(0)
  end,
})

_G.safe_autocmd({ "BufLeave", "WinLeave" }, {
  pattern = "*",
  callback = function(ev)
    if vim.bo[ev.buf].filetype == "NvimTree" then
      _G.restore_sidebar_cursor()
    end
  end,
})

_G.safe_autocmd("VimLeavePre", {
  pattern = "*",
  callback = function()
    if _G.clear_crash_flag then pcall(_G.clear_crash_flag) end
    if _G.persist_terminal_height and _G.get_term_win and _G.get_term_win() and vim.api.nvim_win_is_valid(_G.get_term_win()) then
      local h = vim.api.nvim_win_get_height(_G.get_term_win())
      if h and h > 2 then
        _G.persist_terminal_height(h)
      end
    end
    _G.restore_sidebar_cursor()
  end,
})
_G.packadd_safe = packadd_safe
_G._prose_spell_fts = prose_spell_fts
_G.ensure_code_spell = ensure_code_spell
_G.enforce_buffer_mode = enforce_buffer_mode

-- Vim-mode toggle (optional): when enabled, Alt+; drops into Normal mode for real Neovim commands.
-- Default stays insert-only; no behavior changes unless the setting is enabled.
_G.vim_mode_active = false
local _blocked_ctrl_keys = { "<C-l>", "<C-o>", "<C-r>", "<C-t>", "<C-^>", "<C-@>" }
local function _block_ctrl_keys()
  for _, k in ipairs(_blocked_ctrl_keys) do
    for _, m in ipairs({ "i", "s", "n", "v" }) do
      pcall(vim.keymap.set, m, k, "<nop>", { silent = true, desc = "Blocked Unassigned Key" })
    end
  end
end
local function _unblock_ctrl_keys()
  for _, k in ipairs(_blocked_ctrl_keys) do
    for _, m in ipairs({ "i", "s", "n", "v" }) do
      pcall(vim.keymap.del, m, k)
    end
  end
end

_G.set_vim_mode = function(active, opts)
  opts = opts or {}
  if active and not (_G.minimal_prefs and _G.minimal_prefs.modalVimMode) then
    vim.notify("Enable 'Modal Vim Mode' in Settings to use Vim keybinds (Esc / Alt+;).", vim.log.levels.INFO)
    return
  end
  local target = (active == true)
  local changed = (_G.vim_mode_active ~= target)
  _G.vim_mode_active = target
  if target then
    -- Restore colon command line and unblock ctrl keys for real Vim.
    pcall(vim.keymap.del, "n", ":")
    _unblock_ctrl_keys()
    pcall(vim.cmd, "stopinsert")
    if changed then
      vim.notify("Vim mode active (Normal)", vim.log.levels.INFO, { timeout = 1500 })
    end
  else
    -- Re-block ctrl keys and remap colon back to insert mode.
    _block_ctrl_keys()
    pcall(vim.keymap.set, "n", ":", "<cmd>startinsert<cr>", {})
    if changed then
      vim.notify("Insert mode active", vim.log.levels.INFO, { timeout = 1500 })
    end
    if not opts.skip_enforce then
      pcall(enforce_buffer_mode)
    end
  end
end

_G.safe_autocmd("InsertEnter", {
  pattern = "*",
  callback = function(args)
    if not (_G.minimal_prefs and _G.minimal_prefs.modalVimMode) then return end
    if not _G.vim_mode_active then return end
    if _G.active_menu_close_fn ~= nil or vim.g.minimal_mc_active then return end
    local buf = args.buf
    local win = vim.api.nvim_get_current_win()
    if not buf or not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_win_is_valid(win) then return end
    if vim.api.nvim_win_get_config(win).relative ~= "" then return end
    local bt = vim.bo[buf].buftype
    local ft = vim.bo[buf].filetype
    if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or ft == "color-picker" or vim.b[buf].is_picker or vim.b[buf].is_homescreen or vim.b[buf].is_renaming then
      return
    end
    _G.set_vim_mode(false, { skip_enforce = true })
  end,
})

_G.toggle_vim_mode = function()
  _G.set_vim_mode(not _G.vim_mode_active)
end
vim.api.nvim_create_user_command("MinimalVimMode", function() _G.toggle_vim_mode() end, {})


-- Global editor window and buffer discovery helpers
local function find_editor_win()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) then
      local cfg = vim.api.nvim_win_get_config(w)
      if cfg.relative == "" then
        local b = vim.api.nvim_win_get_buf(w)
        local ft = vim.bo[b].filetype
        local bt = vim.bo[b].buftype
        local name = vim.api.nvim_buf_get_name(b)
        if ft ~= "NvimTree" and bt ~= "terminal" and not vim.w[w].minimal_terminal_drawer and not name:match("NvimTree") then
          return w
        end
      end
    end
  end
  return nil
end
_G.find_editor_win = find_editor_win

local function get_listed_editor_bufs()
  local bufs = {}
  for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    local bt = vim.bo[info.bufnr].buftype
    local ft = vim.bo[info.bufnr].filetype
    local is_home = vim.b[info.bufnr].is_homescreen or (ft == "minimal_home")
    if bt ~= "terminal" and ft ~= "NvimTree" and not is_home then
      table.insert(bufs, info.bufnr)
    end
  end
  return bufs
end
_G.get_listed_editor_bufs = get_listed_editor_bufs

-- Global Menu Management & Modal Isolation (Only 1 menu open at a time)
_G.active_menu_close_fn = nil
local spotlight_dim_win = nil
local spotlight_dim_buf = nil

_G.apply_menu_theme_highlights = function()
  local is_light = (vim.o.background == "light")
  local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local float_hl = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })
  local border_hl = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
  local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false })
  local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
  local pmenu_hl = vim.api.nvim_get_hl(0, { name = "Pmenu", link = false })

  local hex = function(h, key, fallback)
    return (h and h[key]) and string.format("#%06x", h[key]) or fallback
  end

  local norm_fg = hex(norm_hl, "fg", is_light and "#16191f" or "#abb2bf")
  local float_bg = hex(float_hl, "bg", is_light and "#f3f5fa" or "#1e222a")
  local border_fg = hex(border_hl, "fg", is_light and "#a8b3c8" or "#3e4451")
  local comm_fg = hex(comm_hl, "fg", is_light and "#3f4754" or "#5c6370")
  local fn_fg = hex(fn_hl, "fg", is_light and "#0052cc" or "#61afef")
  local kw_fg = hex(kw_hl, "fg", is_light and "#944a00" or "#e5c07b")
  local vis_bg = hex(vis_hl, "bg", is_light and "#d6e6ff" or "#2d3545")
  local pmenu_bg = hex(pmenu_hl, "bg", float_bg)
  local pill_bg = is_light and "#e6ebf4" or "#21252b"
  local active_pill_bg = is_light and fn_fg or "#2b5278"
  local inactive_fg = is_light and "#3f4754" or "#9da5b4"

  vim.api.nvim_set_hl(0, "PmenuBorder", { bg = pmenu_bg, fg = border_fg })
  vim.api.nvim_set_hl(0, "QuickFixSep", { fg = border_fg })
  vim.api.nvim_set_hl(0, "SpotlightBackdrop", { bg = is_light and "#d8dee9" or "#000000" })
  vim.api.nvim_set_hl(0, "MenuCursorHidden", { blend = 100, fg = float_bg, bg = float_bg })
  vim.api.nvim_set_hl(0, "FolderCursorHidden", { blend = 100, fg = vis_bg, bg = vis_bg })

  vim.api.nvim_set_hl(0, "FontTargetActive", { fg = "#ffffff", bg = active_pill_bg, bold = true })
  vim.api.nvim_set_hl(0, "FontTargetInactive", { fg = comm_fg, bg = pill_bg })
  vim.api.nvim_set_hl(0, "FontSubtabActive", { fg = fn_fg, bold = true, underline = true })
  vim.api.nvim_set_hl(0, "FontSubtabInactive", { fg = norm_fg })
  vim.api.nvim_set_hl(0, "FontItemArrow", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "FontItemActive", { fg = is_light and norm_fg or "#ffffff", bold = true })
  vim.api.nvim_set_hl(0, "FontItemInactive", { fg = inactive_fg })
  vim.api.nvim_set_hl(0, "FontDivider", { fg = border_fg })
  vim.api.nvim_set_hl(0, "FontSearchPrompt", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "FontSearchPlaceholder", { fg = comm_fg, italic = true })

  vim.api.nvim_set_hl(0, "KeybindCatHeader", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "KeybindKey", { fg = kw_fg, bold = true })
  vim.api.nvim_set_hl(0, "KeybindDesc", { fg = norm_fg })
  vim.api.nvim_set_hl(0, "KeybindSep", { fg = border_fg })

  vim.api.nvim_set_hl(0, "FolderPickerSelected", { fg = is_light and norm_fg or "#ffffff", bg = vis_bg, bold = true })
  vim.api.nvim_set_hl(0, "FolderPickerAction", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "FolderPickerDir", { fg = kw_fg })
  vim.api.nvim_set_hl(0, "FolderPickerMuted", { fg = comm_fg, italic = true })
  vim.api.nvim_set_hl(0, "FolderPickerSearch", { fg = fn_fg, bold = true })
  vim.api.nvim_set_hl(0, "FolderPickerSep", { fg = border_fg })
end


_G.spotlight_dimmer_enabled = false

local function show_spotlight_dimmer(current_win)
  if not _G.spotlight_dimmer_enabled then
    if spotlight_dim_win and vim.api.nvim_win_is_valid(spotlight_dim_win) then
      pcall(vim.api.nvim_win_close, spotlight_dim_win, true)
      spotlight_dim_win = nil
    end
    return
  end
  if spotlight_dim_win and vim.api.nvim_win_is_valid(spotlight_dim_win) then
    pcall(vim.api.nvim_win_close, spotlight_dim_win, true)
    spotlight_dim_win = nil
  end
  if not spotlight_dim_buf or not vim.api.nvim_buf_is_valid(spotlight_dim_buf) then
    spotlight_dim_buf = vim.api.nvim_create_buf(false, true)
    vim.bo[spotlight_dim_buf].buftype = "nofile"
    vim.bo[spotlight_dim_buf].bufhidden = "hide"
    vim.b[spotlight_dim_buf].is_spotlight_dimmer = true
  end

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local h = math.max(40, ui.height or 40)
  local w = math.max(120, ui.width or 120)
  local blank_lines = {}
  local row_str = string.rep(" ", w)
  for _ = 1, h do table.insert(blank_lines, row_str) end
  vim.bo[spotlight_dim_buf].modifiable = true
  vim.api.nvim_buf_set_lines(spotlight_dim_buf, 0, -1, false, blank_lines)
  vim.bo[spotlight_dim_buf].modifiable = false

  local ok_w, dwin = pcall(vim.api.nvim_open_win, spotlight_dim_buf, false, {
    relative = "editor",
    row = 0,
    col = 0,
    width = w,
    height = h,
    style = "minimal",
    focusable = false,
    zindex = 45,
  })
  if ok_w and dwin and vim.api.nvim_win_is_valid(dwin) then
    spotlight_dim_win = dwin
    vim.wo[dwin].winhighlight = "Normal:SpotlightBackdrop,EndOfBuffer:SpotlightBackdrop"
    pcall(function() vim.wo[dwin].winblend = 40 end)
  end
end

local function hide_spotlight_dimmer()
  if spotlight_dim_win and vim.api.nvim_win_is_valid(spotlight_dim_win) then
    pcall(vim.api.nvim_win_close, spotlight_dim_win, true)
    spotlight_dim_win = nil
  end
end

_G.set_picker_cursor = function(hl_group)
  pcall(function()
    local hl = hl_group or "MenuCursorHidden"
    local is_light = (vim.o.background == "light")
    local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
    local norm_bg = (norm_hl and norm_hl.bg) and string.format("#%06x", norm_hl.bg) or (is_light and "#f6f4ef" or "#1e222a")
    local float_hl = vim.api.nvim_get_hl(0, { name = "NormalFloat", link = false })
    local float_bg = (float_hl and float_hl.bg) and string.format("#%06x", float_hl.bg) or (is_light and "#f0ede6" or "#1e222a")
    local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false })
    local vis_bg = (vis_hl and vis_hl.bg) and string.format("#%06x", vis_hl.bg) or (is_light and "#dce4f0" or "#2d3545")
    local accent = is_light and "#0052cc" or "#61afef"
    if hl == "FolderCursorHidden" then
      vim.api.nvim_set_hl(0, "FolderCursorHidden", { blend = 100, nocombine = true, fg = accent, bg = accent })
    elseif hl == "HomescreenCursorHidden" then
      vim.api.nvim_set_hl(0, "HomescreenCursorHidden", { blend = 100, fg = norm_bg, bg = norm_bg })
    else
      vim.api.nvim_set_hl(0, "MenuCursorHidden", { blend = 100, nocombine = true, fg = accent, bg = accent })
    end
    vim.opt.guicursor = "n-v-c-sm-i-ci-ve-r-cr-o:hor1-blinkoff0-" .. hl
  end)
end

_G.restore_picker_cursor = function()
  if _G.active_menu_close_fn ~= nil then return end
  local cb = vim.api.nvim_get_current_buf()
  if cb and vim.api.nvim_buf_is_valid(cb) then
    local ft = vim.bo[cb].filetype
    if ft == "minimal_home" or vim.b[cb].is_homescreen then
      _G.set_picker_cursor("HomescreenCursorHidden")
      return
    elseif ft == "NvimTree" then
      _G.hide_sidebar_cursor()
      return
    end
  end
  pcall(function()
    vim.opt.guicursor = _G.get_default_guicursor()
  end)
end

_G.register_active_menu = function(close_fn, current_win)
  if _G.active_menu_close_fn then
    local prev = _G.active_menu_close_fn
    _G.active_menu_close_fn = nil
    pcall(prev)
  end
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) and w ~= current_win and w ~= spotlight_dim_win then
      local cfg = vim.api.nvim_win_get_config(w)
      if cfg.relative ~= "" then
        local b = vim.api.nvim_win_get_buf(w)
        if vim.b[b].is_picker or vim.bo[b].buftype == "nofile" then
          pcall(vim.api.nvim_win_close, w, true)
        end
      end
    end
  end
  _G.active_menu_close_fn = close_fn
  _G.set_picker_cursor()
  show_spotlight_dimmer(current_win)
end

_G.clear_active_menu = function(caller_fn)
  if caller_fn and _G.active_menu_close_fn and _G.active_menu_close_fn ~= caller_fn then
    return
  end
  _G.active_menu_close_fn = nil
  _G.restore_picker_cursor()
  hide_spotlight_dimmer()
end

-- Fast pre-paint active colorscheme load (full ThemeEngine/FontEngine loads on VimEnter + schedule)
do
  local theme_state_file = vim.fn.stdpath("state") .. "/active_theme.txt"
  local active_id = "cyberaurora"
  local tf = io.open(theme_state_file, "r")
  if tf then
    local raw = tf:read("*l")
    tf:close()
    if raw and raw:match("%S") then
      active_id = vim.trim(raw)
    end
  end
  -- Apply the FULL theme (+font/sidebar config) pre-paint so the first
  -- frame is final. Previously only the .vim colorscheme loaded here and
  -- the full ThemeEngine cascade ran again on VimEnter, visibly shifting
  -- highlights/layout after paint. (Also fixes light-theme detection:
  -- noctis_lux/hibernus/lilac were misclassified as dark here.)
  local ok_themes_pre, themes_pre = pcall(require, "minimal_themes")
  if ok_themes_pre and themes_pre.ThemeEngine then
    pcall(themes_pre.ThemeEngine.apply_theme, active_id, { skip_redraw = true })
    if themes_pre.FontEngine then
      pcall(themes_pre.FontEngine.apply_config, themes_pre.FontEngine.get_config(), { skip_redraw = true })
    end
    _G._minimal_boot_theme_applied = true
  else
    local light_themes = { daylight = true, warm_latte = true, mint_breeze = true, noctis_lux = true, noctis_hibernus = true, noctis_lilac = true }
    vim.o.background = light_themes[active_id] and "light" or "dark"
    pcall(vim.cmd, "colorscheme " .. active_id)
  end
end

-- 20. Sleek Modern Layout, Statusline & Window Highlights (fallback only when no colorscheme is active)
vim.api.nvim_set_hl(0, "SignColumn", { bg = "NONE" })
if not vim.g.colors_name or vim.g.colors_name == "" then
  vim.api.nvim_set_hl(0, "NormalFloat", { bg = "#1e222a", fg = "#abb2bf" })
  vim.api.nvim_set_hl(0, "FloatBorder", { bg = "#1e222a", fg = "#3e4452" })
  vim.api.nvim_set_hl(0, "Pmenu", { bg = "#21252b", fg = "#abb2bf" })
  vim.api.nvim_set_hl(0, "PmenuSel", { bg = "#3e4451", fg = "#ffffff", bold = true })
  vim.api.nvim_set_hl(0, "PmenuBorder", { bg = "#21252b", fg = "#4b5263" })
  vim.api.nvim_set_hl(0, "StatusLine", { bg = "NONE", fg = "#abb2bf" })
  vim.api.nvim_set_hl(0, "StatusLineNC", { bg = "NONE", fg = "#5c6370" })
  vim.api.nvim_set_hl(0, "LineNr", { fg = "#4b5263" })
  vim.api.nvim_set_hl(0, "CursorLineNr", { fg = "#61afef", bold = true })
  vim.api.nvim_set_hl(0, "WinSeparator", { fg = "#2c313c", bg = "NONE" })
  vim.api.nvim_set_hl(0, "VertSplit", { fg = "#2c313c", bg = "NONE" })
  vim.api.nvim_set_hl(0, "Visual", { bg = "#2d3545", fg = "NONE" })
  vim.api.nvim_set_hl(0, "Search", { bg = "#473b22", fg = "NONE" })
  vim.api.nvim_set_hl(0, "IncSearch", { bg = "#61afef", fg = "#181a1f", bold = true })
end

-- =============================================================================
-- CODE BREADCRUMBS BAR (VS Code-style Path & Scope Hierarchy)
-- =============================================================================
local function apply_breadcrumb_highlights()
  local is_light = (vim.o.background == "light")
  local norm_hl = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false })
  local border_hl = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
  local warn_hl = vim.api.nvim_get_hl(0, { name = "WarningMsg", link = false })

  local hex = function(h, fallback)
    return (h and h.fg) and string.format("#%06x", h.fg) or fallback
  end

  local dir_fg = hex(comm_hl, is_light and "#5f6672" or "#5c6370")
  local sep_fg = hex(border_hl, is_light and "#9a948a" or "#3e4451")
  local file_fg = hex(norm_hl, is_light and "#2c313c" or "#abb2bf")
  local sym_fg = hex(fn_hl, is_light and "#2468c8" or "#61afef")
  local mod_fg = hex(warn_hl, is_light and "#b06d09" or "#fab387")

  vim.api.nvim_set_hl(0, "BreadcrumbDir", { fg = dir_fg })
  vim.api.nvim_set_hl(0, "BreadcrumbSep", { fg = sep_fg })
  vim.api.nvim_set_hl(0, "BreadcrumbFile", { fg = file_fg, bold = true })
  vim.api.nvim_set_hl(0, "BreadcrumbModified", { fg = mod_fg, bold = true })
  vim.api.nvim_set_hl(0, "BreadcrumbSymbol", { fg = sym_fg, bold = true })
  vim.api.nvim_set_hl(0, "WinBar", { fg = file_fg, bg = "NONE" })
  vim.api.nvim_set_hl(0, "WinBarNC", { fg = dir_fg, bg = "NONE" })
end
_G.apply_breadcrumb_highlights = apply_breadcrumb_highlights

local breadcrumb_sym_cache = {}
local breadcrumb_path_cache = {}
local _sticky_scope_cache = {}

_G.safe_autocmd({ "BufWipeout", "BufDelete" }, {
  callback = function(ev)
    breadcrumb_sym_cache[ev.buf] = nil
    breadcrumb_path_cache[ev.buf] = nil
    _sticky_scope_cache[ev.buf] = nil
    _fold_expr_cache[ev.buf] = nil
    _fold_edit_state[ev.buf] = nil
  end,
})

local function get_treesitter_enclosing_symbol(buf, row, col)
  local line_count = vim.api.nvim_buf_line_count(buf)
  if line_count > 3000 then return nil end

  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local sc = breadcrumb_sym_cache[buf]
  if sc and sc.tick == tick and sc.row == row then
    return sc.sym
  end

  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    breadcrumb_sym_cache[buf] = { tick = tick, row = row, sym = nil }
    return nil
  end

  local trees = parser:trees()
  local tree = trees and trees[1]
  if not tree and line_count <= 1500 then
    local parsed = parser:parse()
    tree = parsed and parsed[1]
  end
  if not tree then
    breadcrumb_sym_cache[buf] = { tick = tick, row = row, sym = nil }
    return nil
  end

  local sym = nil
  local root = tree:root()
  local node = root:named_descendant_for_range(row, col, row, col)
  while node do
    local t = node:type()
    if t:find("function") or t:find("method") or t:find("class") or t == "arrow_function" then
      local name_node = node:field("name")[1]
      if not name_node then
        for child in node:iter_children() do
          local ct = child:type()
          if ct == "identifier" or ct == "name" or ct == "property_identifier" or ct == "field_identifier" then
            name_node = child
            break
          end
        end
      end
      if name_node then
        local text = vim.treesitter.get_node_text(name_node, buf)
        if text and text ~= "" then
          local icon = (t:find("class") and "󰌗 " or "󰊕 ")
          local suffix = (t:find("class") and "" or "()")
          sym = icon .. text .. suffix
          break
        end
      end
    end
    node = node:parent()
  end

  breadcrumb_sym_cache[buf] = { tick = tick, row = row, sym = sym }
  return sym
end

_G.breadcrumb_click = function(minwid, clicks, button, col)
  local ok_t, t_api = pcall(require, "nvim-tree.api")
  if ok_t and t_api.tree then
    pcall(t_api.tree.find_file, { open = true, focus = false })
  end
end

_G.get_minimal_breadcrumbs = function()
  local win = (vim.g.statusline_winid and vim.g.statusline_winid ~= 0) and vim.g.statusline_winid or vim.api.nvim_get_current_win()
  if not win or not vim.api.nvim_win_is_valid(win) then return "" end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return "" end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  local name = vim.api.nvim_buf_get_name(buf)
  if bt ~= "" or ft == "NvimTree" or name:match("NvimTree") or ft == "minimal_home" or vim.b[buf].is_homescreen or vim.b[buf].is_picker then
    return ""
  end

  if name == "" then return "" end

  local cwd = (_G.safe_getcwd and _G.safe_getcwd()) or vim.fn.getcwd()
  local pc = breadcrumb_path_cache[buf]
  local prefix_str
  if pc and pc.path == name and pc.cwd == cwd then
    prefix_str = pc.prefix_str
  else
    local rel = vim.fn.fnamemodify(name, ":.")
    local parts = {}
    for p in string.gmatch(rel, "[^/]+") do
      table.insert(parts, p)
    end
    if #parts == 0 then return "" end

    local filename = parts[#parts]
    table.remove(parts)

    local dev_ok, dev = pcall(require, "nvim-web-devicons")
    local icon = ""
    local ext = vim.fn.fnamemodify(filename, ":e")
    if dev_ok then
      local ic = dev.get_icon(filename, ext, { default = true })
      if ic then icon = ic end
    end

    local parts_str = ""
    for _, part in ipairs(parts) do
      parts_str = parts_str .. "%#BreadcrumbDir#" .. part .. " %#BreadcrumbSep#❯ "
    end

    prefix_str = " %#BreadcrumbSep# " .. parts_str .. "%#BreadcrumbFile#" .. icon .. " " .. filename
    breadcrumb_path_cache[buf] = { path = name, cwd = cwd, prefix_str = prefix_str }
  end

  local mod_str = vim.bo[buf].modified and " %#BreadcrumbModified#●" or ""
  local res = prefix_str .. mod_str

  local cur_pos = vim.api.nvim_win_get_cursor(win)
  local sym = get_treesitter_enclosing_symbol(buf, cur_pos[1] - 1, cur_pos[2])
  if sym then
    res = res .. " %#BreadcrumbSep#❯ %#BreadcrumbSymbol#" .. sym
  end

  return res
end

_G.get_sticky_scope_chain = function(buf, row, col)
  local line_count = vim.api.nvim_buf_line_count(buf)
  if line_count > 5000 then return {} end
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local sc = _sticky_scope_cache[buf]
  if sc and sc.tick == tick and sc.row == row then
    return sc.chain
  end
  local chain = {}
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    _sticky_scope_cache[buf] = { tick = tick, row = row, chain = chain }
    return chain
  end
  local trees = parser:trees()
  local tree = trees and trees[1]
  if not tree and line_count <= 1500 then
    local parsed = parser:parse()
    tree = parsed and parsed[1]
  end
  if not tree then
    _sticky_scope_cache[buf] = { tick = tick, row = row, chain = chain }
    return chain
  end
  local root = tree:root()
  local node = root:named_descendant_for_range(row, col, row, col)
  local rev = {}
  while node do
    local t = node:type()
    if t:find("function") or t:find("method") or t:find("class") or t == "arrow_function" or t:find("module") then
      local name_node = node:field("name")[1]
      if not name_node then
        for child in node:iter_children() do
          local ct = child:type()
          if ct == "identifier" or ct == "name" or ct == "property_identifier" or ct == "field_identifier" then
            name_node = child
            break
          end
        end
      end
      if name_node then
        local text = vim.treesitter.get_node_text(name_node, buf)
        if text and text ~= "" then
          local icon = (t:find("class") and "󰌗 " or "󰊕 ")
          local suffix = (t:find("class") and "" or "()")
          rev[#rev + 1] = icon .. text .. suffix
        end
      end
    end
    node = node:parent()
  end
  for i = #rev, 1, -1 do
    chain[#chain + 1] = rev[i]
  end
  _sticky_scope_cache[buf] = { tick = tick, row = row, chain = chain }
  return chain
end

_G.get_sticky_scope_bar = function()
  local win = (vim.g.statusline_winid and vim.g.statusline_winid ~= 0) and vim.g.statusline_winid or vim.api.nvim_get_current_win()
  if not win or not vim.api.nvim_win_is_valid(win) then return "" end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return "" end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[buf].is_homescreen or vim.b[buf].is_picker then
    return ""
  end
  local cur_pos = vim.api.nvim_win_get_cursor(win)
  local row = cur_pos[1] - 1
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local sc = _sticky_scope_cache[buf]
  if sc and sc.tick == tick and sc.row == row and sc.bar ~= nil then
    return sc.bar
  end
  local chain = _G.get_sticky_scope_chain(buf, row, cur_pos[2])
  local bar = (chain and #chain > 0)
    and ("  %#BreadcrumbSep#│ %#BreadcrumbSymbol#" .. table.concat(chain, " %#BreadcrumbSep#❯ %#BreadcrumbSymbol#"))
    or ""
  if _sticky_scope_cache[buf] then
    _sticky_scope_cache[buf].bar = bar
  end
  return bar
end

vim.o.winbar = ""

local function set_winbar_if_changed(win, val)
  local ok, cur = pcall(function() return vim.wo[win].winbar end)
  if ok and cur ~= val then
    pcall(function() vim.wo[win].winbar = val end)
  end
end

local function update_window_winbar(win)
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  local name = vim.api.nvim_buf_get_name(buf)

  -- Leave terminal drawer winbar managed by minimal_terminal.lua
  local term_win = _G.get_term_win and _G.get_term_win()
  if bt == "terminal" or (term_win and win == term_win) then
    return
  end

  if ft == "NvimTree" or name:match("NvimTree") or vim.wo[win].diff then
    set_winbar_if_changed(win, "")
  elseif bt == "" and ft ~= "minimal_home" and not vim.b[buf].is_homescreen and not vim.b[buf].is_picker then
    set_winbar_if_changed(win, "")
  else
    set_winbar_if_changed(win, "")
  end
end

_G.update_window_winbar = update_window_winbar

-- Ensure sidebar (NvimTree) and homescreen windows never have a winbar header
_G.safe_autocmd({ "BufWinEnter", "BufEnter", "FileType" }, {
  callback = function(args)
    local win = vim.fn.bufwinid(args.buf)
    if win and win ~= -1 and vim.api.nvim_win_is_valid(win) then
      update_window_winbar(win)
    end
  end,
})

local function apply_statusline_capsule_highlights()
  local is_light = (vim.o.background == "light")
  local sl_hl = vim.api.nvim_get_hl(0, { name = "StatusLine", link = false })
  local fg_bar = (sl_hl and sl_hl.fg) and string.format("#%06x", sl_hl.fg) or (is_light and "#2c313c" or "#abb2bf")
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local muted_fg = (comm_hl and comm_hl.fg) and string.format("#%06x", comm_hl.fg) or (is_light and "#5f6672" or "#5c6370")

  -- Keep statusline/split-separator background transparent so slim ─ dividers never have a gray band behind them
  vim.api.nvim_set_hl(0, "StatusLine", { bg = "NONE", fg = fg_bar })
  vim.api.nvim_set_hl(0, "StatusLineNC", { bg = "NONE", fg = muted_fg })
  vim.api.nvim_set_hl(0, "StatusLineTerm", { bg = "NONE", fg = fg_bar })
  vim.api.nvim_set_hl(0, "StatusLineTermNC", { bg = "NONE", fg = muted_fg })
  vim.api.nvim_set_hl(0, "StatusLineSep", { fg = muted_fg, bg = "NONE" })
  vim.api.nvim_set_hl(0, "StatusLineAccent", { fg = fg_bar, bg = "NONE", bold = true })
  vim.api.nvim_set_hl(0, "StatusLineMuted", { fg = muted_fg, bg = "NONE" })
  vim.api.nvim_set_hl(0, "StatusLineGit", { fg = "#e5c07b", bg = "NONE", bold = true })
  vim.api.nvim_set_hl(0, "StatusLineModified", { fg = "#fab387", bg = "NONE", bold = true })

  -- Breadcrumbs
  apply_breadcrumb_highlights()
end

_G.apply_statusline_capsule_highlights = apply_statusline_capsule_highlights
apply_statusline_capsule_highlights()

if _G.apply_menu_theme_highlights then _G.apply_menu_theme_highlights() end

_G.style_minimal_float_win = function(win, opts)
  if not win or not vim.api.nvim_win_is_valid(win) then return end
  opts = opts or {}
  local wb = (opts.winblend ~= nil) and opts.winblend or 6
  pcall(function() vim.wo[win].winblend = wb end)
end

-- Neovide cursor & scroll motion: prioritize the silkiest GPU-interpolated
-- flowing cursor and viewport glide while keeping input snappy and zero-stutter.
_G.apply_neovide_instant_settings = function()
  if not vim.g.neovide then return end
  local p = _G.minimal_prefs or {}
  local cursor_smooth = p.cursorSmoothness or "flowing"

  local op = math.max(0.3, math.min(1.0, tonumber(p.neovideOpacity) or 1.0))
  if not is_win or op < 0.999 then
    vim.g.neovide_opacity = op
  end
  vim.g.neovide_window_blurred = (op < 0.999)
  vim.g.neovide_floating_blur_amount_x = 0.0
  vim.g.neovide_floating_blur_amount_y = 0.0
  vim.g.neovide_floating_shadow = false
  vim.g.neovide_floating_z_height = 10
  vim.g.neovide_light_angle_degrees = 45
  vim.g.neovide_light_radius = 5

  -- Reduced motion / instant mode: disable all cursor animation and VFX
  if cursor_smooth == "instant" then
    vim.g.neovide_cursor_animation_length = 0
    vim.g.neovide_cursor_short_animation_length = 0
    vim.g.neovide_cursor_trail_size = 0
    vim.g.neovide_cursor_vfx_mode = ""
    vim.g.neovide_cursor_animate_in_insert_mode = false
    vim.g.neovide_cursor_animate_command_line = false
    vim.g.neovide_position_animation_length = 0
    vim.g.neovide_hide_mouse_when_typing = false
  else
    -- Snappy, low-latency GPU-interpolated cursor glide without rubber-band typing lag.
    local c_subtle = (cursor_smooth == "subtle")
    vim.g.neovide_cursor_animation_length = c_subtle and 0.075 or 0.13
    vim.g.neovide_cursor_short_animation_length = c_subtle and 0.02 or 0.04
    -- Trail size stretches the cursor into a flowing tail on fast moves
    -- (longer/faster move = longer tail). GPU-composited by Neovide;
    -- no measurable CPU/input cost at these values.
    vim.g.neovide_cursor_trail_size = (p.cursorTrail == false) and 0 or (c_subtle and 0.35 or 0.85)
    vim.g.neovide_cursor_animate_in_insert_mode = true
    vim.g.neovide_cursor_animate_command_line = true
    vim.g.neovide_cursor_vfx_mode = (p.cursorTrail == false) and "" or (p.cursorVfxMode or "")
    vim.g.neovide_cursor_antialiasing = true
    vim.g.neovide_cursor_smooth_blink = true

    -- Viewport position animation (scroll glide)
    vim.g.neovide_position_animation_length = is_win and 0 or (c_subtle and 0.04 or 0.06)
    vim.g.neovide_hide_mouse_when_typing = false
  end

  -- Scroll animation is input decoupling, not cosmetic motion: with length 0
  -- every wheel tick forces a full nvim redraw before the next tick is even
  -- read, so touchpad floods queue up hundreds of ms behind (heavy, laggy
  -- scrolling). Keep a short glide at every strength; only Reduced Motion /
  -- Smooth Motion off may zero it. far_lines huge at instant so flings
  -- always take the animated (decoupled) path instead of far-jump redraws.
  if p.reducedMotion == true or p.smoothMotion == false then
    vim.g.neovide_scroll_animation_length = 0
    vim.g.neovide_scroll_animation_far_lines = 0
  elseif strength == "instant" then
    vim.g.neovide_scroll_animation_length = 0.045
    vim.g.neovide_scroll_animation_far_lines = 100000
  elseif strength == "subtle" then
    vim.g.neovide_scroll_animation_length = 0.055
    vim.g.neovide_scroll_animation_far_lines = 30
  else
    vim.g.neovide_scroll_animation_length = 0.085
    vim.g.neovide_scroll_animation_far_lines = is_win and 30 or 120
  end
end

if vim.g.neovide then
  _G.apply_neovide_instant_settings()
  vim.g.neovide_padding_top = 8
  vim.g.neovide_padding_bottom = 2
  vim.g.neovide_padding_left = 10
  vim.g.neovide_padding_right = 10

  -- Remember window position
  vim.g.neovide_remember_window_size = true

  -- Windows: keep the GUI responsive. Long cursor/position animations and
  -- blur/transparency are markedly more expensive on Win32/D3D than on Wayland.
  if is_win then
    vim.g.neovide_cursor_animation_length = math.min(tonumber(vim.g.neovide_cursor_animation_length) or 0.12, 0.12)
    vim.g.neovide_scroll_animation_far_lines = math.min(tonumber(vim.g.neovide_scroll_animation_far_lines) or 30, 30)
  end
end

pcall(_G.apply_minimal_prefs)

local _norm_dir_cache = {}
_G.normalize_dir_path = function(dir)
  if not dir or dir == "" then return "" end
  local cached = _norm_dir_cache[dir]
  if cached then return cached end
  local full = (not is_win and dir:match("^[A-Za-z]:[/\\]")) and dir or vim.fn.fnamemodify(dir, ":p")
  full = full:gsub("\\", "/")
  if full == "/" then
    _norm_dir_cache[dir] = "/"
    return "/"
  end
  if full:match("^[A-Za-z]:/?$") then
    local out = full:sub(1, 2):upper() .. "/"
    _norm_dir_cache[dir] = out
    return out
  end
  local out = (full:gsub("/+$", ""))
  if #_norm_dir_cache > 256 then _norm_dir_cache = {} end
  _norm_dir_cache[dir] = out
  return out
end

_G.get_valid_cwd = function()
  local uv = vim.uv or vim.loop
  local ok_uv, uv_cwd = pcall(uv.cwd)
  if ok_uv and type(uv_cwd) == "string" and uv_cwd ~= "" then
    -- Fast path: cwd unchanged since last validation -> no fs_stat syscall.
    -- (Safe_getcwd is called on every winbar/statusline redraw.)
    if _G._minimal_cwd_raw == uv_cwd and _G._minimal_cwd_norm then
      return _G._minimal_cwd_norm
    end
    local st = uv.fs_stat(uv_cwd)
    if st and st.type == "directory" then
      local norm = _G.normalize_dir_path(uv_cwd)
      _G._minimal_cwd_raw = uv_cwd
      _G._minimal_cwd_norm = norm
      return norm
    end
    _G._minimal_cwd_raw = nil
    _G._minimal_cwd_norm = nil
  end
  local cwd = vim.fn.getcwd()
  if type(cwd) == "string" and cwd ~= "" then
    local st = uv.fs_stat(cwd)
    if st and st.type == "directory" then
      local norm = _G.normalize_dir_path(cwd)
      _G._minimal_cwd_raw = cwd
      _G._minimal_cwd_norm = norm
      return norm
    end
  end
  return nil
end

_G.find_nearest_existing_dir = function(path)
  local home = vim.fn.expand("~")
  local cur = (type(path) == "string" and path ~= "") and _G.normalize_dir_path(path) or ""
  local guard = 0
  while cur ~= "" and guard < 64 do
    guard = guard + 1
    if vim.fn.isdirectory(cur) == 1 then
      return cur
    end
    local parent = _G.normalize_dir_path(vim.fn.fnamemodify(cur, ":h"))
    if parent == "" or parent == cur then break end
    cur = parent
  end
  if vim.fn.isdirectory(home) == 1 then return _G.normalize_dir_path(home) end
  return "/"
end

_G.minimal_last_valid_cwd = _G.get_valid_cwd() or _G.find_nearest_existing_dir(vim.fn.expand("~"))
if not _G.get_valid_cwd() and _G.minimal_last_valid_cwd then
  pcall(vim.cmd.cd, _G.minimal_last_valid_cwd)
end

_G.safe_getcwd = function()
  local cur = _G.get_valid_cwd()
  if cur then
    _G.minimal_last_valid_cwd = cur
    return cur
  end
  return _G.find_nearest_existing_dir(_G.minimal_last_valid_cwd)
end

_G.ensure_valid_cwd = function()
  local cur = _G.get_valid_cwd()
  if cur then
    _G.minimal_last_valid_cwd = cur
    return true, cur, cur
  end
  local missing = _G.minimal_last_valid_cwd or ""
  local fallback = _G.find_nearest_existing_dir(missing)
  pcall(vim.cmd.cd, fallback)
  _G.minimal_last_valid_cwd = fallback
  return false, missing, fallback
end

_G.safe_autocmd("DirChanged", {
  callback = function()
    local cur = _G.get_valid_cwd()
    if cur then
      _G.minimal_last_valid_cwd = cur
      if _G._handled_deleted_workspace and _G._handled_deleted_workspace ~= cur then
        _G._handled_deleted_workspace = nil
      end
    end
  end,
})

-- Normalize any user/external path (quotes, file:// URIs, ~, relative, C:\, UNC)
_G.resolve_input_path = function(raw)
  if not raw or raw == "" then return "" end
  local s = vim.trim(raw)
  if (#s >= 2) and ((s:sub(1, 1) == '"' and s:sub(-1) == '"') or (s:sub(1, 1) == "'" and s:sub(-1) == "'")) then
    s = vim.trim(s:sub(2, -2))
  end
  if s == "" then return "" end
  if s:match("^file://") then
    s = s:gsub("^file://localhost", ""):gsub("^file://", "")
    s = s:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)
    if (is_win or s:match("^/[A-Za-z]:")) and s:match("^/[A-Za-z]:") then
      s = s:sub(2)
    end
  end
  if s:sub(1, 1) == "~" then
    s = vim.fn.expand(s)
  end
  -- On non-Windows hosts, keep synthetic Windows drive strings (C:\...) intact
  if not is_win and s:match("^[A-Za-z]:") then
    local norm = s:gsub("\\", "/")
    if norm:match("^[A-Za-z]:/?$") then return norm:sub(1, 2):upper() .. "/" end
    return (norm:gsub("/+$", ""))
  end
  local unc = (s:match("^\\\\[^\\]+\\[^\\]+") ~= nil) or (s:match("^//[^/]+/[^/]+") ~= nil)
  if unc then
    return (s:gsub("[/\\]+$", ""))
  end
  local abs = vim.fn.fnamemodify(s, ":p")
  if is_win then
    abs = abs:gsub("\\", "/")
    if abs:match("^[A-Za-z]:/?$") then return abs:sub(1, 2):upper() .. "/" end
  elseif abs == "/" then
    return "/"
  end
  return (abs:gsub("/+$", ""))
end

-- Compute the 0-indexed row inside `win` so a 1-line bordered float aligns over the cursor line
_G.win_inline_float_row = function(win)
  if not win or not vim.api.nvim_win_is_valid(win) then return 0 end
  local screen_row_0 = vim.api.nvim_win_call(win, function()
    return math.max(0, vim.fn.winline() - 1)
  end)
  local win_h = vim.api.nvim_win_get_height(win)
  return math.min(math.max(0, win_h - 3), math.max(0, screen_row_0 - 1))
end

-- Resolve active runtime paths cleanly across GUI bundle, system, and Windows installs
local function minimal_paths()
  local mr = vim.env.MINIMAL_ROOT
  local is_bundle = (mr and mr ~= "" and vim.fn.isdirectory(mr .. "/config/lua") == 1)
  local site_dir
  if mr and mr ~= "" and vim.fn.isdirectory(mr .. "/site") == 1 then
    site_dir = mr .. "/site"
  else
    site_dir = is_win and (vim.fn.stdpath("data") .. "/site") or vim.fn.expand("~/.local/share/minimal/site")
  end
  local cfg_dir = is_bundle and (mr .. "/config") or vim.fn.stdpath("config")
  local repo_dir = is_win and (vim.fn.stdpath("data") .. "/repo") or vim.fn.expand("~/.local/share/minimal/repo")
  local assets_dir = (mr and mr ~= "" and vim.fn.isdirectory(mr) == 1) and (mr .. "/assets") or (repo_dir .. "/assets")
  return {
    is_bundle = is_bundle,
    root = mr,
    site_dir = site_dir,
    cfg_dir = cfg_dir,
    repo_dir = repo_dir,
    assets_dir = assets_dir,
    luac_dir = vim.fn.stdpath("cache") .. "/luac",
  }
end

-- In-editor health check (mirrors install.sh --check)
_G.run_minimal_check = function()
  local paths = minimal_paths()
  local start_dir = paths.site_dir .. "/pack/plugins/start"
  local opt_dir = paths.site_dir .. "/pack/plugins/opt"
  local expected = {
    "bufferline.nvim", "nvim-tree.lua", "nvim-web-devicons", "cmp-buffer", "cmp_luasnip",
    "cmp-nvim-lsp", "cmp-nvim-lua", "cmp-path", "color-picker.nvim", "conform.nvim",
    "emmet-vim", "friendly-snippets", "indent-blankline.nvim", "LuaSnip",
    "multiple-cursors.nvim", "nvim-autopairs", "nvim-cmp", "nvim-colorizer.lua",
    "nvim-lspconfig", "nvim-treesitter", "gitsigns.nvim", "rainbow-delimiters.nvim",
    "lazydev.nvim", "nvim-lint", "ts-comments.nvim", "nvim-ts-autotag",
  }
  local missing = {}
  for _, pname in ipairs(expected) do
    if vim.fn.isdirectory(start_dir .. "/" .. pname) == 0 and vim.fn.isdirectory(opt_dir .. "/" .. pname) == 0 then
      table.insert(missing, "plugin: " .. pname)
    end
  end
  local lsps = { "pyright-langserver", "typescript-language-server", "lua-language-server", "gopls", "rust-analyzer", "vscode-json-language-server", "yaml-language-server", "vscode-html-language-server", "vscode-css-language-server" }
  for _, l in ipairs(lsps) do
    if vim.fn.executable(l) == 0 then table.insert(missing, "lsp: " .. l) end
  end
  local fmts = { "prettier", "stylua", "shfmt", "goimports" }
  for _, f in ipairs(fmts) do
    if vim.fn.executable(f) == 0 then table.insert(missing, "formatter: " .. f) end
  end
  if #missing == 0 then
    vim.notify("Minimal Check: all components present", vim.log.levels.INFO)
  else
    vim.notify("Minimal Check: " .. #missing .. " missing:\n" .. table.concat(missing, "\n"), vim.log.levels.WARN)
  end
end
vim.api.nvim_create_user_command("MinimalCheck", function() _G.run_minimal_check() end, {})
vim.api.nvim_create_user_command("MinimalDoctor", function() _G.run_minimal_check() end, {})

-- Ripgrep-backed project grep -> quickfix
_G.run_project_grep = function(q)
  q = q or vim.fn.input("Grep: ")
  if q == "" then return end
  local cmd = { "rg", "--vimgrep", "--smart-case", q }
  vim.fn.setqflist({}, " ")
  vim.fn.jobstart(cmd, {
    stdout_buffered = true,
    on_stdout = function(_, data)
      if not data then return end
      local items = {}
      for _, line in ipairs(data) do
        local f, l, c, text = line:match("^(.+):(%d+):(%d+):(.*)$")
        if f then table.insert(items, { filename = f, lnum = tonumber(l), col = tonumber(c), text = text }) end
      end
      if #items > 0 then vim.fn.setqflist(items, "a") end
    end,
    on_exit = function()
      vim.schedule(function() pcall(vim.cmd, "copen") end)
    end,
  })
end
vim.api.nvim_create_user_command("Grep", function(opts) _G.run_project_grep(opts.args) end, { nargs = "?" })

-- One-click update: pulls main config/assets, updates opt/ plugins, and clears luac cache
_G.run_minimal_update = function()
  if _G._minimal_updating then
    vim.notify("Minimal update already in progress...", vim.log.levels.INFO)
    return
  end
  local paths = minimal_paths()
  if is_win then
    if vim.fn.executable("pwsh") == 0 and vim.fn.executable("powershell") == 0 then
      vim.notify("PowerShell is required for MinimalUpdate on Windows.", vim.log.levels.ERROR)
      return
    end
  else
    for _, req in ipairs({ "curl", "tar" }) do
      if vim.fn.executable(req) == 0 and vim.fn.isdirectory(paths.repo_dir .. "/.git") == 0 then
        vim.notify("MinimalUpdate requires '" .. req .. "' in PATH.", vim.log.levels.ERROR)
        return
      end
    end
  end

  _G._minimal_updating = true
  local update_notif_id = vim.notify("Updating...", vim.log.levels.INFO, { timeout = false, title = "Minimal Update" })

  local env_vars = {
    MINIMAL_IS_BUNDLE = paths.is_bundle and "1" or "0",
    MINIMAL_REPO_DIR = paths.repo_dir,
    MINIMAL_TARGET_CFG = paths.cfg_dir,
    MINIMAL_SITE_DIR = paths.site_dir,
    MINIMAL_ASSETS_DIR = paths.assets_dir,
    MINIMAL_LUAC_DIR = paths.luac_dir,
  }

  local cmd
  if is_win then
    local shell_bin = (vim.fn.executable("pwsh") == 1) and "pwsh" or "powershell"
    local ps_script = [[
$ErrorActionPreference = 'Stop'
$repo = $env:MINIMAL_REPO_DIR
$cfg  = $env:MINIMAL_TARGET_CFG
$site = $env:MINIMAL_SITE_DIR
$luac = $env:MINIMAL_LUAC_DIR
if (-not (Test-Path $cfg)) { New-Item -ItemType Directory -Force -Path $cfg | Out-Null }
if ($env:MINIMAL_IS_BUNDLE -ne '1' -and $repo -and (Test-Path (Join-Path $repo '.git'))) {
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  & git -C $repo fetch --depth 1 origin main --quiet 2>$null
  & git -C $repo reset --hard origin/main --quiet 2>$null
  $ErrorActionPreference = $prev
  Copy-Item -Path (Join-Path $repo 'config\*') -Destination $cfg -Recurse -Force
} else {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $zip = Join-Path $env:TEMP ('minimal-upd-' + [guid]::NewGuid().ToString('N') + '.zip')
  $ex  = Join-Path $env:TEMP ('minimal-upd-' + [guid]::NewGuid().ToString('N'))
  try {
    Invoke-WebRequest -Uri 'https://github.com/utkarshIsAProgrammer/minimal/archive/refs/heads/main.zip' -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $ex -Force
    $src = Get-ChildItem -Path $ex -Directory | Select-Object -First 1
    if (-not $src -or -not (Test-Path (Join-Path $src.FullName 'config\init.lua'))) { throw 'Invalid archive' }
    Copy-Item -Path (Join-Path $src.FullName 'config\*') -Destination $cfg -Recurse -Force
  } finally {
    Remove-Item -Force $zip -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $ex -ErrorAction SilentlyContinue
  }
}
$opt = Join-Path $site 'pack\plugins\opt'
if ((Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path $opt)) {
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  Get-ChildItem -Path $opt -Directory | ForEach-Object {
    if (Test-Path (Join-Path $_.FullName '.git')) {
      & git -C $_.FullName pull --ff-only --quiet 2>$null
    }
  }
  $ErrorActionPreference = $prev
}
if ($luac -and (Test-Path $luac)) { Remove-Item -Recurse -Force $luac -ErrorAction SilentlyContinue }
]]
    cmd = { shell_bin, "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", ps_script }
  else
    local sh_script = [[
set -euo pipefail
mkdir -p "$MINIMAL_TARGET_CFG"
if [ "${MINIMAL_IS_BUNDLE:-0}" != "1" ] && [ -d "$MINIMAL_REPO_DIR/.git" ] && command -v git >/dev/null 2>&1; then
  git -C "$MINIMAL_REPO_DIR" fetch --depth 1 origin main --quiet
  git -C "$MINIMAL_REPO_DIR" reset --hard origin/main --quiet
  cp -rf "$MINIMAL_REPO_DIR/config/." "$MINIMAL_TARGET_CFG/"
  if [ -d "$MINIMAL_REPO_DIR/assets" ] && [ -n "${MINIMAL_ASSETS_DIR:-}" ]; then
    mkdir -p "$MINIMAL_ASSETS_DIR"
    cp -rf "$MINIMAL_REPO_DIR/assets/." "$MINIMAL_ASSETS_DIR/"
  fi
else
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  curl -fsSL "https://github.com/utkarshIsAProgrammer/minimal/archive/refs/heads/main.tar.gz" -o "$TMP/main.tar.gz"
  mkdir -p "$TMP/src"
  tar -xzf "$TMP/main.tar.gz" -C "$TMP/src" --strip-components=1
  [ -f "$TMP/src/config/init.lua" ] || exit 1
  cp -rf "$TMP/src/config/." "$MINIMAL_TARGET_CFG/"
  if [ -d "$TMP/src/assets" ] && [ -n "${MINIMAL_ASSETS_DIR:-}" ]; then
    mkdir -p "$MINIMAL_ASSETS_DIR"
    cp -rf "$TMP/src/assets/." "$MINIMAL_ASSETS_DIR/"
  fi
fi
if command -v git >/dev/null 2>&1 && [ -d "$MINIMAL_SITE_DIR/pack/plugins/opt" ]; then
  for d in "$MINIMAL_SITE_DIR/pack/plugins/opt"/*; do
    [ -d "$d/.git" ] && git -C "$d" pull --ff-only --quiet 2>/dev/null &
  done
  wait
fi
[ -n "${MINIMAL_LUAC_DIR:-}" ] && rm -rf "$MINIMAL_LUAC_DIR"
]]
    cmd = { "bash", "-c", sh_script }
  end

  local err_lines = {}
  vim.fn.jobstart(cmd, {
    env = env_vars,
    stderr_buffered = true,
    on_stderr = function(_, data)
      if data then
        for _, line in ipairs(data) do
          if line ~= "" then table.insert(err_lines, line) end
        end
      end
    end,
    on_exit = function(_, code)
      vim.schedule(function()
        _G._minimal_updating = false
        if code == 0 then
          vim.notify("Restart to apply changes", vim.log.levels.INFO, { timeout = 5000, title = "Minimal Update", replaces = update_notif_id })
        else
          local detail = (#err_lines > 0) and (": " .. table.concat(err_lines, " | ")) or ""
          vim.notify("Update failed (exit " .. code .. ")" .. detail, vim.log.levels.ERROR, { timeout = 5000, title = "Minimal Update", replaces = update_notif_id })
        end
      end)
    end,
  })
end
vim.api.nvim_create_user_command("MinimalUpdate", function() _G.run_minimal_update() end, { desc = "Update Minimal config and plugins from GitHub" })

-- Bookmarks / pinned files
_G.minimal_bookmarks = _G.minimal_bookmarks or {}
local bm_file = vim.fn.stdpath("state") .. "/minimal_bookmarks.json"
local function load_bookmarks()
  local f = io.open(bm_file, "r")
  if not f then return end
  local raw = f:read("*a"); f:close()
  local ok, dec = pcall(vim.fn.json_decode, raw)
  if ok and type(dec) == "table" then _G.minimal_bookmarks = dec end
end
local function save_bookmarks()
  local f = io.open(bm_file, "w")
  if f then f:write(vim.fn.json_encode(_G.minimal_bookmarks)); f:close() end
end
load_bookmarks()
_G.toggle_bookmark = function()
  local path = vim.fn.expand("%:p")
  if path == "" then vim.notify("No file to bookmark", vim.log.levels.INFO); return end
  for i, p in ipairs(_G.minimal_bookmarks) do
    if p == path then table.remove(_G.minimal_bookmarks, i); save_bookmarks(); vim.notify("Bookmark removed", vim.log.levels.INFO); return end
  end
  table.insert(_G.minimal_bookmarks, 1, path)
  if #_G.minimal_bookmarks > 50 then table.remove(_G.minimal_bookmarks) end
  save_bookmarks()
  vim.notify("Bookmarked", vim.log.levels.INFO)
end
_G.open_bookmarks_picker = function()
  if #_G.minimal_bookmarks == 0 then vim.notify("No bookmarks", vim.log.levels.INFO); return end
  vim.ui.select(_G.minimal_bookmarks, { prompt = "Bookmarks" }, function(choice)
    if choice then vim.cmd("edit " .. vim.fn.fnameescape(choice)) end
  end)
end
vim.api.nvim_create_user_command("Bookmark", function() _G.toggle_bookmark() end, {})
vim.api.nvim_create_user_command("Bookmarks", function() _G.open_bookmarks_picker() end, {})

-- Keymap reference UI (read-only list)
_G.show_keymaps = function()
  local lines = { "Minimal Keymaps (read-only)", "" }
  for _, m in ipairs(vim.api.nvim_get_keymap("n")) do
    table.insert(lines, string.format("%-12s %s", m.lhs or "", m.desc or m.rhs or ""))
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].buftype = "nofile"
  local w = vim.api.nvim_open_win(buf, true, { relative = "editor", width = math.min(80, vim.o.columns - 4), height = math.min(30, vim.o.lines - 4), row = 2, col = 2, style = "minimal", border = "rounded" })
  vim.keymap.set("n", "q", function() vim.api.nvim_win_close(w, true) end, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("Keymaps", function() _G.show_keymaps() end, {})

-- Measure cold startup time across GUI bundle, Windows, and system Neovim installs
_G.run_minimal_profile = function()
  local paths = minimal_paths()
  local log = vim.fn.stdpath("cache") .. "/minimal-startup.log"
  pcall(vim.fn.delete, log)

  local nvim_bin = (vim.v.progpath and vim.v.progpath ~= "" and vim.fn.executable(vim.v.progpath) == 1)
    and vim.v.progpath
    or vim.fn.exepath("nvim")
  if (not nvim_bin or nvim_bin == "") and paths.root and paths.root ~= "" then
    local cand = paths.root .. (is_win and "/bin/nvim.exe" or "/bin/nvim")
    if vim.fn.executable(cand) == 1 then nvim_bin = cand end
  end
  if not nvim_bin or nvim_bin == "" then
    vim.notify("Profile failed: nvim executable not found", vim.log.levels.ERROR)
    return
  end

  local cmd = { nvim_bin, "--headless" }
  local init_lua = paths.cfg_dir .. "/init.lua"
  if vim.fn.filereadable(init_lua) == 1 then
    table.insert(cmd, "-u")
    table.insert(cmd, init_lua)
  end
  table.insert(cmd, "--startuptime")
  table.insert(cmd, log)
  table.insert(cmd, "-c")
  table.insert(cmd, "qall!")

  local env = { NVIM_APPNAME = "minimal" }
  if paths.root and paths.root ~= "" then env.MINIMAL_ROOT = paths.root end
  if vim.env.VIMRUNTIME and vim.env.VIMRUNTIME ~= "" then env.VIMRUNTIME = vim.env.VIMRUNTIME end

  vim.fn.jobstart(cmd, {
    env = env,
    on_exit = function(_, code)
      vim.schedule(function()
        local f = io.open(log, "r")
        if not f then
          vim.notify("Profile failed (exit " .. tostring(code) .. ")", vim.log.levels.WARN)
          return
        end
        local total = "?"
        for line in f:lines() do
          if line:match("NVIM STARTED") then total = line:match("(%d+%.%d+)") or total end
        end
        f:close()
        vim.notify("Cold start: " .. total .. " ms (see " .. log .. ")", vim.log.levels.INFO)
      end)
    end,
  })
end
vim.api.nvim_create_user_command("MinimalProfile", function() _G.run_minimal_profile() end, {})

-- Format on paste: format document after a paste when enabled.
local _orig_paste = vim.paste
vim.paste = function(...)
  local ok = _orig_paste(...)
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  if p.formatOnPaste then
    vim.schedule(function()
      vim.schedule(function()
        pcall(_G.format_buffer, { bufnr = vim.api.nvim_get_current_buf(), silent = true, timeout_ms = 1500, skip_auto_imports = true })
      end)
    end)
  end
  return ok
end

-- Restore last cursor position on file reopen.
_G.safe_autocmd("BufReadPost", {
  pattern = "*",
  callback = function(args)
    local b = args.buf
    if not b or not vim.api.nvim_buf_is_valid(b) then return end
    if vim.bo[b].buftype ~= "" then return end
    if vim.b[b].minimal_large_file then return end
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(b) then return end
      local mark = vim.api.nvim_buf_get_mark(b, '"')
      if mark and mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(b) then
        pcall(vim.api.nvim_win_set_cursor, 0, { mark[1], mark[2] })
        if is_safe_for_fold_normal() and vim.fn.foldclosed(mark[1]) == -1 then
          pcall(vim.cmd, "normal! zv")
        end
      end
    end)
  end,
})

-- =============================================================================
-- Lazy Proxies & Event-Driven Subsystem Triggers (Zero Startup Bloat)
-- =============================================================================
local function make_lazy_table(mod_name, global_name)
  -- If the real module already loaded (e.g. themes applied pre-paint),
  -- do not clobber the real global table with a proxy.
  local existing = rawget(_G, global_name)
  if type(existing) == "table" and not existing._is_lazy_proxy then return end
  local proxy
  proxy = setmetatable({}, {
    __index = function(_, k)
      require(mod_name)
      local real = rawget(_G, global_name)
      if type(real) == "table" and real ~= proxy then
        return real[k]
      end
      return nil
    end,
    __newindex = function(_, k, v)
      require(mod_name)
      local real = rawget(_G, global_name)
      if type(real) == "table" and real ~= proxy then
        real[k] = v
      end
    end,
  })
  rawset(proxy, "_is_lazy_proxy", true)
  _G[global_name] = proxy
end

make_lazy_table("minimal_themes", "ThemeEngine")
make_lazy_table("minimal_themes", "FontEngine")
make_lazy_table("minimal_homescreen", "Homescreen")

local function lazy_global(mod_name, gname, mod_key)
  -- Skip if the real function already exists (module loaded pre-paint).
  if type(rawget(_G, gname)) == "function" then return end
  local wrapper
  wrapper = function(...)
    local mod = require(mod_name)
    local real = (mod_key and type(mod) == "table" and mod[mod_key]) or rawget(_G, gname)
    if type(real) == "function" and real ~= wrapper then
      return real(...)
    end
  end
  _G[gname] = wrapper
end

-- Themes & Fonts
lazy_global("minimal_themes", "open_theme_picker")
lazy_global("minimal_panels", "open_font_picker", "open_font_family_picker")

-- Homescreen
lazy_global("minimal_homescreen", "open_homescreen")
lazy_global("minimal_homescreen", "homescreen_new_file")

-- UI Dialogs & Panels
lazy_global("minimal_ui", "minimal_confirm", "confirm")
lazy_global("minimal_panels", "open_problems_panel", "open_problems")
lazy_global("minimal_panels", "open_git_panel", "open_git_panel")
lazy_global("minimal_panels", "open_todo_panel", "open_todo_panel")
lazy_global("minimal_panels", "open_project_search", "open_project_search")
lazy_global("minimal_settings", "open_settings_menu", "open")
lazy_global("minimal_settings", "reset_all_settings", "reset_all")

-- Pickers & Navigation
for _, name in ipairs({
  "open_folder_picker", "open_workspace_folder", "create_new_folder",
  "open_keybindings_panel", "open_quick_fix_spell", "goto_line",
  "relative_jump", "make_searchbar", "bind_searchbar_keys",
}) do
  lazy_global("minimal_pickers", name)
end

-- Terminal & Split Actions
for _, name in ipairs({
  "toggle_terminal", "new_terminal", "term_next", "term_prev",
  "close_terminal_by_index", "kill_active_terminal", "open_file_from_terminal",
  "focus_editor_from_terminal", "terminal_winbar", "handle_alt_left",
  "handle_alt_right", "handle_alt_up", "handle_alt_down",
  "resize_sidebar", "resize_terminal", "persist_terminal_height",
  "get_term_win", "set_term_height", "move_line_up", "move_line_down",
  "copy_line_up", "copy_line_down", "autosave_all_modified",
  "rename_terminal_tab",
}) do
  lazy_global("minimal_terminal", name)
end

-- Chrome / Explorer / Tabs / Session
for _, name in ipairs({
  "ensure_ui_chrome", "toggle_tree",
  "sync_tree_hidden_filter", "wipe_buffer_for_path", "sync_buffers_with_disk",
  "reapply_all_icon_colors", "inline_rename", "save_session", "close_buffer",
  "is_unnamed_unsaved", "tab_next", "tab_prev", "move_tab_left", "move_tab_right",
  "move_tab_to", "apply_rainbow_hls", "toggle_zen_mode", "open_recent_files_picker",
  "notify_lsp_file_deleted", "notify_lsp_watched_file", "sidebar_delete_node",
}) do
  lazy_global("minimal_chrome", name)
end

-- LSP / Treesitter / Completion / Formatter
for _, name in ipairs({
  "format_buffer", "detect_and_apply_indent", "organize_lsp_imports",
  "set_autopairs_enabled", "show_hover_doc", "show_code_actions",
  "rename_symbol", "apply_lsp_code_action",
  "ensure_completion_and_snippets", "ensure_conform", "setup_lsp",
}) do
  lazy_global("minimal_lsp", name)
end

-- Keys & Actions
for _, name in ipairs({
  "save_file", "quit_minimal", "handle_escape", "dismiss_active_popups",
  "multicursor_add_next", "multicursor_select_all",
  "indent_line_or_selection", "toggle_block_comment",
  "delete_line", "move_word_left", "move_word_right",
  "smart_page_up", "smart_page_down", "toggle_sidebar_focus",
}) do
  lazy_global("minimal_keys", name)
end

-- Markdown (lazy-loaded on first Markdown buffer or preview command)
lazy_global("minimal_markdown", "toggle_markdown_preview")
lazy_global("minimal_markdown", "open_markdown_outline")

-- Post-paint runtime boot: fires in both GUI/TUI and --headless cleanly after VimEnter
_G.safe_autocmd("VimEnter", {
  once = true,
  callback = function()
    -- Synchronous: chrome/session layout must settle before first paint,
    -- otherwise the sidebar appearing shifts the editor horizontally.
    require("minimal_runtime").boot_after_paint()
    -- Immediately color TODO/FIXME/HACK etc. in editor (capitalized only, no menu needed)
    vim.schedule(function()
      local todo_pats = {
        { hl = "TodoTodo",   pat = "\\<TODO\\>",   fg = "#61afef", bg = "#1e3a5a" },
        { hl = "TodoFixme",  pat = "\\<FIXME\\>",  fg = "#e06c75", bg = "#3a1e23" },
        { hl = "TodoHack",   pat = "\\<HACK\\>",   fg = "#d19a66", bg = "#3a2c1e" },
        { hl = "TodoXxx",    pat = "\\<XXX\\>",    fg = "#c678dd", bg = "#2e1e3a" },
        { hl = "TodoBug",    pat = "\\<BUG\\>",    fg = "#c678dd", bg = "#3a1e23" },
        { hl = "TodoNote",   pat = "\\<NOTE\\>",   fg = "#56b6c2", bg = "#1e3a3a" },
        { hl = "TodoImportant", pat = "\\<IMPORTANT\\>", fg = "#e5c07b", bg = "#3a321e" },
        { hl = "TodoReadme", pat = "\\<README\\>", fg = "#98c379", bg = "#1e3a2e" },
        { hl = "TodoOptimize", pat = "\\<OPTIMIZE\\>", fg = "#c678dd", bg = "#2e1e3a" },
        { hl = "TodoReview", pat = "\\<REVIEW\\>", fg = "#61afef", bg = "#1e2e3a" },
        { hl = "TodoSecurity", pat = "\\<SECURITY\\>", fg = "#e06c75", bg = "#3a1e23" },
        { hl = "TodoWarn",   pat = "\\<WARN\\>",   fg = "#d19a66", bg = "#3a2c1e" },
      }
      for _, tp in ipairs(todo_pats) do
        pcall(vim.api.nvim_set_hl, 0, tp.hl, { fg = tp.fg, bg = tp.bg, bold = true })
      end
      local _todo_win_ids = {}
      local _todo_win_buf = {}
      local function clear_todo_win(win)
        local ids = _todo_win_ids[win]
        if ids and vim.api.nvim_win_is_valid(win) then
          vim.api.nvim_win_call(win, function()
            for _, id in ipairs(ids) do pcall(vim.matchdelete, id) end
          end)
        end
        _todo_win_ids[win] = nil
        _todo_win_buf[win] = nil
      end
      local function apply_todos_win(win, force)
        if not win or not vim.api.nvim_win_is_valid(win) then return end
        local buf = vim.api.nvim_win_get_buf(win)
        if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then return end
        if not force and _todo_win_ids[win] and _todo_win_buf[win] == buf then return end
        clear_todo_win(win)
        local ids = {}
        vim.api.nvim_win_call(win, function()
          for _, tp in ipairs(todo_pats) do
            local mid = vim.fn.matchadd(tp.hl, tp.pat)
            table.insert(ids, mid)
          end
        end)
        _todo_win_ids[win] = ids
        _todo_win_buf[win] = buf
      end
      local function apply_todos()
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          apply_todos_win(win, true)
        end
      end
      apply_todos()
      -- Re-apply only for the affected window (was: clear+re-add 12 regexes
      -- in every window on every BufEnter/WinEnter).
      _G.safe_autocmd({ "BufEnter", "WinEnter", "BufWinEnter", "WinClosed", "BufReadPost" }, {
        callback = function(ev)
          if ev.event == "WinClosed" and ev.win then
            _todo_win_ids[ev.win] = nil
            _todo_win_buf[ev.win] = nil
            return
          end
          if ev.win and vim.api.nvim_win_is_valid(ev.win) then
            apply_todos_win(ev.win, false)
          elseif ev.buf then
            for _, w in ipairs(vim.fn.win_findbuf(ev.buf)) do
              apply_todos_win(w, false)
            end
          end
        end,
      })
    end)
  end,
})

-- Lazy LSP, Treesitter & Completion initialization on first file/insert
local lsp_bootstrapped = false
local function bootstrap_lsp_once()
  if lsp_bootstrapped then return end
  lsp_bootstrapped = true
  pcall(function()
    require("minimal_lsp").ensure()
  end)
end

_G.safe_autocmd({ "BufReadPre", "BufNewFile", "InsertEnter" }, {
  callback = function(ev)
    if lsp_bootstrapped then return end
    if ev.event == "InsertEnter" then
      local b = ev.buf
      if b and vim.api.nvim_buf_is_valid(b) then
        local ft = vim.bo[b].filetype
        local bt = vim.bo[b].buftype
        if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[b].is_picker then
          return
        end
      end
    end
    -- Defer pre-paint & InsertEnter startup loads so UI paints and enters insert instantly
    if vim.v.vim_did_enter == 0 then
      vim.defer_fn(bootstrap_lsp_once, 25)
    elseif ev.event == "InsertEnter" or is_win then
      vim.schedule(bootstrap_lsp_once)
    else
      bootstrap_lsp_once()
    end
  end,
})

-- Lazy Markdown suite on first Markdown buffer
_G.safe_autocmd("FileType", {
  pattern = "markdown",
  callback = function(args)
    local function attach_md()
      if not args.buf or not vim.api.nvim_buf_is_valid(args.buf) then return end
      pcall(require, "minimal_markdown")
      if _G.setup_markdown_buffer then
        pcall(_G.setup_markdown_buffer, args.buf)
      end
    end
    if vim.v.vim_did_enter == 0 then
      vim.schedule(attach_md)
    else
      attach_md()
    end
  end,
})

-- FILE WATCHER: reload buffers changed on disk (VS Code-like)
-- On Windows, checktime on CursorHold/CursorHoldI is very expensive inside
-- OneDrive/Dropbox folders (each pause re-stats cloud placeholders and can
-- stall for seconds), so Windows only checks on focus/buffer switches.
_G.safe_autocmd(is_win and { "FocusGained", "BufEnter" } or { "FocusGained", "BufEnter", "CursorHold" }, {
  callback = function()
    if vim.fn.getcmdwintype() == "" then
      vim.cmd("checktime")
    end
  end,
})
_G.safe_autocmd("FileChangedShell", {
  callback = function(args)
    local buf = args.buf
    if vim.bo[buf].modified then
      vim.notify("File changed on disk. Use :e! to reload or :w to overwrite.", vim.log.levels.WARN)
    else
      vim.cmd("edit!")
    end
  end,
})

-- Clear stale fold state from windows that showed a closed buffer. Without
-- this, Neovim can keep a previous folded view around in the reused window.
_G.safe_autocmd({ "BufDelete", "BufWipeout" }, {
  callback = function(args)
    local wins = vim.fn.win_findbuf(args.buf)
    if #wins == 0 then return end
    vim.schedule(function()
      for _, win in ipairs(wins) do
        if vim.api.nvim_win_is_valid(win) then
          refresh_folds_preserving_closed(win)
        end
      end
    end)
  end,
})

-- closeEmptyTabs: close windows left showing an empty unnamed buffer after a delete.
_G.safe_autocmd("BufDelete", {
  callback = function(ev)
    local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
    if p.closeEmptyTabs == false then return end
    vim.schedule(function()
      if #vim.api.nvim_list_wins() <= 1 then return end
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(win) then
          local ok, buf = pcall(vim.api.nvim_win_get_buf, win)
          if ok and vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) == "" and not vim.bo[buf].modified then
            local ft = vim.bo[buf].filetype
            if ft ~= "NvimTree" and ft ~= "minimal_home" then
              pcall(vim.api.nvim_win_close, win, true)
            end
          end
        end
      end
    end)
  end,
})
