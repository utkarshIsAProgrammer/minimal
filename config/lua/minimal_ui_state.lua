-- =============================================================================
-- MINIMAL UI STATE MODULE - Focus Mode, Zen Dim, Sidebar Cursor, Vim Mode
-- =============================================================================
local M = {}

local ts_lang_cache = {}

local minimal_prefs = require("minimal_prefs")

-- Lazy require to avoid circular dependency (keys -> lsp -> ui_state -> keys)
local function get_keys()
  return require("minimal_keys")
end

-- Focus Mode: real owner is minimal_chrome (task, Pomodoro, quiet view).
-- Sidebar and terminal stay open. Chrome apply calls prefs -> core ->
-- chrome _G.apply_focus_mode. This shim avoids duplicate state.
M.apply_focus_mode = function(enabled)
  return require("minimal_chrome").apply_focus_mode(enabled)
end

-- Zen Dim: dim inactive windows using exact theme Normal.bg / Normal.fg blends
-- (no hardcoded static dark/light hexes).
M.set_zen_dim_hl = function()
  local is_light = (vim.o.background == "light")
  local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
  local base_bg = norm.bg or (is_light and 0xf6f4ef or 0x16181d)
  local base_fg = norm.fg or (is_light and 0x24292e or 0xc8ccd4)
  local function blend(a, b, t)
    local ar, ag, ab = math.floor(a / 65536) % 256, math.floor(a / 256) % 256, a % 256
    local br, bg, bb = math.floor(b / 65536) % 256, math.floor(b / 256) % 256, b % 256
    return string.format(
      "#%02x%02x%02x",
      math.floor(ar + (br - ar) * t + 0.5),
      math.floor(ag + (bg - ag) * t + 0.5),
      math.floor(ab + (bb - ab) * t + 0.5)
    )
  end
  local fg = blend(base_bg, base_fg, is_light and 0.45 or 0.48)
  local bg = blend(base_bg, is_light and 0x000000 or 0x000000, is_light and 0.04 or 0.14)
  pcall(vim.api.nvim_set_hl, 0, "MinimalZenDimNC", { fg = fg, bg = bg })
end

M.apply_zen_dim = function(enabled)
  if enabled then
    M._zen_dim_enabled = true
    M.set_zen_dim_hl()
    vim.cmd([[
      augroup MinimalZenDim
        autocmd!
        autocmd WinEnter * setlocal winhighlight=Normal:Normal,NormalNC:MinimalZenDimNC
        autocmd WinLeave * setlocal winhighlight=Normal:Normal,NormalNC:MinimalZenDimNC
      augroup END
    ]])
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        local cur_win = vim.api.nvim_get_current_win()
        if w ~= cur_win then
          pcall(vim.api.nvim_win_set_option, w, "winhighlight", "Normal:Normal,NormalNC:MinimalZenDimNC")
        end
      end
    end
  else
    M._zen_dim_enabled = false
    pcall(vim.cmd, "augroup MinimalZenDim | autocmd! | augroup END")
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        pcall(vim.api.nvim_win_set_option, w, "winhighlight", "")
      end
    end
  end
end

-- Sidebar cursor handling
local sidebar_cursor_hidden = false
M.hide_sidebar_cursor = function()
  sidebar_cursor_hidden = true
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].filetype == "NvimTree" then
    if _G.set_picker_cursor then
      _G.set_picker_cursor("SidebarCursorHidden")
    else
      vim.opt.guicursor = "n-v-c-sm-i-ci-ve-r-cr-o-t:hor1-blinkoff0-SidebarCursorHidden"
    end
  end
end

M.restore_sidebar_cursor = function()
  sidebar_cursor_hidden = false
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].filetype == "NvimTree" then
    vim.opt.guicursor = minimal_prefs.get_default_guicursor()
  end
end

-- Vim mode toggle (Alt+;)
local _blocked_ctrl_keys = { "<C-l>", "<C-o>", "<C-r>", "<C-t>", "<C-^>", "<C-@>" }
local function _block_ctrl_keys()
  for _, k in ipairs(_blocked_ctrl_keys) do
    vim.keymap.set({ "i", "n", "v", "s" }, k, "<nop>", { silent = true })
  end
end
local function _unblock_ctrl_keys()
  for _, k in ipairs(_blocked_ctrl_keys) do
    pcall(vim.keymap.del, { "i", "n", "v", "s" }, k)
  end
end

-- Main-bundle semantics: activating vim mode unblocks Ctrl keys, deletes
-- the modeless ":" remap and stopinserts; deactivating re-blocks, restores
-- ":" and enforces modeless buffer mode. The previous backup version was
-- inverted (blocked on activate), never stopinserted (Esc appeared dead),
-- and never synced _G.vim_mode_active which core reads.
M.set_vim_mode = function(active, opts)
  opts = opts or {}
  local p = minimal_prefs.prefs or minimal_prefs.defaults or {}
  if active and not p.modalVimMode then
    vim.notify("Turn on Modal Vim Mode in Settings", vim.log.levels.INFO)
    return
  end
  local cur_mode = vim.fn.mode()
  local target = (active == true)
  local changed = (M._vim_mode_was_active ~= target)
  local mode_changed = (target and cur_mode:match("^i") ~= nil) or (not target and cur_mode == "n")
  M._vim_mode_was_active = target
  _G.vim_mode_active = target
  if target then
    vim.opt.selection = "exclusive"
    pcall(vim.keymap.del, "n", ":")
    _unblock_ctrl_keys()
    pcall(vim.cmd, "stopinsert")
    if changed or (mode_changed and not opts.skip_enforce and not opts.silent) then
      vim.notify("Normal Mode", vim.log.levels.INFO, { timeout = 1500 })
    end
  else
    vim.opt.selection = "exclusive"
    _block_ctrl_keys()
    pcall(vim.keymap.set, "n", ":", function()
      if vim.b.is_homescreen then
        vim.o.cmdheight = 1
        vim.fn.feedkeys(":", "n")
      else
        vim.cmd("startinsert")
      end
    end, {})
    if not opts.skip_enforce and _G.enforce_buffer_mode then
      pcall(_G.enforce_buffer_mode, { force_insert = true })
    end
    if changed or (mode_changed and not opts.skip_enforce and not opts.silent) then
      vim.notify("Insert Mode", vim.log.levels.INFO, { timeout = 1500 })
    end
  end
end

M.vim_mode_activeNow = function()
  return M._vim_mode_was_active == true
end

M.toggle_vim_mode = function()
  local buf = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  local in_editor = buf
    and vim.api.nvim_buf_is_valid(buf)
    and win
    and vim.api.nvim_win_is_valid(win)
    and vim.api.nvim_win_get_config(win).relative == ""
    and vim.bo[buf].buftype == ""
    and vim.bo[buf].filetype ~= "NvimTree"
    and vim.bo[buf].filetype ~= "minimal_home"
    and vim.bo[buf].filetype ~= "color-picker"
    and not vim.b[buf].is_picker
    and not vim.b[buf].is_homescreen
    and not vim.b[buf].is_renaming
  if in_editor then
    local m = vim.fn.mode()
    if m:match("^i") then
      M.set_vim_mode(true)
      return
    elseif m == "n" then
      M.set_vim_mode(false)
      return
    end
  end
  M.set_vim_mode(not M._vim_mode_was_active)
end

-- Entering insert mode (by any route) exits vim mode, main parity.
-- skip_enforce avoids enforce_buffer_mode fighting the fresh InsertEnter.
pcall(vim.api.nvim_create_autocmd, "InsertEnter", {
  pattern = "*",
  callback = function(args)
    local p = minimal_prefs.prefs or minimal_prefs.defaults or {}
    if not p.modalVimMode then
      return
    end
    if not M._vim_mode_was_active then
      return
    end
    if _G.active_menu_close_fn ~= nil or vim.g.minimal_mc_active then
      return
    end
    local buf = args.buf
    local win = vim.api.nvim_get_current_win()
    if not buf or not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_win_is_valid(win) then
      return
    end
    if vim.api.nvim_win_get_config(win).relative ~= "" then
      return
    end
    local bt = vim.bo[buf].buftype
    local ft = vim.bo[buf].filetype
    if
      bt ~= ""
      or ft == "NvimTree"
      or ft == "minimal_home"
      or ft == "color-picker"
      or vim.b[buf].is_picker
      or vim.b[buf].is_homescreen
      or vim.b[buf].is_renaming
    then
      return
    end
    M.set_vim_mode(false, { skip_enforce = true })
  end,
})

-- Active menu tracking
M.active_menu_close_fn = nil
M.register_active_menu = function(close_fn, win)
  local prev = M.active_menu_close_fn
  M.active_menu_close_fn = close_fn
  if win then
    M.active_menu_win = win
  end
  if _G.register_active_menu and _G.register_active_menu ~= M.register_active_menu then
    pcall(_G.register_active_menu, close_fn, win)
    return
  end
  if prev and prev ~= close_fn then
    pcall(prev)
  end
  if win and vim.api.nvim_win_is_valid(win) then
    pcall(vim.api.nvim_set_current_win, win)
    pcall(vim.cmd, "stopinsert")
  end
  if M.set_picker_cursor then
    pcall(M.set_picker_cursor, "MenuCursorHidden")
  end
end

M.clear_active_menu = function(close_fn)
  if M.active_menu_close_fn == close_fn then
    M.active_menu_close_fn = nil
    M.active_menu_win = nil
    M.restore_picker_cursor()
  end
  if _G.clear_active_menu and _G.clear_active_menu ~= M.clear_active_menu then
    pcall(_G.clear_active_menu, close_fn)
  end
end

M.restore_picker_cursor = function()
  if _G.active_menu_close_fn ~= nil or M.active_menu_close_fn ~= nil then
    return
  end
  if _G.restore_picker_cursor then
    pcall(_G.restore_picker_cursor)
    return
  end
  pcall(function()
    local cb = vim.api.nvim_get_current_buf()
    local ft = (cb and vim.api.nvim_buf_is_valid(cb)) and vim.bo[cb].filetype or ""
    if (ft == "minimal_home" or (cb and vim.b[cb].is_homescreen)) and M.set_picker_cursor then
      M.set_picker_cursor("HomescreenCursorHidden")
      return
    end
    local pr = require("minimal_prefs")
    if pr and pr.get_default_guicursor then
      vim.opt.guicursor = pr.get_default_guicursor()
    end
  end)
end

M.set_picker_cursor = function(name)
  -- Real implementation lives in minimal_core (_G.set_picker_cursor, ported from main bundle).
  -- Delegate lazily to avoid circular requires at load time.
  if _G.set_picker_cursor and _G.set_picker_cursor ~= M.set_picker_cursor then
    pcall(_G.set_picker_cursor, name)
  end
end

-- Spotlight dimmer
M.spotlight_dimmer_enabled = false

-- Spell setup per buffer/window (port of main bundle ensure_code_spell).
-- prose_spell_fts lives in minimal_core (_G._prose_spell_fts, array form);
-- code files only get spell when Treesitter is available (comments/@spell).
M.ensure_code_spell = function(buf, win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  if vim.b[buf].is_renaming or vim.b[buf].is_picker or vim.b[buf].is_homescreen or vim.b[buf].minimal_large_file then
    return
  end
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
  local prose = {}
  for _, f in ipairs(_G._prose_spell_fts or {}) do
    prose[f] = true
  end
  local is_prose = prose[ft] == true
  local has_ts = false
  if not is_prose and ft ~= "" then
    local lang = vim.treesitter.language.get_lang(ft) or ft
    local cached = ts_lang_cache[lang]
    if cached == nil then
      local ext = (vim.fn.has("win32") == 1) and "dll" or "so"
      cached = #vim.api.nvim_get_runtime_file("parser/" .. lang .. "." .. ext, false) > 0
      ts_lang_cache[lang] = cached
    end
    has_ts = cached
    vim.b[buf].minimal_spell_checked = cached and "ts" or ""
  end
  local cur_spo = vim.bo[buf].spelloptions or ""
  local parts, has_camel, has_noplain = {}, false, false
  for _, part in ipairs(vim.split(cur_spo, ",", { trimempty = true })) do
    if part == "camel" then
      has_camel = true
    end
    if part == "noplainbuffer" then
      has_noplain = true
    end
    table.insert(parts, part)
  end
  if not has_camel then
    table.insert(parts, "camel")
  end
  if not is_prose and has_ts and not has_noplain then
    table.insert(parts, "noplainbuffer")
  end
  local next_spo = table.concat(parts, ",")
  if cur_spo ~= next_spo then
    vim.bo[buf].spelloptions = next_spo
  end
  local prefs = _G.minimal_prefs or {}
  local want_spell = prefs.spellCheck ~= false
  if vim.b[buf].spell_override ~= nil then
    want_spell = vim.b[buf].spell_override
  end
  if win and vim.api.nvim_win_is_valid(win) then
    local cfg = vim.api.nvim_win_get_config(win)
    if cfg.relative == "" and not vim.wo[win].diff and vim.wo[win].spell ~= want_spell then
      vim.wo[win].spell = want_spell
    end
  end
end

-- Vim-mode buffer enforcement: in modal vim mode every normal buffer must
-- stay unmodifiable except while a multiple-cursor session is active
-- (port of main bundle enforce_buffer_mode essence).
M.apply_spell_windows = function()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) then
      local b = vim.api.nvim_win_get_buf(w)
      if b and vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
        pcall(M.ensure_code_spell, b, w)
      end
    end
  end
end

M.enforce_buffer_mode = function()
  local active = M._vim_mode_was_active or _G.vim_mode_active
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
      if active and not vim.g.minimal_mc_active then
        vim.bo[b].modifiable = false
      else
        vim.bo[b].modifiable = true
      end
    end
  end
end

-- Initialize the modeless (insert) state at load, main parity: remaps ":"
-- to startinsert and blocks stray Ctrl keys. Without this, boot with
-- modalVimMode saved on left ":" opening the command line in modeless use.
M._vim_mode_was_active = false
M.set_vim_mode(false, { skip_enforce = true })

-- Live vim-mode flag read by minimal_keys (get_ui_state().vim_mode_active).
setmetatable(M, {
  __index = function(t, k)
    if k == "vim_mode_active" then
      return t._vim_mode_was_active or false
    end
  end,
})

return M
