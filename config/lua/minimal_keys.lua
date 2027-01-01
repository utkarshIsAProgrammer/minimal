-- =============================================================================
-- MINIMAL CODE EDITOR - EDITING ACTIONS, MULTI-CURSOR & KEYBOARD SAFETY
-- =============================================================================
-- KNOWN LIMITATIONS:
-- 1. RPC keyboard feed artifacts (nvim --remote-expr / --remote-send):
--    - <C-c> via remote-expr returns "Lua: Keyboard interrupt" error
--    - <Esc> and mode reads lag one query behind actual state
--    - WORKAROUND: Avoid <C-c> in automation; poll mode twice or use
--      nvim --server --remote-send '<Esc>' for mode switches
-- 2. Wayland Alt+Click multicursor:
--    - True OS-level Alt+Click requires ydotool/wtype/pynvim (not available)
--    - X11 XTest works on test instance (DISPLAY=:1) but not main Wayland session
--    - WORKAROUND: Use <C-Alt-Down/Up> or <C-S-l> for multicursor on Wayland
-- =============================================================================
local M = {}
-- Forward declarations: functions defined later in this file are called from
-- code textually above them (multicursor visual paste, mc pre/post hooks).
-- Without these, Lua compiles those references as GLOBAL accesses that are
-- nil at runtime ("attempt to call global 'safe_startinsert'" etc.).
local safe_startinsert
local start_mc_watchdog
local stop_mc_watchdog

if _G._minimal_keys_loaded and type(_G._minimal_keys_module) == "table" then
  return _G._minimal_keys_module
end
_G._minimal_keys_loaded = true
_G._minimal_keys_module = M

local core_utils = require("minimal_core_utils")
local packadd_safe = core_utils.packadd_safe
local find_editor_win = core_utils.find_editor_win
local get_listed_editor_bufs = core_utils.get_listed_editor_bufs
local is_editable_buffer = core_utils.is_editable_buffer
local safe_autocmd = core_utils.safe_autocmd

-- Lazy requires to avoid circular dependencies
local function get_chrome()
  return require("minimal_chrome")
end
local function get_lsp()
  return require("minimal_lsp")
end
local function get_pickers()
  return require("minimal_pickers")
end
local function get_themes()
  return require("minimal_themes")
end
local function get_prefs()
  return require("minimal_prefs")
end
local function get_folding()
  return require("minimal_folding")
end
local function get_diagnostics()
  return require("minimal_diagnostics")
end
local function get_homescreen()
  return require("minimal_homescreen")
end
local function get_ui_state()
  return require("minimal_ui_state")
end
local function get_panels()
  return require("minimal_panels")
end
local function get_markdown()
  return require("minimal_markdown")
end
local function get_terminal()
  return require("minimal_terminal")
end
_G.get_terminal = get_terminal

-- 13. Word Navigation & Deletion Helpers
-- All column math uses 0-indexed columns (nvim_win_set_cursor convention):
--   col = 0  -> cursor before first char
--   col = N  -> cursor after Nth char (0-indexed), before char at index N

-- Byte-class tables: word-motion loops classify with string.byte instead of
-- allocating 1-char substrings + running :match() per character.
local _b_space = { [9] = true, [10] = true, [11] = true, [12] = true, [13] = true, [32] = true }
local _b_word = { [95] = true }
for _b = 48, 57 do
  _b_word[_b] = true
end
for _b = 65, 90 do
  _b_word[_b] = true
end
for _b = 97, 122 do
  _b_word[_b] = true
end
local function is_space_b(b)
  return b ~= nil and _b_space[b] == true
end
local function is_word_b(b)
  return b ~= nil and _b_word[b] == true
end

-- Move cursor to end of current/next word.
-- Returns 0-indexed column AFTER the last char of the word (exclusive selection end).
local function next_word_col(line, col)
  local len = #line
  local idx = col + 1 -- 1-indexed char at/after cursor

  -- Skip whitespace at/after cursor
  while idx <= len and is_space_b(string.byte(line, idx)) do
    idx = idx + 1
  end
  if idx > len then
    return nil
  end

  if is_word_b(string.byte(line, idx)) then
    -- We're on a word: skip to end of word
    while idx <= len and is_word_b(string.byte(line, idx)) do
      idx = idx + 1
    end
    return idx - 1 -- 0-indexed col after last word char
  else
    -- We're on a symbol: skip the symbol run
    while idx <= len and not is_word_b(string.byte(line, idx)) and not is_space_b(string.byte(line, idx)) do
      idx = idx + 1
    end
    local sym_end = idx
    -- Skip whitespace after symbol
    while idx <= len and is_space_b(string.byte(line, idx)) do
      idx = idx + 1
    end
    if idx > len then
      if sym_end - 1 > col then
        return sym_end - 1
      end
      return nil
    end
    return idx - 1
  end
end

M.delete_word_backward_str = function(str)
  local trimmed = str:gsub("%s+$", "")
  local last_sp = trimmed:match(".*%s()")
  if last_sp then
    return trimmed:sub(1, last_sp - 1)
  else
    return ""
  end
end

-- Move cursor to start of current/previous word.
-- Returns 0-indexed column BEFORE the first char of the word.
local function prev_word_col(line, col)
  if col <= 0 then
    return nil
  end
  local idx = col -- 1-indexed char just before cursor

  -- Skip whitespace backwards
  while idx > 0 and is_space_b(string.byte(line, idx)) do
    idx = idx - 1
  end
  if idx <= 0 then
    return 0
  end

  if is_word_b(string.byte(line, idx)) then
    -- We're on a word: skip to start of word
    while idx > 0 and is_word_b(string.byte(line, idx)) do
      idx = idx - 1
    end
    return idx -- 0-indexed col before first word char
  else
    -- We're on a symbol: skip the symbol run backwards
    while idx > 0 and not is_word_b(string.byte(line, idx)) and not is_space_b(string.byte(line, idx)) do
      idx = idx - 1
    end
    -- Skip whitespace backwards
    while idx > 0 and is_space_b(string.byte(line, idx)) do
      idx = idx - 1
    end
    if idx <= 0 then
      return 0
    end
    -- Skip word chars backwards to find start of previous word
    while idx > 0 and is_word_b(string.byte(line, idx)) do
      idx = idx - 1
    end
    return idx -- 0-indexed col before first word char
  end
end

local function has_nonspace_after(line, col)
  for i = col + 1, #line do
    if not is_space_b(string.byte(line, i)) then
      return true
    end
  end
  return false
end

local function last_nonspace_col(line)
  for i = #line, 1, -1 do
    if not is_space_b(string.byte(line, i)) then
      return i - 1
    end
  end
  return 0
end

M.move_word_right = function()
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1], cursor[2]
  local line = vim.api.nvim_get_current_line()
  local next_col = next_word_col(line, col)
  if next_col then
    vim.api.nvim_win_set_cursor(0, { row, next_col })
  elseif has_nonspace_after(line, col) then
    -- Letters remain on this line: go to the last one instead of the next line.
    vim.api.nvim_win_set_cursor(0, { row, last_nonspace_col(line) })
  else
    local count = vim.api.nvim_buf_line_count(0)
    if row < count then
      vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
    end
  end
end

M.move_word_left = function()
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1], cursor[2]
  local prev_col = prev_word_col(vim.api.nvim_get_current_line(), col)
  if prev_col then
    vim.api.nvim_win_set_cursor(0, { row, prev_col })
  else
    if row > 1 then
      local prev_line = vim.api.nvim_buf_get_lines(0, row - 2, row - 1, false)[1] or ""
      vim.api.nvim_win_set_cursor(0, { row - 1, #prev_line })
    end
  end
end

-- Word-selection motions for visual mode.
-- Works with vim.opt.selection = "exclusive" (default):
--   selection = [anchor, cursor), cursor is exclusive end.
-- select_word_right: cursor moves to end of next word (after last char).
-- select_word_left:  cursor moves to start of prev word (before first char).
M.select_word_right = function()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local idx = col + 1
  while idx <= #line and is_space_b(string.byte(line, idx)) do
    idx = idx + 1
  end
  if idx > #line then
    local count = vim.api.nvim_buf_line_count(0)
    if row < count then
      vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
    end
    return
  end
  if is_word_b(string.byte(line, idx)) then
    while idx <= #line and is_word_b(string.byte(line, idx)) do
      idx = idx + 1
    end
  else
    idx = idx + 1
  end
  vim.api.nvim_win_set_cursor(0, { row, math.min(idx - 1, #line) })
end

M.select_word_left = function()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  if col <= 0 then
    if row > 1 then
      local prev_line = vim.api.nvim_buf_get_lines(0, row - 2, row - 1, false)[1] or ""
      vim.api.nvim_win_set_cursor(0, { row - 1, #prev_line })
    end
    return
  end
  local idx = col -- 1-indexed char just before cursor

  -- Skip whitespace backwards
  while idx > 0 and is_space_b(string.byte(line, idx)) do
    idx = idx - 1
  end
  if idx <= 0 then
    vim.api.nvim_win_set_cursor(0, { row, 0 })
    return
  end

  -- idx is at last non-whitespace char before cursor
  if is_word_b(string.byte(line, idx)) then
    -- Skip word chars backwards to find word start
    while idx > 0 and is_word_b(string.byte(line, idx)) do
      idx = idx - 1
    end
    -- idx is 0-indexed col before first word char
    vim.api.nvim_win_set_cursor(0, { row, idx })
  else
    -- On a symbol: skip symbol run backwards
    while idx > 0 and not is_word_b(string.byte(line, idx)) and not is_space_b(string.byte(line, idx)) do
      idx = idx - 1
    end
    -- Skip whitespace backwards
    while idx > 0 and is_space_b(string.byte(line, idx)) do
      idx = idx - 1
    end
    if idx <= 0 then
      vim.api.nvim_win_set_cursor(0, { row, 0 })
    else
      -- Skip word chars backwards
      while idx > 0 and is_word_b(string.byte(line, idx)) do
        idx = idx - 1
      end
      vim.api.nvim_win_set_cursor(0, { row, idx })
    end
  end
end

local function delete_word_backward()
  if not is_editable_buffer(0) then
    return
  end
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1], cursor[2]
  local line = vim.api.nvim_get_current_line()
  local prev_col = prev_word_col(line, col)
  if prev_col and prev_col < col then
    local new_line = line:sub(1, prev_col) .. line:sub(col + 1)
    pcall(vim.api.nvim_set_current_line, new_line)
    pcall(vim.api.nvim_win_set_cursor, 0, { row, prev_col })
  elseif col <= 0 and row > 1 then
    local prev_line = vim.api.nvim_buf_get_lines(0, row - 2, row - 1, false)[1] or ""
    local new_col = #prev_line
    pcall(vim.api.nvim_buf_set_lines, 0, row - 2, row, false, { prev_line .. line })
    pcall(vim.api.nvim_win_set_cursor, 0, { row - 1, new_col })
  end
end

local function delete_word_forward()
  if not is_editable_buffer(0) then
    return
  end
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1], cursor[2]
  local line = vim.api.nvim_get_current_line()
  local next_col = next_word_col(line, col)
  if next_col and next_col > col then
    local new_line = line:sub(1, col) .. line:sub(next_col + 1)
    pcall(vim.api.nvim_set_current_line, new_line)
  elseif col >= #line and row < vim.api.nvim_buf_line_count(0) then
    local next_line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1] or ""
    pcall(vim.api.nvim_set_current_line, line .. next_line)
    pcall(vim.api.nvim_buf_set_lines, 0, row, row + 1, false, {})
  end
end

-- Multi-cursor word delete: compute one delete range per cursor (main +
-- each virtual), apply bottom-up so positions stay valid, then rebuild
-- virtual cursors at the adjusted deletion starts. Before this fix,
-- <C-BS>/<C-Del> edited only the main cursor line and left the other
-- matching words untouched.
local function mc_word_delete(backward)
  local buf = vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(buf) or not is_editable_buffer(buf) then
    return false
  end
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  if not ok_vc or not vc_mod or vc_mod.get_num_virtual_cursors() == 0 then
    return false
  end

  local positions = {}
  local cur = vim.api.nvim_win_get_cursor(0)
  -- In insert mode the real cursor col is a byte offset (0-indexed);
  -- virtual cursor cols are 1-indexed (plugin convention). Convert.
  positions[#positions + 1] = { lnum = cur[1], col = cur[2] + 1, main = true }
  vc_mod.visit_all_ignore_lock(function(vc)
    if vc.editable ~= false then
      positions[#positions + 1] = { lnum = vc.lnum, col = vc.col }
    end
  end)
  if #positions <= 1 then
    return false
  end

  -- Build one range per cursor from the ORIGINAL text.
  local edits = {}
  for _, pos in ipairs(positions) do
    local lnum, col1 = pos.lnum, pos.col
    local line = vim.api.nvim_buf_get_lines(buf, lnum - 1, lnum, false)[1] or ""
    local col0 = col1 - 1
    if backward then
      if col0 <= 0 then
        if lnum > 1 then
          edits[#edits + 1] = {
            sl = lnum - 1,
            sc = #(vim.api.nvim_buf_get_lines(buf, lnum - 2, lnum - 1, false)[1] or ""),
            el = lnum,
            ec = 0,
            main = pos.main,
          }
        end
      else
        local pc = prev_word_col(line, col0)
        if pc and pc < col0 then
          edits[#edits + 1] = { sl = lnum, sc = pc, el = lnum, ec = col0, main = pos.main }
        end
      end
    else
      local nc = next_word_col(line, col0)
      if nc and nc > col0 then
        edits[#edits + 1] = { sl = lnum, sc = col0, el = lnum, ec = nc, main = pos.main }
      elseif col0 >= #line and lnum < vim.api.nvim_buf_line_count(buf) then
        edits[#edits + 1] = { sl = lnum, sc = col0, el = lnum + 1, ec = 0, main = pos.main }
      end
    end
  end
  if #edits == 0 then
    return true
  end -- mc active, nothing to delete here

  table.sort(edits, function(a, b)
    if a.sl ~= b.sl then
      return a.sl > b.sl
    end
    return a.sc > b.sc
  end)
  -- Drop overlapping ranges (keep the first in sorted order).
  local kept = {}
  for _, e in ipairs(edits) do
    local overlap = false
    for _, k in ipairs(kept) do
      local k_before = (k.sl < e.el) or (k.sl == e.el and k.sc <= e.ec)
      local e_before = (e.sl < k.el) or (e.sl == k.el and e.sc <= k.ec)
      if k_before and e_before and not (k.sl == e.el and k.sc == e.ec) and not (e.sl == k.el and e.sc == k.ec) then
        overlap = true
        break
      end
    end
    if not overlap then
      kept[#kept + 1] = e
    end
  end

  -- Capture cursor targets before editing (adjusted below for positions
  -- after each edit). Backward: target = range start. Forward: same.
  -- Apply bottom-up; only track the col shift on the same line for edits
  -- applied after (i.e. above/left of) a later point.
  local targets = {}
  for _, e in ipairs(kept) do
    targets[#targets + 1] = { lnum = e.sl, col = e.sc + 1, main = e.main }
  end
  -- Adjust each target for edits strictly before it (line merges shift lnum).
  local function adjust_simple(lnum, col1, edits_)
    local l, c = lnum, col1
    for _, e in ipairs(edits_) do
      if e.el < l then
        l = l - (e.el - e.sl)
      elseif e.sl == e.el and e.el == l then
        if e.sc < c - 1 then
          c = c - (e.ec - e.sc)
        end
      elseif e.sl < e.el and e.el == l then
        -- deletion merged lines into l: point moves to merged line start area
        l = l - (e.el - e.sl)
        if e.ec < c - 1 then
          c = c - e.ec
        else
          c = 1
        end
      end
    end
    return l, math.max(1, c)
  end
  for _, t in ipairs(targets) do
    t.lnum, t.col = adjust_simple(t.lnum, t.col, kept)
  end

  -- Exit visual/select so each virtual range is a point again (matches
  -- word-delete semantics in insert). mc stays active.
  pcall(vim.cmd, "normal! \27")

  for _, e in ipairs(kept) do
    local ok = pcall(vim.api.nvim_buf_set_text, buf, e.sl - 1, e.sc, e.el - 1, e.ec, {})
    if not ok then
      return false
    end
  end

  -- Rebuild virtual cursors at adjusted targets (main stays real cursor).
  pcall(function()
    require("multiple-cursors.extmarks").clear()
  end)
  pcall(vc_mod.clear)
  local main_t = nil
  for _, t in ipairs(targets) do
    local line_len = #(vim.api.nvim_buf_get_lines(buf, t.lnum - 1, t.lnum, false)[1] or "")
    local col1 = math.max(1, math.min(t.col, line_len + 1))
    if t.main then
      main_t = { t.lnum, col1 - 1 }
    else
      pcall(vc_mod.add, t.lnum, col1, col1, true)
    end
  end
  if main_t then
    pcall(vim.api.nvim_win_set_cursor, 0, main_t)
  end
  if vim.fn.mode() ~= "i" and vim.fn.mode() ~= "s" then
    pcall(vim.cmd, "startinsert")
  end
  return true
end

local function delete_word_backward_mc()
  if vim.g.minimal_mc_active and mc_word_delete(true) then
    return
  end
  delete_word_backward()
end

local function delete_word_forward_mc()
  if vim.g.minimal_mc_active and mc_word_delete(false) then
    return
  end
  delete_word_forward()
end
M._mc_word_delete = mc_word_delete

-- Line Deletion (Shift+Delete & Ctrl+Shift+K like VS Code / Notepad)
M.delete_line = function()
  if not is_editable_buffer(0) then
    return
  end
  local mode = vim.api.nvim_get_mode().mode
  if mode:match("^[vVsS\x16]") then
    if mode:match("^[sS]") then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('"_d', true, false, true), "n", false)
  else
    local cur = vim.api.nvim_win_get_cursor(0)
    local row = cur[1]
    local total = vim.api.nvim_buf_line_count(0)
    if total <= 1 then
      pcall(vim.api.nvim_buf_set_lines, 0, 0, -1, false, { "" })
      pcall(vim.api.nvim_win_set_cursor, 0, { 1, 0 })
    else
      pcall(vim.api.nvim_buf_set_lines, 0, row - 1, row, false, {})
      local new_row = math.min(row, total - 1)
      local new_line = vim.api.nvim_buf_get_lines(0, new_row - 1, new_row, false)[1] or ""
      pcall(vim.api.nvim_win_set_cursor, 0, { new_row, math.min(cur[2], #new_line) })
    end
  end
  pcall(vim.cmd, "startinsert")
end

-- Smart VS Code-Style PageDown and PageUp Navigation
M.smart_page_down = function()
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local line_count = vim.api.nvim_buf_line_count(buf)
  local win_height = vim.api.nvim_win_get_height(win)
  local cur = vim.api.nvim_win_get_cursor(win)
  local row, col = cur[1], cur[2]

  if line_count <= win_height then
    -- File completely fits on screen: move cursor to end of last line without scrolling content off
    local last_line = vim.api.nvim_buf_get_lines(buf, line_count - 1, line_count, false)[1] or ""
    vim.api.nvim_win_set_cursor(win, { line_count, #last_line })
    pcall(vim.fn.winrestview, { topline = 1 })
  else
    local target_row = math.min(line_count, row + win_height - 2)
    if target_row == line_count then
      local last_line = vim.api.nvim_buf_get_lines(buf, line_count - 1, line_count, false)[1] or ""
      vim.api.nvim_win_set_cursor(win, { line_count, #last_line })
      pcall(vim.cmd, "normal! zb")
    else
      local line_text = vim.api.nvim_buf_get_lines(buf, target_row - 1, target_row, false)[1] or ""
      vim.api.nvim_win_set_cursor(win, { target_row, math.min(col, #line_text) })
      local view = vim.fn.winsaveview()
      local new_top = math.min(line_count - win_height + 1, view.topline + win_height - 2)
      if new_top > 0 then
        view.topline = new_top
      end
      pcall(vim.fn.winrestview, view)
    end
  end
  local cur_m = vim.fn.mode()
  if
    cur_m ~= "i"
    and not get_ui_state().vim_mode_active
    and not cur_m:match("^[vV\22]")
    and is_editable_buffer(buf)
  then
    pcall(vim.cmd, "startinsert")
  end
end

M.smart_page_up = function()
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local line_count = vim.api.nvim_buf_line_count(buf)
  local win_height = vim.api.nvim_win_get_height(win)
  local cur = vim.api.nvim_win_get_cursor(win)
  local row, col = cur[1], cur[2]

  if line_count <= win_height then
    -- File completely fits on screen: move cursor to start of first line without scrolling content off
    vim.api.nvim_win_set_cursor(win, { 1, 0 })
    pcall(vim.fn.winrestview, { topline = 1 })
  else
    local target_row = math.max(1, row - (win_height - 2))
    if target_row == 1 then
      vim.api.nvim_win_set_cursor(win, { 1, 0 })
      pcall(vim.fn.winrestview, { topline = 1 })
    else
      local line_text = vim.api.nvim_buf_get_lines(buf, target_row - 1, target_row, false)[1] or ""
      vim.api.nvim_win_set_cursor(win, { target_row, math.min(col, #line_text) })
      local view = vim.fn.winsaveview()
      local new_top = math.max(1, view.topline - (win_height - 2))
      view.topline = new_top
      pcall(vim.fn.winrestview, view)
    end
  end
  local cur_m = vim.fn.mode()
  if
    cur_m ~= "i"
    and not get_ui_state().vim_mode_active
    and not cur_m:match("^[vV\22]")
    and is_editable_buffer(buf)
  then
    pcall(vim.cmd, "startinsert")
  end
end

-- =============================================================================
-- MULTI-CURSOR & MULTI-EDIT ENGINE (VS Code-style Multi-Select & Multiedit)
-- =============================================================================
local mc_configured = false
local function set_autopairs_enabled(enabled)
  local ok_ap, ap = pcall(require, "nvim-autopairs")
  local want = enabled and not (get_prefs().prefs and get_prefs().prefs.autoClosingBrackets == false)
  if ok_ap and ap then
    if want and ap.enable then
      pcall(ap.enable)
    elseif not want and ap.disable then
      pcall(ap.disable)
    end
  end
end
M.set_autopairs_enabled = set_autopairs_enabled

-- Fallback simple auto-pairs (used only if nvim-autopairs is missing)
local function _fallback_autopairs_setup()
  local ok = pcall(require, "nvim-autopairs")
  if ok then
    return
  end
  if get_prefs().prefs and get_prefs().prefs.autoClosingBrackets == false then
    return
  end
  if get_prefs().prefs and get_prefs().prefs.autoPairsFallback == false then
    return
  end
  local pair_map = { ["("] = ")", ["["] = "]", ["{"] = "}", ['"'] = '"', ["'"] = "'" }
  for open_ch, close_ch in pairs(pair_map) do
    vim.keymap.set("i", open_ch, function()
      local col = vim.api.nvim_win_get_cursor(0)[2]
      local line = vim.api.nvim_get_current_line()
      local nextch = line:sub(col + 1, col + 1)
      if nextch == close_ch then
        return open_ch
      end
      return open_ch .. close_ch .. "<Left>"
    end, { expr = true, replace_keycodes = true, desc = "Auto pair (fallback)" })
  end
  vim.keymap.set("i", "<BS>", function()
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local line = vim.api.nvim_get_current_line()
    local prev = line:sub(col, col)
    local nxt = line:sub(col + 1, col + 1)
    for o, c in pairs(pair_map) do
      if prev == o and nxt == c then
        return "<Del><BS>"
      end
    end
    return "<BS>"
  end, { expr = true, replace_keycodes = true, desc = "Delete pair (fallback)" })
  -- Enter between pairs expands with indentation (VS Code style)
  vim.keymap.set("i", "<CR>", function()
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local line = vim.api.nvim_get_current_line()
    local prev = line:sub(col, col)
    local nxt = line:sub(col + 1, col + 1)
    for o, c in pairs(pair_map) do
      if prev == o and nxt == c then
        local indent = line:match("^%s*") or ""
        return "<CR>" .. indent .. "  <CR>" .. indent .. "<Up><End>"
      end
    end
    return "<CR>"
  end, { expr = true, replace_keycodes = true, desc = "Expand pair on Enter (fallback)" })
end
M._minimal_fallback_autopairs_setup = _fallback_autopairs_setup
M._fallback_autopairs_setup = _fallback_autopairs_setup

local function mc_visual_replace_char(ch)
  if M._mc_delete_ranges_rebuild and M._mc_delete_ranges_rebuild() then
    -- Chained schedules: enter insert (mode-checked), then type the char
    -- on the next turn so it lands in insert at every cursor instead of
    -- being consumed as a Normal-mode command behind the plugin's fed i.
    vim.schedule(function()
      if vim.g.minimal_mc_active and vim.fn.mode() == "n" then
        vim.api.nvim_input("i")
      end
      vim.schedule(function()
        vim.api.nvim_input(ch)
      end)
    end)
    return
  end
  local ok_del, del_mod = pcall(require, "multiple-cursors.visual_mode.delete_yank_change_put")
  if ok_del and del_mod.c then
    del_mod.c()
    vim.schedule(function()
      vim.api.nvim_input(ch)
    end)
  end
end

local function mc_visual_paste()
  local clip = vim.fn.getreg("+") or ""
  local lines = vim.split(clip, "\n", { plain = true })
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  local ok_common, common = pcall(require, "multiple-cursors.common")
  if not (ok_vc and ok_common) then
    return
  end

  local _, _, lnum2, col2 = common.get_normalised_visual_area()
  local end_at_eol = (col2 >= common.get_length_of_line(lnum2))

  local orig_ve = vim.wo.ve
  vim.wo.ve = "onemore"
  vc_mod.visual_mode(function()
    common.normal_bang("_", 0, "d", nil)
    if #lines > 0 then
      vim.api.nvim_put(lines, "c", false, true)
    end
  end)
  vim.wo.ve = orig_ve

  local del_seq = vim.api.nvim_replace_termcodes('"_d', true, false, true)
  vim.api.nvim_feedkeys(del_seq, "nx", false)
  if end_at_eol then
    safe_startinsert(0, true)
  else
    safe_startinsert(0)
  end
  if clip ~= "" then
    local paste_keys = vim.api.nvim_replace_termcodes("<C-r><C-o>+", true, false, true)
    vim.api.nvim_feedkeys(paste_keys, "ni", false)
  end
end

local function mc_set_fast_ui(active, buf)
  if active then
    if package.loaded["cmp"] then
      local ok_c, cmp_mod = pcall(require, "cmp")
      if ok_c and cmp_mod.visible and cmp_mod.visible() then
        pcall(cmp_mod.abort)
      end
    end
    -- Collapse heavy multiline virtual_lines & pause inlay hints while moving multiple cursors
    -- so arrow navigation and multi-cursor extmark updates never lag or jump line heights.
    local p = get_prefs().prefs or get_prefs().defaults or {}
    if
      p.inline_diagnostics ~= false
      and (
        p.inlineDiagnosticStyle == "current_line"
        or not p.inlineDiagnosticStyle
      )
    then
      pcall(vim.diagnostic.config, {
        virtual_lines = false,
        virtual_text = { prefix = " · ", spacing = 3, current_line = true },
      })
    end
    if p.inlayHints == true and vim.lsp and vim.lsp.inlay_hint then
      pcall(vim.lsp.inlay_hint.enable, false)
    end
  else
    if vim.g.neovide and _G.apply_neovide_instant_settings then
      pcall(_G.apply_neovide_instant_settings)
    end
    if get_diagnostics().apply_config then
      pcall(get_diagnostics().apply_config)
    end
    local p = get_prefs().prefs or get_prefs().defaults or {}
    if p.inlayHints == true and vim.lsp and vim.lsp.inlay_hint then
      pcall(vim.lsp.inlay_hint.enable, true)
    end
    if get_folding().flush_mc_fold_refresh then
      pcall(get_folding().flush_mc_fold_refresh, buf)
    end
  end
end

-- Force-reset wedged plugin state after a failed deinit: a throw inside
-- deinit (bad post_hook, E31 key delete, invalid buf_enter id) leaves
-- `initialised=true` forever, so init() becomes a no-op and multicursor
-- never re-arms. Reset the shared upvalues directly.
local function mc_force_reset()
  local ok_mc, mc_mod = pcall(require, "multiple-cursors")
  if not ok_mc or not mc_mod.deinit then
    return
  end
  for i = 1, 32 do
    local name, val = debug.getupvalue(mc_mod.deinit, i)
    if not name then
      break
    end
    if name == "buf_enter_autocmd_id" then
      if type(val) == "number" then
        pcall(vim.api.nvim_del_autocmd, val)
      end
      debug.setupvalue(mc_mod.deinit, i, nil)
    elseif name == "initialised" then
      debug.setupvalue(mc_mod.deinit, i, false)
    elseif name == "bufnr" then
      debug.setupvalue(mc_mod.deinit, i, nil)
    end
  end
  -- Also clear any leftover keymaps the plugin may have registered
  pcall(vim.api.nvim_clear_autocmds, { group = "MultipleCursors" })
end

-- Auto-recover wedged multicursor state on BufEnter (e.g., after a crashed deinit)
safe_autocmd("BufEnter", {
  callback = function(args)
    if not package.loaded["multiple-cursors"] then
      return
    end
    local ok_mc, mc_mod = pcall(require, "multiple-cursors")
    if not ok_mc or not mc_mod.deinit then
      return
    end
    -- Check if plugin thinks it's initialised but we're not tracking it
    for i = 1, 32 do
      local name, val = debug.getupvalue(mc_mod.deinit, i)
      if not name then
        break
      end
      if name == "initialised" and val == true and vim.g.minimal_mc_active ~= true then
        -- Plugin thinks it's active but we don't - force reset
        mc_force_reset()
        pcall(function()
          require("multiple-cursors.virtual_cursors").clear()
        end)
        vim.g.minimal_mc_active = false
        break
      end
    end
  end,
})

local function ensure_multicursor()
  if mc_configured then
    return
  end
  mc_configured = true
  packadd_safe("multiple-cursors.nvim")
  local ok_mc, mc = pcall(require, "multiple-cursors")
  if ok_mc then
    local mc_custom_maps = {
      -- Insert <Esc>: plugin's own handler feeds a noremap builtin Esc,
      -- bypassing smart_escape; our ModeChanged snap-back then re-enters
      -- insert with mc still active, so Esc appears dead. Route through
      -- handle_escape (deinit + stay insert) instead.
      {
        "i",
        "<Esc>",
        function()
          if M.handle_escape then
            M.handle_escape()
          end
        end,
        "nowrap",
      },
      { { "n", "x", "s" }, "<Esc>", nil },
      {
        { "x", "s" },
        "<BS>",
        function()
          if M._mc_delete_ranges_rebuild and M._mc_delete_ranges_rebuild() then
            if M._mc_enter_insert_scheduled then
              M._mc_enter_insert_scheduled()
            end
          else
            require("multiple-cursors.visual_mode.delete_yank_change_put").c()
          end
        end,
        "nowrap",
      },
      {
        { "x", "s" },
        "<Del>",
        function()
          if M._mc_delete_ranges_rebuild and M._mc_delete_ranges_rebuild() then
            if M._mc_enter_insert_scheduled then
              M._mc_enter_insert_scheduled()
            end
          else
            require("multiple-cursors.visual_mode.delete_yank_change_put").c()
          end
        end,
        "nowrap",
      },
      { { "x", "s" }, "<C-v>", mc_visual_paste, "nowrap" },
      {
        "i",
        "<C-BS>",
        function()
          delete_word_backward_mc()
        end,
      },
      {
        "i",
        "<C-Del>",
        function()
          delete_word_forward_mc()
        end,
      },
      -- In visual/select with selections, Ctrl+Backspace deletes every
      -- selected word (same ranges as <BS>), not one random match.
      {
        { "x", "s" },
        "<C-BS>",
        function()
          if M._mc_delete_ranges_rebuild and M._mc_delete_ranges_rebuild() then
            if M._mc_enter_insert_scheduled then
              M._mc_enter_insert_scheduled()
            end
          end
        end,
        "nowrap",
      },
      {
        { "x", "s" },
        "<C-Del>",
        function()
          if M._mc_delete_ranges_rebuild and M._mc_delete_ranges_rebuild() then
            if M._mc_enter_insert_scheduled then
              M._mc_enter_insert_scheduled()
            end
          end
        end,
        "nowrap",
      },
    }
    -- Allow direct typing over multi-cursor visual selections (VS Code behavior)
    local replace_chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-+=*/\\|!@#$%^&;:,." .. "?"
    for idx = 1, #replace_chars do
      local ch = replace_chars:sub(idx, idx)
      table.insert(mc_custom_maps, {
        { "x", "s" },
        ch,
        function()
          mc_visual_replace_char(ch)
        end,
        "nowrap",
      })
    end
    table.insert(mc_custom_maps, {
      { "x", "s" },
      "<Space>",
      function()
        mc_visual_replace_char(" ")
      end,
      "nowrap",
    })

    local ok_setup, setup_err = pcall(mc.setup, {
      match_visible_only = false,
      pre_hook = function()
        vim.g.minimal_mc_active = true
        vim.opt.selection = "inclusive"
        set_autopairs_enabled(false)
        mc_set_fast_ui(true)
        start_mc_watchdog()
      end,
      post_hook = function()
        vim.g.minimal_mc_active = false
        vim.opt.selection = "exclusive"
        set_autopairs_enabled(true)
        stop_mc_watchdog()
        if M._mc_trail_clear then
          M._mc_trail_clear(vim.api.nvim_get_current_buf())
        end
        mc_set_fast_ui(false, vim.api.nvim_get_current_buf())
      end,
      custom_key_maps = mc_custom_maps,
    })
    if not ok_setup then
      mc_configured = false
      vim.notify("Multi-cursor setup failed: " .. tostring(setup_err), vim.log.levels.ERROR)
    end
  end
end
-- Watchdog: never let a wedged plugin deinit abort buffer switches. Runs
-- before the plugin's own BufLeave handler (registered at boot, plugin's at
-- first init). On deinit failure, strip the plugin autocmd group so its
-- handler cannot throw again, and force local cleanup; editor stays usable
-- (multi-cursor needs a restart to re-init in that degraded path).
if safe_autocmd then
  safe_autocmd("BufLeave", {
    callback = function(args)
      if not package.loaded["multiple-cursors"] then
        return
      end
      local ok_mc, mc_mod = pcall(require, "multiple-cursors")
      if not ok_mc or not mc_mod.deinit then
        vim.g.minimal_mc_active = false
        return
      end
      local ok = pcall(mc_mod.deinit, false)
      if not ok then
        pcall(vim.api.nvim_clear_autocmds, { group = "MultipleCursors" })
        mc_force_reset()
        pcall(function()
          require("multiple-cursors.virtual_cursors").clear()
        end)
        vim.g.minimal_mc_active = false
        pcall(mc_set_fast_ui, false, args.buf)
      end
    end,
  })
end

-- Deliberately NOT scheduled at boot: every entry point (<C-d>, <C-S-l>, Alt+Click)
-- calls ensure_multicursor() first, so the plugin + its ~85 maps load on first use.

local mc_watchdog_timer = nil
function stop_mc_watchdog()
  if mc_watchdog_timer then
    pcall(mc_watchdog_timer.stop, mc_watchdog_timer)
    pcall(mc_watchdog_timer.close, mc_watchdog_timer)
    mc_watchdog_timer = nil
  end
end

function start_mc_watchdog()
  if mc_watchdog_timer then return end
  local uv = vim.uv or vim.loop
  if not uv or not uv.new_timer then return end
  mc_watchdog_timer = uv.new_timer()
  mc_watchdog_timer:start(10000, 10000, function()
    vim.schedule(function()
      if not package.loaded["multiple-cursors"] then
        stop_mc_watchdog()
        return
      end
      local ok_mc, mc_mod = pcall(require, "multiple-cursors")
      if not ok_mc or not mc_mod.deinit then
        stop_mc_watchdog()
        return
      end
      -- Check if plugin thinks it's initialised but we're not tracking it
      for i = 1, 32 do
        local name, val = debug.getupvalue(mc_mod.deinit, i)
        if not name then
          break
        end
        if name == "initialised" and val == true and vim.g.minimal_mc_active ~= true then
          -- Plugin thinks it's active but we don't - force reset
          mc_force_reset()
          pcall(function()
            require("multiple-cursors.virtual_cursors").clear()
          end)
          vim.g.minimal_mc_active = false
          stop_mc_watchdog()
          break
        end
      end
    end)
  end)
end

local function clear_multicursor_state(target_buf)
  local was_active = (vim.g.minimal_mc_active == true)
  local ok_m, mc_mod = pcall(require, "multiple-cursors")
  if ok_m and mc_mod.deinit then
    local ok_deinit = pcall(mc_mod.deinit, true)
    if not ok_deinit then
      pcall(vim.api.nvim_clear_autocmds, { group = "MultipleCursors" })
      mc_force_reset()
    end
  end
  local ok_vc, vc = pcall(require, "multiple-cursors.virtual_cursors")
  if ok_vc and vc.clear then
    pcall(vc.clear)
  end
  local ns = vim.api.nvim_get_namespaces()["multiple-cursors"]
  if ns then
    if target_buf and vim.api.nvim_buf_is_valid(target_buf) then
      pcall(vim.api.nvim_buf_clear_namespace, target_buf, ns, 0, -1)
    else
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(b) then
          pcall(vim.api.nvim_buf_clear_namespace, b, ns, 0, -1)
        end
      end
    end
  end
  vim.g.minimal_mc_active = false
  M._mc_undo_snapshot = nil
  stop_mc_watchdog()
  vim.opt.selection = "exclusive"
  set_autopairs_enabled(true)
  if M._mc_trail_clear then
    M._mc_trail_clear(target_buf)
  end
  if was_active then
    mc_set_fast_ui(false, target_buf)
  end
end

-- Virtual & Multi-Cursor Ghost Trails: renders short fading extmark trails
-- behind every virtual cursor (and real cursor outside Neovide) so all
-- cursors animate together smoothly instead of only the primary cursor.
local mc_trail_ns = vim.api.nvim_create_namespace("minimal_mc_trails")
local mc_trail_timer = nil
local mc_trail_prev = {}
local mc_trail_marks = {}
-- Normal cursor trail (independent of multiple-cursors): fading ghost
-- cursors along big cursor jumps. Works in Neovide AND plain terminals.
local cur_trail_prev = nil -- { buf, win, lnum, col }
local mc_trail_hls_ready = false

local function _mc_blend_hex(fg_int, bg_int, alpha)
  local fr, fg_g, fb = math.floor(fg_int / 65536) % 256, math.floor(fg_int / 256) % 256, fg_int % 256
  local br, bg_g, bb = math.floor(bg_int / 65536) % 256, math.floor(bg_int / 256) % 256, bg_int % 256
  local r = math.floor(br + (fr - br) * alpha + 0.5)
  local g = math.floor(bg_g + (fg_g - bg_g) * alpha + 0.5)
  local b = math.floor(bb + (fb - bb) * alpha + 0.5)
  return string.format("#%02x%02x%02x", r, g, b)
end

local function _mc_trail_ensure_hls()
  if mc_trail_hls_ready then
    return
  end
  mc_trail_hls_ready = true
  local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
  local cur_hl = vim.api.nvim_get_hl(0, { name = "Cursor", link = false }) or {}
  local vis_hl = vim.api.nvim_get_hl(0, { name = "Visual", link = false }) or {}
  local accent_bg = cur_hl.bg or vis_hl.bg or 0x61afef
  local norm_bg = norm.bg or ((vim.o.background == "light") and 0xfafafa or 0x1e1e2e)
  local norm_fg = norm.fg
  -- Stronger alphas so the ghost trail is visible on the extra (virtual) cursors.
  -- Neovide animates only the real cursor; this is the only motion cue for the rest.
  local alphas = { 0.72, 0.48, 0.28 }
  for i, a in ipairs(alphas) do
    local spec = { bg = _mc_blend_hex(accent_bg, norm_bg, a), bold = (i == 1) }
    if norm_fg then
      spec.fg = norm_fg
    end
    pcall(vim.api.nvim_set_hl, 0, "MinimalMcTrail" .. i, spec)
  end
end

local function _mc_trail_clear(target_buf)
  if mc_trail_timer then
    pcall(mc_trail_timer.stop, mc_trail_timer)
    pcall(mc_trail_timer.close, mc_trail_timer)
    mc_trail_timer = nil
  end
  mc_trail_marks = {}
  mc_trail_prev = {}
  if target_buf and vim.api.nvim_buf_is_valid(target_buf) then
    pcall(vim.api.nvim_buf_clear_namespace, target_buf, mc_trail_ns, 0, -1)
  else
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) then
        pcall(vim.api.nvim_buf_clear_namespace, b, mc_trail_ns, 0, -1)
      end
    end
  end
end
M._mc_trail_clear = _mc_trail_clear

local function _mc_trail_tick()
  local now = vim.uv.now()
  local keep = {}
  for _, entry in ipairs(mc_trail_marks) do
    if entry.buf and vim.api.nvim_buf_is_valid(entry.buf) then
      if now >= entry.expires_at then
        pcall(vim.api.nvim_buf_del_extmark, entry.buf, mc_trail_ns, entry.id)
      else
        keep[#keep + 1] = entry
      end
    end
  end
  mc_trail_marks = keep
  if #mc_trail_marks == 0 and mc_trail_timer then
    pcall(mc_trail_timer.stop, mc_trail_timer)
    pcall(mc_trail_timer.close, mc_trail_timer)
    mc_trail_timer = nil
  end
end

local function _mc_trail_add_step(buf, lnum, col, hl_group, ttl)
  local max_lines = vim.api.nvim_buf_line_count(buf)
  if lnum < 1 or lnum > max_lines then
    return
  end
  local line = vim.api.nvim_buf_get_lines(buf, lnum - 1, lnum, false)[1] or ""
  local len = #line
  local ok_id, id
  if len == 0 or col > len then
    ok_id, id = pcall(vim.api.nvim_buf_set_extmark, buf, mc_trail_ns, lnum - 1, len, {
      virt_text = { { " ", hl_group } },
      virt_text_pos = "overlay",
      hl_mode = "combine",
      priority = 180,
    })
  else
    local start0 = math.max(0, col - 1)
    local end0 = math.min(len, start0 + 1)
    ok_id, id = pcall(vim.api.nvim_buf_set_extmark, buf, mc_trail_ns, lnum - 1, start0, {
      end_col = end0,
      hl_group = hl_group,
      priority = 180,
    })
  end
  if ok_id and id then
    mc_trail_marks[#mc_trail_marks + 1] = {
      id = id,
      buf = buf,
      expires_at = vim.uv.now() + ttl,
    }
  end
end

local function _mc_trail_emit(buf, l0, c0, l1, c1, base_ttl)
  if l0 == l1 and c0 == c1 then
    return
  end
  local dl = math.abs(l1 - l0)
  local dc = math.abs(c1 - c0)
  if dl > 4 or dc > 32 then
    return
  end
  local steps = math.min(6, math.max(dl, dc))
  if steps <= 0 then
    return
  end
  for s = 0, steps - 1 do
    local t = s / steps
    local rl = math.floor(l0 + (l1 - l0) * t + 0.5)
    local rc = math.floor(c0 + (c1 - c0) * t + 0.5)
    if not (rl == l1 and rc == c1) then
      local ratio = (steps - s) / math.max(1, steps)
      local tier = ratio >= 0.66 and 1 or (ratio >= 0.33 and 2 or 3)
      local ttl = math.max(45, math.floor(base_ttl * (0.45 + 0.55 * (1 - ratio * 0.5))))
      _mc_trail_add_step(buf, rl, math.max(1, rc), "MinimalMcTrail" .. tier, ttl)
    end
  end
end

-- Emit a comet tail of fading ghost cursors between the previous and the
-- current cursor position. Handles jumps far larger than the MC trail cap;
-- step count is bounded so long page/search jumps stay a few ghosts.
local function _cursor_trail_emit(buf, l0, c0, l1, c1, base_ttl)
  local dl = math.abs(l1 - l0)
  local dc = math.abs(c1 - c0)
  if dl == 0 and dc == 0 then
    return
  end
  local steps = math.min(8, math.max(2, math.ceil(dl / 3), math.ceil(dc / 12)))
  for s = 1, steps do
    local t = s / (steps + 1) -- 0..1 along the path, never on the cursor itself
    local rl = math.floor(l0 + (l1 - l0) * t + 0.5)
    local rc = math.floor(c0 + (c1 - c0) * t + 0.5)
    -- comet: strongest ghost nearest the cursor, faintest at the origin
    local tier = t >= 0.66 and 1 or (t >= 0.33 and 2 or 3)
    local ttl = math.max(45, math.floor(base_ttl * (0.45 + 0.55 * t)))
    _mc_trail_add_step(buf, rl, math.max(1, rc), "MinimalMcTrail" .. tier, ttl)
  end
end

-- Landing flare: when focus returns to the editor from the terminal drawer,
-- the animated cursor has no "from" position (the PTY cursor is drawn
-- separately while a terminal is focused), so the jump teleports. Emit a
-- short upward comet of fading ghosts from the drawer side into the landing
-- cursor so the return still reads as motion.
M.cursor_landing_flare = function()
  local p = get_prefs().prefs or get_prefs().defaults or {}
  if p.cursorTrail == false or p.reducedMotion == true or p.cursorSmoothness == "instant" then
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  if not buf or not vim.api.nvim_buf_is_valid(buf) or not is_editable_buffer(buf) then
    return
  end
  local pos = vim.api.nvim_win_get_cursor(0)
  local lnum, col = pos[1], pos[2] + 1
  local max_lines = vim.api.nvim_buf_line_count(buf)
  local base_ttl = (p.cursorSmoothness == "subtle") and 160 or 260
  _mc_trail_ensure_hls()
  -- rise from below: furthest ghost faintest, closest ghost strongest
  if lnum + 2 <= max_lines then
    _mc_trail_add_step(buf, lnum + 2, col, "MinimalMcTrail3", base_ttl)
  end
  if lnum + 1 <= max_lines then
    _mc_trail_add_step(buf, lnum + 1, col, "MinimalMcTrail2", base_ttl + 40)
  end
  if #mc_trail_marks > 0 and not mc_trail_timer then
    mc_trail_timer = vim.uv.new_timer()
    mc_trail_timer:start(35, 35, vim.schedule_wrap(_mc_trail_tick))
  end
end

local function _mc_trail_update()
  if not vim.g.minimal_mc_active then
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  if not buf or not vim.api.nvim_buf_is_valid(buf) or not is_editable_buffer(buf) then
    return
  end
  local p = get_prefs().prefs or get_prefs().defaults or {}
  if p.cursorTrail == false or p.reducedMotion == true or p.cursorSmoothness == "instant" then
    if #mc_trail_marks > 0 or next(mc_trail_prev) ~= nil then
      _mc_trail_clear(buf)
    end
    return
  end
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  if not ok_vc or not vc_mod then
    return
  end

  _mc_trail_ensure_hls()
  local cur_list = {}
  if vc_mod.visit_all_ignore_lock then
    vc_mod.visit_all_ignore_lock(function(vc)
      cur_list[#cur_list + 1] = { lnum = vc.lnum, col = vc.col }
    end)
  elseif vc_mod.visit_all then
    vc_mod.visit_all(function(vc)
      cur_list[#cur_list + 1] = { lnum = vc.lnum, col = vc.col }
    end)
  end
  if not vim.g.neovide then
    local mc_cur = vim.api.nvim_win_get_cursor(0)
    cur_list[#cur_list + 1] = { lnum = mc_cur[1], col = mc_cur[2] + 1 }
  end

  local base_ttl = (p.cursorSmoothness == "subtle") and 140 or 230
  local prev = mc_trail_prev[buf]
  if prev and #prev > 0 then
    local used = {}
    for _, curp in ipairs(cur_list) do
      local best_idx, best_d = nil, 999999
      for idx, pp in ipairs(prev) do
        if not used[idx] then
          local d = math.abs(curp.lnum - pp.lnum) * 20 + math.abs(curp.col - pp.col)
          if d < best_d then
            best_d = d
            best_idx = idx
          end
        end
      end
      if best_idx and best_d > 0 and best_d <= 200 then
        used[best_idx] = true
        local pp = prev[best_idx]
        _mc_trail_emit(buf, pp.lnum, pp.col, curp.lnum, curp.col, base_ttl)
      end
    end
  end
  mc_trail_prev = { [buf] = cur_list }

  if #mc_trail_marks > 0 and not mc_trail_timer then
    mc_trail_timer = vim.uv.new_timer()
    mc_trail_timer:start(35, 35, vim.schedule_wrap(_mc_trail_tick))
  end
end
M._mc_trail_update = _mc_trail_update

safe_autocmd("ColorScheme", {
  callback = function()
    mc_trail_hls_ready = false
  end,
})
safe_autocmd({ "CursorMoved", "CursorMovedI", "TextChanged", "TextChangedI" }, {
  callback = function()
    if vim.g.minimal_mc_active then
      pcall(_mc_trail_update)
    end
  end,
})

safe_autocmd({ "CursorMoved", "CursorMovedI" }, {
  callback = function()
    if vim.g.minimal_mc_active then
      return -- the MC trail paints ghosts for every virtual cursor
    end
    local p = get_prefs().prefs or get_prefs().defaults or {}
    if p.cursorTrail == false or p.reducedMotion == true or p.cursorSmoothness == "instant" then
      cur_trail_prev = nil
      return
    end
    local buf = vim.api.nvim_get_current_buf()
    if not buf or not vim.api.nvim_buf_is_valid(buf) or not is_editable_buffer(buf) then
      cur_trail_prev = nil
      return
    end
    local pos = vim.api.nvim_win_get_cursor(0)
    local cur = { buf = buf, win = vim.api.nvim_get_current_win(), lnum = pos[1], col = pos[2] + 1 }
    local prev = cur_trail_prev
    cur_trail_prev = cur
    if not prev or prev.buf ~= cur.buf or prev.win ~= cur.win then
      return
    end
    local dl = math.abs(cur.lnum - prev.lnum)
    local dc = math.abs(cur.col - prev.col)
    if dl < 2 and dc < 12 then
      return -- typing and small steps stay clean; only real moves comet
    end
    _mc_trail_ensure_hls()
    local base_ttl = (p.cursorSmoothness == "subtle") and 95 or 160
    _cursor_trail_emit(buf, prev.lnum, prev.col, cur.lnum, cur.col, base_ttl)
    if #mc_trail_marks > 0 and not mc_trail_timer then
      mc_trail_timer = vim.uv.new_timer()
      mc_trail_timer:start(35, 35, vim.schedule_wrap(_mc_trail_tick))
    end
  end,
})

safe_autocmd("BufLeave", {
  callback = function(args)
    if vim.g.minimal_mc_active then
      clear_multicursor_state(args.buf)
    end
  end,
})

local function step_back_one_char(lnum, col)
  if col <= 1 then
    return 1
  end
  local line = vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or ""
  if #line == 0 then
    return 1
  end
  local char_idx = vim.fn.charidx(line, math.min(col - 1, #line))
  if char_idx > 0 then
    return vim.fn.byteidx(line, char_idx - 1) + 1
  end
  return 1
end

local function step_forward_one_char(lnum, col)
  local line = vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or ""
  if #line == 0 then
    return col
  end
  local char_idx = vim.fn.charidx(line, col - 1)
  local next_idx = vim.fn.byteidx(line, char_idx + 1) + 1
  if next_idx <= col then
    next_idx = col + 1
  end
  if next_idx > #line + 1 then
    next_idx = #line + 1
  end
  return next_idx
end

-- Convert an exclusive visual selection to an inclusive one WITHOUT leaving
-- visual mode. Leaving/re-entering visual mode (Esc + v) desyncs the
-- multiple-cursors plugin, which reads the selection synchronously.
local function normalize_to_inclusive_visual()
  local m = vim.fn.mode()
  if m ~= "v" and m ~= "V" then
    return
  end
  if vim.o.selection == "inclusive" then
    return
  end
  local vpos = vim.fn.getpos("v")
  local cpos = vim.fn.getcurpos()
  local v_lnum, v_col = vpos[2], vpos[3]
  local c_lnum, c_col = cpos[2], cpos[3]
  local forward = (c_lnum > v_lnum) or (c_lnum == v_lnum and c_col > v_col)
  vim.opt.selection = "inclusive"
  if forward then
    -- cursor is one-past-end in exclusive mode; pull it back one char
    if c_col > 1 then
      c_col = step_back_one_char(c_lnum, c_col)
    end
    vim.api.nvim_win_set_cursor(0, { c_lnum, c_col - 1 })
  else
    -- backward selection: anchor (v) is the exclusive end; extend it forward
    -- one char so the last char is included, staying in visual mode via o-swap.
    vim.cmd("normal! o")
    local new_v_col = step_forward_one_char(v_lnum, v_col)
    vim.api.nvim_win_set_cursor(0, { v_lnum, new_v_col - 1 })
    vim.cmd("normal! o")
  end
end

local function find_word_bounds_at_cursor()
  local cur = vim.api.nvim_win_get_cursor(0)
  local row, col0 = cur[1], cur[2]
  local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""
  if #line == 0 then
    return nil
  end

  local idx = col0 + 1
  if idx > #line or not is_word_b(string.byte(line, idx)) then
    if col0 >= 1 and is_word_b(string.byte(line, col0)) then
      idx = col0
    else
      return nil
    end
  end

  local s = idx
  while s > 1 and line:sub(s - 1, s - 1):match("[%w_]") do
    s = s - 1
  end
  local e = idx
  while e < #line and line:sub(e + 1, e + 1):match("[%w_]") do
    e = e + 1
  end
  return row, s, e
end

M._mc_select_word_v = function(row, s_col, e_col, then_all)
  -- Initialise the plugin (maps/autocmds) BEFORE the manual visual select:
  -- the old bypass left it uninitialised, so typing/copy degraded until the
  -- second <C-d> happened to init it via the plugin path.
  local ok_init, mc_mod = pcall(require, "multiple-cursors")
  if ok_init and mc_mod.init then
    pcall(mc_mod.init)
  end
  vim.g.minimal_mc_active = true
  vim.opt.selection = "inclusive"
  vim.fn.cursor({ row, s_col, 0, s_col })
  vim.cmd("normal! v")
  vim.fn.cursor({ row, e_col, 0, e_col })
  if then_all then
    -- Defer: running the plugin command inside the <Cmd>lua feedkeys
    -- sequence deadlocks (plugin feeds keys mid-sequence).
    vim.schedule(function()
      pcall(vim.cmd, "MultipleCursorsAddMatches")
    end)
  end
end

M._mc_insert_guard_until = 0
local function mc_insert_guard()
  local now = vim.uv.now()
  if now < M._mc_insert_guard_until then
    return true
  end
  M._mc_insert_guard_until = now + 400
  return false
end

M.multicursor_add_next = function()
  if not is_editable_buffer(0) then
    return
  end
  ensure_multicursor()
  local ok, mcp = pcall(require, "multiple-cursors")
  if not ok then
    return
  end
  local m = vim.fn.mode()
  if m == "s" or m == "S" or m == "\19" then
    local seq = vim.api.nvim_replace_termcodes("<C-g><Cmd>lua _G.multicursor_add_next()<CR>", true, false, true)
    vim.api.nvim_feedkeys(seq, "ni", false)
    return
  elseif m == "v" or m == "V" then
    normalize_to_inclusive_visual()
    vim.g.minimal_mc_active = true
  elseif m == "i" then
    if mc_insert_guard() then
      return
    end
    local ok_vc, vc = pcall(require, "multiple-cursors.virtual_cursors")
    if not ok_vc or vc.get_num_virtual_cursors() == 0 then
      local row, s_col, e_col = find_word_bounds_at_cursor()
      if row then
        local seq = vim.api.nvim_replace_termcodes(
          string.format("<C-\\><C-n><Cmd>lua _G._mc_select_word_v(%d,%d,%d,false)<CR>", row, s_col, e_col),
          true,
          false,
          true
        )
        vim.api.nvim_feedkeys(seq, "ni", false)
        return
      end
    end
    local seq = vim.api.nvim_replace_termcodes("<C-\\><C-n><Cmd>lua _G.multicursor_add_next()<CR>", true, false, true)
    vim.api.nvim_feedkeys(seq, "ni", false)
    return
  end
  pcall(mcp.add_cursor_and_jump_to_next_match)
end

M.multicursor_select_all = function()
  if not is_editable_buffer(0) then
    return
  end
  ensure_multicursor()
  local ok, _ = pcall(require, "multiple-cursors")
  if not ok then
    return
  end
  local m = vim.fn.mode()
  if m == "s" or m == "S" or m == "\19" then
    local seq = vim.api.nvim_replace_termcodes("<C-g><Cmd>lua _G.multicursor_select_all()<CR>", true, false, true)
    vim.api.nvim_feedkeys(seq, "ni", false)
    return
  elseif m == "v" or m == "V" then
    normalize_to_inclusive_visual()
  elseif m == "i" then
    if mc_insert_guard() then
      return
    end
    local row, s_col, e_col = find_word_bounds_at_cursor()
    vim.opt.selection = "inclusive"
    vim.g.minimal_mc_active = true
    if row then
      local seq = vim.api.nvim_replace_termcodes(
        string.format("<C-\\><C-n><Cmd>lua _G._mc_select_word_v(%d,%d,%d,true)<CR>", row, s_col, e_col),
        true,
        false,
        true
      )
      vim.api.nvim_feedkeys(seq, "ni", false)
    else
      local seq = vim.api.nvim_replace_termcodes("<C-\\><C-n><Cmd>MultipleCursorsAddMatches<CR>", true, false, true)
      vim.api.nvim_feedkeys(seq, "ni", false)
    end
    return
  end
  vim.g.minimal_mc_active = true
  vim.opt.selection = "inclusive"
  pcall(vim.cmd, "MultipleCursorsAddMatches")
end

-- 19. Keybindings & Complete Keyboard Safety
local _orig_map = vim.keymap.set
local _last_map_err_msg, _last_map_err_at = "", 0
local map = function(modes, lhs, rhs, opts)
  opts = opts or {}
  if
    get_prefs().prefs
    and get_prefs().prefs.disableAltShortcuts
    and type(lhs) == "string"
    and lhs:lower():find("<[ma]-")
  then
    return nil
  end
  if type(rhs) == "function" then
    local orig_cb = rhs
    rhs = function(...)
      local ok, result = pcall(orig_cb, ...)
      if not ok then
        local err_txt = tostring(result or "unknown error")
        local now = (vim.uv or vim.loop).now()
        if err_txt ~= _last_map_err_msg or (now - _last_map_err_at) > 3000 then
          _last_map_err_msg = err_txt
          _last_map_err_at = now
          local key_lbl = tostring(lhs or "keymap")
          vim.schedule(function()
            vim.notify("Keymap error [" .. key_lbl .. "]: " .. err_txt, vim.log.levels.WARN)
            pcall(function()
              local logf = (vim.fn.stdpath("state") or "") .. "/keymap_errors.log"
              local fh = io.open(logf, "a")
              if fh then
                fh:write(os.date("%Y-%m-%d %H:%M:%S") .. " [" .. key_lbl .. "] " .. err_txt .. "\n")
                fh:close()
              end
            end)
          end)
        end
        return nil
      end
      return result
    end
  end
  -- In modeless (non-vim) use, also register backslash chords in insert mode so
  -- they work without fighting enforce_buffer_mode. Wrap callback with stopinsert.
  local result = _orig_map(modes, lhs, rhs, opts)
  if type(lhs) == "string" and lhs:sub(1, 8) == "<Bslash>" and type(rhs) == "function" and (opts and opts.desc) ~= "Leader prefix (no-op)" then
    local modes_list = (type(modes) == "table") and modes or { modes }
    local has_n = false
    for _, m in ipairs(modes_list) do
      if m == "n" then has_n = true end
    end
    if has_n then
      local i_opts = vim.tbl_extend("force", opts or {}, { desc = (opts and opts.desc) or nil, nowait = true, silent = true })
      local i_cb = function(...)
        pcall(vim.cmd, "stopinsert")
        return rhs(...)
      end
      -- wrap with same error handling by reusing orig (no double-notify)
      -- Only auto-register in insert mode for single-char chords (e.g. \k).
      -- Multi-char chords (\sc, \wl) would interfere with typing in insert mode.
      local chord = lhs:sub(9)  -- after "<Bslash>"
      if #chord <= 1 then
        pcall(_orig_map, "i", lhs, i_cb, i_opts)
      end
    end
  end
  return result
end
M._minimal_keymap = map

function safe_startinsert(buf, bang)
  local b = (buf and buf ~= 0) and buf or vim.api.nvim_get_current_buf()
  if not b or not vim.api.nvim_buf_is_valid(b) or not is_editable_buffer(b) then
    return false
  end
  return pcall(vim.cmd, bang and "startinsert!" or "startinsert")
end

-- Smart folding helper: if cursor sits on a block header line (foldlevel == 0)
-- whose next line opens a foldable block (foldlevel > 0), apply the fold on
-- the block body while keeping the cursor on the header line.
M.fold_action = function(op)
  local w = vim.api.nvim_get_current_win()
  if not w or not vim.api.nvim_win_is_valid(w) then
    return
  end
  local b = vim.api.nvim_win_get_buf(w)
  if vim.bo[b].buftype ~= "" or vim.bo[b].filetype == "NvimTree" or vim.bo[b].filetype == "minimal_home" then
    return
  end
  -- Auto-enable folding on first use so the keybinds just work.
  if not vim.wo[w].foldenable then
    pcall(function()
      local folding = require("minimal_folding")
      if folding and folding.sync_window_editor_options then
        local p = _G.minimal_prefs or {}
        if not p.prefs then p.prefs = {} end
        p.prefs.foldEnabled = true
        folding.sync_window_editor_options(w, { apply_indent_open = true })
      else
        vim.wo[w].foldenable = true
        vim.wo[w].foldmethod = "expr"
        vim.wo[w].foldexpr = "v:lua.minimal_indent_foldexpr(v:lnum)"
      end
    end)
  end
  if not vim.wo[w].foldenable then
    vim.notify("Turn on Folding in Settings", vim.log.levels.INFO)
    return
  end
  if op == "zM" or op == "zR" then
    pcall(vim.cmd, "silent! normal! " .. op)
    return
  end
  local cur = vim.api.nvim_win_get_cursor(w)
  local lnum = cur[1]
  local max_l = vim.api.nvim_buf_line_count(b)
  local lvl = vim.fn.foldlevel(lnum)
  if lvl == 0 and vim.fn.foldclosed(lnum) == -1 then
    if lnum < max_l and vim.fn.foldlevel(lnum + 1) > 0 then
      pcall(vim.api.nvim_win_set_cursor, w, { lnum + 1, 0 })
      pcall(vim.cmd, "silent! normal! " .. op)
      pcall(vim.api.nvim_win_set_cursor, w, { lnum, cur[2] })
      return
    end
    vim.notify("No foldable block (2+ lines) at cursor", vim.log.levels.INFO)
    return
  end
  pcall(vim.cmd, "silent! normal! " .. op)
end

-- Folding shortcuts (Normal mode: direct z* + \z*, plus Insert/Normal Ctrl+Shift+[ / ])
map("n", "za", function()
  M.fold_action("za")
end, { desc = "Fold: toggle under cursor" })
map("n", "zo", function()
  M.fold_action("zo")
end, { desc = "Fold: open under cursor" })
map("n", "zc", function()
  M.fold_action("zc")
end, { desc = "Fold: close under cursor" })
map("n", "<Bslash>z", function() end, { desc = "Leader prefix (no-op)", nowait = false })
map("n", "<Bslash>za", function()
  M.fold_action("za")
end, { desc = "Fold: toggle under cursor" })
map("n", "<Bslash>zo", function()
  M.fold_action("zo")
end, { desc = "Fold: open under cursor" })
map("n", "<Bslash>zc", function()
  M.fold_action("zc")
end, { desc = "Fold: close under cursor" })
map("n", "<Bslash>zM", function()
  M.fold_action("zM")
end, { desc = "Fold: close all" })
map("n", "<Bslash>zR", function()
  M.fold_action("zR")
end, { desc = "Fold: open all" })
map({ "i", "n", "v", "s" }, "<C-S-[>", function()
  M.fold_action("zc")
end, { desc = "Fold: close block under cursor", nowait = true })
map({ "i", "n", "v", "s" }, "<C-{>", function()
  M.fold_action("zc")
end, { desc = "Fold: close block under cursor", nowait = true })
map({ "i", "n", "v", "s" }, "<C-S-]>", function()
  M.fold_action("zo")
end, { desc = "Fold: open block under cursor", nowait = true })
map({ "i", "n", "v", "s" }, "<C-}>", function()
  M.fold_action("zo")
end, { desc = "Fold: open block under cursor", nowait = true })

-- Multi-cursor aware copy/cut helpers: collect every selection (main visual
-- area + each virtual cursor's visual area), or every cursor line when no
-- selection is active, in main-first order.
local function mc_collect_ranges()
  local ok_common, common = pcall(require, "multiple-cursors.common")
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  if not (ok_common and ok_vc) then
    return nil
  end
  local ranges = {}
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" or mode == "s" or mode == "S" then
    local l1, c1, l2, c2 = common.get_normalised_visual_area()
    ranges[#ranges + 1] = { l1, c1, l2, c2 }
    vc_mod.visit_all(function(vc)
      if vc.visual_start_lnum and vc.visual_start_lnum > 0 then
        local a_l, a_c, b_l, b_c = vc.visual_start_lnum, vc.visual_start_col, vc.lnum, vc.col
        if a_l > b_l or (a_l == b_l and a_c > b_c) then
          a_l, a_c, b_l, b_c = b_l, b_c, a_l, a_c
        end
        ranges[#ranges + 1] = { a_l, a_c, b_l, b_c }
      end
    end)
  else
    local function add_line(lnum)
      if lnum and lnum >= 1 then
        ranges[#ranges + 1] = { lnum, 1, lnum, common.get_length_of_line(lnum) }
      end
    end
    add_line(vim.fn.line("."))
    vc_mod.visit_all(function(vc)
      add_line(vc.lnum)
    end)
  end
  if #ranges == 0 then
    return nil
  end
  return ranges
end

local function mc_ranges_to_clipboard(ranges)
  local buf = vim.api.nvim_get_current_buf()
  local parts = {}
  for _, r in ipairs(ranges) do
    local ok_t, txt = pcall(vim.api.nvim_buf_get_text, buf, r[1] - 1, r[2] - 1, r[3] - 1, r[4], {})
    if ok_t then
      parts[#parts + 1] = table.concat(txt, "\n")
    end
  end
  if #parts == 0 then
    return false
  end
  local joined = table.concat(parts, "\n")
  vim.fn.setreg("+", joined, "v")
  return true, joined
end

-- Delete all mc visual ranges via the buffer API and rebuild virtual
-- cursors at the adjusted deletion starts (insert-ready, like plugin c()).
-- The plugin's c() corrupts ranges across lines in the GUI (its
-- normal! gv / feedkeys leak as typed text), so BS/<Del>/replace-char
-- route through here instead.
local function mc_delete_ranges_rebuild()
  local buf = vim.api.nvim_get_current_buf()
  local ranges = mc_collect_ranges()
  if not ranges then
    return false
  end
  local main_range = ranges[1]
  -- Preserve point virtuals (Alt+Click): they have no collect range, but a
  -- visual delete must not silently wipe them via clear() below.
  local points = {}
  local ok_vc_pre, vc_pre = pcall(require, "multiple-cursors.virtual_cursors")
  if ok_vc_pre and vc_pre.visit_all then
    vc_pre.visit_all(function(vc)
      if not vc.visual_start_lnum or vc.visual_start_lnum <= 0 then
        points[#points + 1] = { vc.lnum, vc.col }
      end
    end)
  end
  table.sort(ranges, function(a, b)
    if a[1] ~= b[1] then
      return a[1] < b[1]
    end
    return a[2] < b[2]
  end)
  local uniq, seen = {}, {}
  for _, r in ipairs(ranges) do
    local k = r[1] .. ":" .. r[2] .. "-" .. r[3] .. ":" .. r[4]
    if not seen[k] then
      seen[k] = true
      uniq[#uniq + 1] = r
    end
  end
  ranges = uniq
  -- Clamp stale ends to current line lengths, then drop any range that
  -- overlaps an already-kept one: mixed Ctrl+D/Alt+Click state can
  -- double-report a span, and deleting it twice over shifted text fails
  -- (swallowed by pcall) or eats the wrong characters.
  for _, r in ipairs(ranges) do
    local len = #(vim.api.nvim_buf_get_lines(buf, r[3] - 1, r[3], false)[1] or "")
    if r[4] > len then
      r[4] = math.max(r[2] - 1, len)
    end
    if r[3] == r[1] and r[4] < r[2] then
      r[4] = r[2] - 1
    end
  end
  local kept = {}
  for _, r in ipairs(ranges) do
    local overlap = false
    for _, k in ipairs(kept) do
      local k_before = (k[1] < r[3]) or (k[1] == r[3] and k[2] <= r[4])
      local r_before = (r[1] < k[3]) or (r[1] == k[3] and r[2] <= k[4])
      if k_before and r_before then
        overlap = true
        break
      end
    end
    if not overlap then
      kept[#kept + 1] = r
    end
  end
  ranges = kept
  mc_ranges_to_clipboard(ranges)
  -- Snapshot pre-delete state for the mc undo/redo wrapper below: buffer-API
  -- deletions bypass plugin undo tracking, so native undo would leave the
  -- rebuilt point cursors at stale positions. Tick is stamped post-delete.
  local snap_ranges, snap_main, snap_points = {}, nil, {}
  for _, r in ipairs(ranges) do
    local c = { r[1], r[2], r[3], r[4] }
    snap_ranges[#snap_ranges + 1] = c
    if r == main_range then
      snap_main = c
    end
  end
  if not snap_main then
    snap_main = snap_ranges[1]
  end
  for _, p in ipairs(points) do
    snap_points[#snap_points + 1] = { p[1], p[2] }
  end
  local adjusted = {}
  for i, r in ipairs(ranges) do
    local l, c = r[1], r[2]
    for j, d in ipairs(ranges) do
      if j ~= i then
        if d[3] < r[1] then
          l = l - (d[3] - d[1])
        elseif d[1] == d[3] and d[3] == r[1] and d[2] < r[2] then
          c = c - (d[4] - d[2] + 1)
        elseif d[3] == r[1] and d[1] < r[1] then
          c = c - d[4]
        end
      end
    end
    adjusted[r] = { l, math.max(1, c) }
  end
  local function adjust_point(l, c)
    for _, d in ipairs(ranges) do
      if d[3] < l then
        l = l - (d[3] - d[1])
      elseif d[1] <= l and l <= d[3] then
        if d[1] == d[3] then
          if c > d[4] then
            c = c - (d[4] - d[2] + 1)
          elseif c >= d[2] then
            c = d[2]
          end
        elseif l == d[1] then
          if c >= d[2] then
            c = d[2]
          end
        elseif l == d[3] then
          if c > d[4] then
            c = c - d[4]
          else
            c = 1
          end
        else
          l = d[1]
          c = d[2]
        end
      end
    end
    return l, math.max(1, c)
  end
  for i = #ranges, 1, -1 do
    local r = ranges[i]
    pcall(vim.api.nvim_buf_set_text, buf, r[1] - 1, r[2] - 1, r[3] - 1, r[4], {})
  end
  pcall(vim.cmd, "normal! \27")
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  if ok_vc then
    pcall(function()
      require("multiple-cursors.extmarks").clear()
    end)
    vc_mod.clear()
    for _, r in ipairs(ranges) do
      if r ~= main_range then
        local a = adjusted[r]
        vc_mod.add(a[1], a[2], a[2], true)
      end
    end
    for _, p in ipairs(points) do
      local pl, pc = adjust_point(p[1], p[2])
      local dup = false
      for _, r in ipairs(ranges) do
        local a = adjusted[r]
        if a and a[1] == pl and a[2] == pc then
          dup = true
          break
        end
      end
      if not dup then
        vc_mod.add(pl, pc, pc, true)
      end
    end
  end
  local ma = adjusted[main_range]
  if ma then
    pcall(vim.api.nvim_win_set_cursor, 0, { ma[1], ma[2] - 1 })
  end
  M._mc_undo_snapshot = {
    buf = buf,
    tick = vim.b[buf].changedtick,
    state = "deleted",
    ranges = snap_ranges,
    main = snap_main,
    points = snap_points,
  }
  -- No insert entry here: callers schedule mc_enter_insert_scheduled()
  -- (mode-checked). Queueing a literal "i" here races other insert
  -- entries (platform-dependent timing) and can insert as text at every
  -- cursor; synchronous startinsert skips the plugin's insert-entry
  -- callback and breaks first-char mirroring.
  return true
end
M._mc_delete_ranges_rebuild = mc_delete_ranges_rebuild

-- Mode-checked insert re-entry after a rebuild: only queues "i" once the
-- mode has settled to Normal with mc still active, so the key can never
-- be consumed as insert-mode text (or as a Select/Visual replace-char).
local function mc_enter_insert_scheduled()
  vim.schedule(function()
    if vim.g.minimal_mc_active and vim.fn.mode() == "n" then
      vim.api.nvim_input("i")
    end
  end)
end
M._mc_enter_insert_scheduled = mc_enter_insert_scheduled

-- Snapshot undo/redo for rebuild deletes: native undo after a rebuild
-- restores text but leaves point cursors at deletion starts, so typing
-- appends at word ends (and a virtual can be dropped) instead of replacing
-- the restored selections. When the snapshot matches the current
-- changedtick, run builtin undo/redo and rebuild the exact pre-delete
-- visual ranges (undo) or deletion-adjusted points (redo) around it. Any
-- intervening edit invalidates the snapshot and falls back to builtin.
local function mc_undo_redo(dir, retries) -- dir: 1=undo, -1=redo
  local snap = M._mc_undo_snapshot
  if not snap or not vim.g.minimal_mc_active then
    return false
  end
  local buf = vim.api.nvim_get_current_buf()
  local function stale()
    M._mc_undo_snapshot = nil
    return false
  end
  if snap.buf ~= buf or not vim.api.nvim_buf_is_valid(buf) then
    return stale()
  end
  if (vim.b[buf].changedtick or 0) ~= snap.tick then
    return stale()
  end
  if dir > 0 and snap.state ~= "deleted" then
    return stale()
  end
  if dir < 0 and snap.state ~= "undone" then
    return stale()
  end
  local m = vim.fn.mode()
  if m == "i" or m == "R" or m == "Rv" then
    pcall(vim.cmd, "stopinsert")
  elseif m ~= "n" then
    pcall(vim.cmd, "normal! \27")
  end
  if vim.fn.mode() ~= "n" then
    retries = retries or 3
    if retries > 0 then
      vim.schedule(function()
        if M._mc_undo_redo then
          M._mc_undo_redo(dir, retries - 1)
        end
      end)
      return true
    end
    return stale()
  end
  local tick_before = vim.b[buf].changedtick or 0
  pcall(vim.cmd, dir > 0 and "silent! undo" or "silent! redo")
  if (vim.b[buf].changedtick or 0) == tick_before then
    -- Nothing left to undo/redo; keep the old startinsert behavior.
    mc_enter_insert_scheduled()
    return true
  end
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  if not ok_vc then
    return true
  end
  pcall(function()
    require("multiple-cursors.extmarks").clear()
  end)
  vc_mod.clear()
  local function is_main(r)
    local mm = snap.main
    return mm and r[1] == mm[1] and r[2] == mm[2] and r[3] == mm[3] and r[4] == mm[4]
  end
  if dir > 0 then
    -- Undo: restore the exact pre-delete visual ranges + point virtuals.
    for _, r in ipairs(snap.ranges) do
      if not is_main(r) then
        vc_mod.add_with_visual_area(r[3], r[4], r[4], r[1], r[2], true)
      end
    end
    for _, p in ipairs(snap.points or {}) do
      local dup = false
      for _, r in ipairs(snap.ranges) do
        if r[1] == p[1] and r[2] == p[2] then
          dup = true
          break
        end
      end
      if not dup then
        vc_mod.add(p[1], p[2], p[2], true)
      end
    end
    local mm = snap.main
    if mm then
      pcall(vim.api.nvim_win_set_cursor, 0, { mm[3], mm[4] - 1 })
      pcall(vim.cmd, "normal! v")
      pcall(vim.api.nvim_win_set_cursor, 0, { mm[1], mm[2] - 1 })
    end
    snap.state = "undone"
  else
    -- Redo: recreate the deletion-adjusted point cursors (mirrors rebuild).
    local ranges = snap.ranges
    local adjusted = {}
    for i, r in ipairs(ranges) do
      local l, c = r[1], r[2]
      for j, d in ipairs(ranges) do
        if j ~= i then
          if d[3] < r[1] then
            l = l - (d[3] - d[1])
          elseif d[1] == d[3] and d[3] == r[1] and d[2] < r[2] then
            c = c - (d[4] - d[2] + 1)
          elseif d[3] == r[1] and d[1] < r[1] then
            c = c - d[4]
          end
        end
      end
      adjusted[i] = { l, math.max(1, c) }
    end
    local function adjust_point(l, c)
      for _, d in ipairs(ranges) do
        if d[3] < l then
          l = l - (d[3] - d[1])
        elseif d[1] <= l and l <= d[3] then
          if d[1] == d[3] then
            if c > d[4] then
              c = c - (d[4] - d[2] + 1)
            elseif c >= d[2] then
              c = d[2]
            end
          elseif l == d[1] then
            if c >= d[2] then
              c = d[2]
            end
          elseif l == d[3] then
            if c > d[4] then
              c = c - d[4]
            else
              c = 1
            end
          else
            l = d[1]
            c = d[2]
          end
        end
      end
      return l, math.max(1, c)
    end
    for i, r in ipairs(ranges) do
      if not is_main(r) then
        local a = adjusted[i]
        vc_mod.add(a[1], a[2], a[2], true)
      end
    end
    for _, p in ipairs(snap.points or {}) do
      local pl, pc = adjust_point(p[1], p[2])
      local dup = false
      for _, a in ipairs(adjusted) do
        if a[1] == pl and a[2] == pc then
          dup = true
          break
        end
      end
      if not dup then
        vc_mod.add(pl, pc, pc, true)
      end
    end
    for i, r in ipairs(ranges) do
      if is_main(r) then
        local a = adjusted[i]
        pcall(vim.api.nvim_win_set_cursor, 0, { a[1], a[2] - 1 })
      end
    end
    snap.state = "deleted"
    mc_enter_insert_scheduled()
  end
  snap.tick = vim.b[buf].changedtick or 0
  return true
end
M._mc_undo_redo = mc_undo_redo

-- Ctrl+C and Ctrl+X Line/Selection Behavior
local function copy_action()
  local buf = vim.api.nvim_get_current_buf()
  local ft = vim.bo[buf].filetype
  if ft == "NvimTree" or ft == "minimal_home" or vim.b[buf].is_picker then
    return
  end
  if vim.g.minimal_mc_active then
    local ranges = mc_collect_ranges()
    if ranges and mc_ranges_to_clipboard(ranges) then
      return
    end
  end
  local mode = vim.fn.mode()
  if mode == "s" or mode == "v" or mode == "V" or mode == "\22" then
    if mode == "s" then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    pcall(vim.cmd, 'normal! "+y')
    if is_editable_buffer(buf) or vim.bo[buf].buftype == "terminal" then
      pcall(vim.cmd, "startinsert")
    end
  else
    local line = vim.api.nvim_get_current_line()
    pcall(vim.fn.setreg, "+", line .. "\n", "l")
    pcall(vim.fn.setreg, '"', line .. "\n", "l")
  end
end

local function cut_action()
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then
    copy_action()
    return
  end
  if vim.g.minimal_mc_active then
    local ranges = mc_collect_ranges()
    local ok_reg, joined = false, nil
    if ranges then
      ok_reg, joined = mc_ranges_to_clipboard(ranges)
    end
    if ok_reg then
      local m = vim.fn.mode()
      if m == "v" or m == "V" or m == "\22" or m == "s" or m == "S" then
        local ok_d, dmod = pcall(require, "multiple-cursors.visual_mode.delete_yank_change_put")
        if ok_d and dmod.d then
          dmod.d()
          -- Plugin d() yanks the main selection into "+" via queued keys,
          -- overwriting the joined register; restore it once typeahead drains.
          if joined then
            vim.schedule(function()
              pcall(vim.fn.setreg, "+", joined, "v")
            end)
          end
        end
      else
        local seen, lnums = {}, {}
        for _, r in ipairs(ranges) do
          if not seen[r[1]] then
            seen[r[1]] = true
            lnums[#lnums + 1] = r[1]
          end
        end
        table.sort(lnums, function(a, b)
          return a > b
        end)
        for _, ln in ipairs(lnums) do
          pcall(vim.api.nvim_buf_set_lines, buf, ln - 1, ln, false, {})
        end
      end
      return
    end
  end
  local mode = vim.fn.mode()
  if mode == "s" or mode == "v" or mode == "V" or mode == "\22" then
    if mode == "s" then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    pcall(vim.cmd, 'normal! "+d')
    pcall(vim.cmd, "startinsert")
  else
    local cursor = vim.api.nvim_win_get_cursor(0)
    local row = cursor[1]
    local line = vim.api.nvim_get_current_line()
    pcall(vim.fn.setreg, "+", line .. "\n", "l")
    pcall(vim.fn.setreg, '"', line .. "\n", "l")

    local total_lines = vim.api.nvim_buf_line_count(buf)
    if total_lines == 1 then
      pcall(vim.api.nvim_set_current_line, "")
      pcall(vim.api.nvim_win_set_cursor, 0, { 1, 0 })
    else
      pcall(vim.api.nvim_buf_set_lines, buf, row - 1, row, false, {})
      local new_row = math.min(row, total_lines - 1)
      local next_line = vim.api.nvim_buf_get_lines(buf, new_row - 1, new_row, false)[1] or ""
      local new_col = math.min(cursor[2], #next_line)
      pcall(vim.api.nvim_win_set_cursor, 0, { new_row, new_col })
    end
    pcall(vim.cmd, "startinsert")
  end
end

map({ "v", "x", "s" }, "<C-c>", copy_action, { desc = "Copy Selection" })
map({ "v", "x", "s" }, "<C-x>", cut_action, { desc = "Cut Selection" })
map("n", "<C-c>", function()
  copy_action()
end, { desc = "Copy Line" })
map("n", "<C-x>", function()
  cut_action()
end, { desc = "Cut Line" })
-- VS Code parity: in Insert mode (Minimal's default), Ctrl+C copies the whole
-- line and Ctrl+X cuts the whole line instead of Vim's interrupt/completion.
map("i", "<C-c>", function()
  copy_action()
end, { desc = "Copy Line" })
map("i", "<C-x>", function()
  cut_action()
end, { desc = "Cut Line" })

-- Paste (Ctrl+V) — safe in all modes (never triggers Normal-mode redo <C-r>)
local function _schedule_format_after_paste()
  local p = get_prefs().prefs or {}
  vim.schedule(function()
    vim.schedule(function()
      pcall(
        get_lsp().format_buffer,
        { bufnr = vim.api.nvim_get_current_buf(), silent = true, timeout_ms = 1500, skip_auto_imports = true }
      )
    end)
  end)
end

-- Ctrl-prefix chords must not leak into text in Insert mode.
-- Neovim treats Insert-mode <C-k> as a digraph prefix: a lone or repeated
-- key (long press) that times out inserts the literal control char as
-- "␋" (U+240B) into the buffer. Muse-style apps swallow these chords.
-- Keep the feature chords (Ctrl+K Ctrl+T etc.) in Normal/Visual only (done
-- below) and swallow every Ctrl+K press in Insert mode so no junk is typed.
-- Ctrl+K is a digraph prefix in Insert mode. A bare press can leak "␋".
-- Keep a short allow-list of app chords, swallow unknown sequences.
local function _ck_insert_dispatch()
  local ok_c, c = pcall(vim.fn.getcharstr)
  if not ok_c or type(c) ~= "string" or c == "" then
    return ""
  end
  local kt = vim.fn.keytrans(c)
  local b = string.byte(c, 1) or 0
  local key = kt or c
  if kt == "<C-S-T>" or kt == "<C-S-t>" then
    key = "<C-S-t>"
  elseif b == 20 or kt == "<C-T>" or kt == "<C-t>" or c == "t" then
    key = "<C-t>"
  elseif c == "T" then
    key = "<C-S-t>"
  elseif b == 15 or kt == "<C-O>" or kt == "<C-o>" or c == "o" or c == "O" then
    key = "<C-o>"
  elseif b == 22 or kt == "<C-V>" or kt == "<C-v>" or c == "v" or c == "V" then
    key = "<C-v>"
  elseif b == 2 or kt == "<C-B>" or kt == "<C-b>" then
    key = "<C-b>"
  elseif b == 4 or kt == "<C-D>" or kt == "<C-d>" or c == "d" or c == "D" then
    key = "<C-d>"
  elseif c == "s" or c == "S" then
    key = "s"
  elseif c == "b" or c == "B" then
    key = "b"
  elseif b == 6 or kt == "<C-F>" or kt == "<C-f>" or c == "f" or c == "F" then
    key = "<C-f>"
  end
  -- Return <Cmd>...<CR> so the action runs in a clean command context.
  -- Running inside an expr mapping (or via vim.schedule) can delay Neovide
  -- float rendering until the next input event.
  local cmd_actions = {
    ["<C-t>"] = "<Cmd>lua pcall(function() require('minimal_themes').open_theme_picker() end)<CR>",
    ["<C-f>"] = "<Cmd>lua pcall(function() require('minimal_themes').open_font_picker() end)<CR>",
    ["<C-o>"] = "<Cmd>lua pcall(function() require('minimal_pickers').open_folder_picker() end)<CR>",
    ["<C-v>"] = "<Cmd>lua pcall(function() require('minimal_markdown').toggle_markdown_preview() end)<CR>",
  }
  local cmd = cmd_actions[key]
  if cmd then
    return cmd
  end

  local actions = {
    ["s"] = function()
      if M.surround_with then
        vim.schedule(M.surround_with)
      end
    end,
    ["<C-b>"] = function()
      if _G.toggle_bookmark then
        vim.schedule(_G.toggle_bookmark)
      end
    end,
    ["b"] = function()
      if _G.open_bookmarks_picker then
        vim.schedule(_G.open_bookmarks_picker)
      end
    end,
    ["<C-d>"] = function() end, -- handled by direct map below; swallow here
  }
  local fn = actions[key]
  if fn then
    vim.schedule(fn)
  end
  -- unknown: swallow (prevents digraph junk like ␋)
  return ""
end
map({ "i", "s" }, "<C-k>", _ck_insert_dispatch, { expr = true, desc = "Ctrl+K chord (insert)" })
map({ "i", "s" }, "<C-l>", "<Nop>", { desc = "Swallow stray Ctrl+L in insert" })

map("i", "<C-v>", function()
  if is_editable_buffer(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-r><C-o>+", true, false, true), "n", false)
    _schedule_format_after_paste()
  end
end, { desc = "Paste Clipboard" })
map("n", "<C-v>", function()
  if is_editable_buffer(0) then
    pcall(vim.cmd, 'normal! "+p')
    pcall(vim.cmd, "startinsert")
    _schedule_format_after_paste()
  end
end, { desc = "Paste Clipboard" })
map("s", "<C-v>", function()
  if is_editable_buffer(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<C-g>"+p<cmd>startinsert<cr>', true, false, true), "n", false)
    _schedule_format_after_paste()
  end
end, { desc = "Paste Over Selection" })
map("x", "<C-v>", function()
  if is_editable_buffer(0) then
    pcall(vim.cmd, 'normal! "+p')
    pcall(vim.cmd, "startinsert")
    _schedule_format_after_paste()
  end
end, { desc = "Paste Over Selection" })

-- Undo (Ctrl+U & Ctrl+Z)
local function safe_undo()
  if not is_editable_buffer(0) then
    return
  end
  if M._mc_undo_redo and M._mc_undo_redo(1) then
    return
  end
  pcall(vim.cmd, "silent! undo")
  pcall(vim.cmd, "startinsert")
end
local function safe_redo()
  if not is_editable_buffer(0) then
    return
  end
  if M._mc_undo_redo and M._mc_undo_redo(-1) then
    return
  end
  pcall(vim.cmd, "silent! redo")
  pcall(vim.cmd, "startinsert")
end
-- Undo (Ctrl+Z) & Redo (Ctrl+Shift+Z)
map({ "i", "n", "v", "s" }, "<C-z>", safe_undo, { desc = "Undo Last Action" })
map({ "i", "n", "v", "s" }, "<C-S-z>", safe_redo, { desc = "Redo" })

-- Robust Save File Handler: Supports named, unnamed (floating Save As), directory auto-creation, and sync format/imports
M.save_file = function(opts)
  opts = opts or {}
  local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end

  local bt = vim.bo[bufnr].buftype
  local ft = vim.bo[bufnr].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[bufnr].is_homescreen or vim.b[bufnr].is_picker then
    return
  end

  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" then
    if core_utils.save_file_as then
      core_utils.save_file_as(bufnr)
    end
    return
  end

  -- Ensure parent directory exists
  local dir = vim.fn.fnamemodify(name, ":p:h")
  if dir and dir ~= "" and vim.fn.isdirectory(dir) == 0 then
    pcall(vim.fn.mkdir, dir, "p")
  end

  local was_on_disk = (vim.b[bufnr].was_on_disk == true)
  local was_insert = (vim.api.nvim_get_mode().mode:sub(1, 1) == "i")
  local is_modified = vim.bo[bufnr].modified

  -- Respect formatOnSave, autoImportsOnSave, and trimTrailingWhitespaceOnSave preferences
  local p = get_prefs().prefs or {}
  local function trim_trailing_if_needed()
    if p.trimTrailingWhitespaceOnSave ~= true then return end
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local has_tw = false
    for i = 1, #lines do
      local ln = lines[i]
      if ln ~= "" then
        local b = ln:byte(#ln)
        if b == 32 or b == 9 then
          has_tw = true
          break
        end
      end
    end
    if not has_tw then return end
    pcall(vim.api.nvim_buf_call, bufnr, function()
      local view = vim.fn.winsaveview()
      vim.cmd([[silent! keeppatterns %s/\s\+$//e]])
      vim.fn.winrestview(view)
    end)
  end
  local function do_write()
    if not vim.api.nvim_buf_is_valid(bufnr) then
      return
    end
    local ok_write, err = pcall(function()
      vim.api.nvim_buf_call(bufnr, function()
        vim.cmd("silent! update!")
      end)
    end)
    if ok_write then
      pcall(function()
        vim.bo[bufnr].modified = false
      end)
      local fname = vim.fn.fnamemodify(name, ":t")
      vim.schedule(function()
        vim.notify("Saved " .. fname, vim.log.levels.INFO)
      end)
      -- Reload sidebar tree only when creating a new file (not on every save).
      if not was_on_disk and package.loaded["nvim-tree"] then
        vim.schedule(function()
          local ok_t, t_api = pcall(require, "nvim-tree.api")
          if ok_t and t_api.tree and pcall(t_api.tree.is_visible) and t_api.tree.is_visible() then
            pcall(t_api.tree.reload)
          end
        end)
      end
    else
      vim.notify("Save failed: " .. tostring(err), vim.log.levels.ERROR)
    end
    if was_insert then
      pcall(vim.cmd, "startinsert")
    end
  end

  -- Fast path: pressing Ctrl+S on an already-clean file needs no formatting or rewrite.
  if not is_modified and was_on_disk then
    return
  end

  trim_trailing_if_needed()

  -- Async pipeline: format (and opt-in auto-imports) without blocking RPCs;
  -- the actual write happens in on_done. just_formatted stops BufWritePre
  -- from re-running the same work during that write.
  if p.formatOnSave ~= false and get_lsp().format_buffer then
    vim.b[bufnr].just_formatted = true
    local called = false
    local ok_fb = pcall(get_lsp().format_buffer, {
      bufnr = bufnr,
      silent = true,
      timeout_ms = 600,
      async = true,
      skip_auto_imports = (p.autoImportsOnSave ~= true),
      on_done = function()
        if not called then
          called = true
          do_write()
        end
      end,
    })
    if not ok_fb then
      do_write()
    end
  elseif p.autoImportsOnSave == true and get_lsp().organize_lsp_imports then
    vim.b[bufnr].just_formatted = true
    local called = false
    local ok_org = pcall(get_lsp().organize_lsp_imports, bufnr, {
      async = true,
      on_done = function()
        if not called then
          called = true
          do_write()
        end
      end,
    })
    if not ok_org then
      do_write()
    end
  else
    do_write()
  end
end

-- Automatically create parent directories on save if they don't exist, and auto-format
safe_autocmd("BufWritePre", {
  callback = function(args)
    if args.file and args.file ~= "" and not args.file:match("^%a+://") then
      local dir = vim.fn.fnamemodify(args.file, ":p:h")
      if dir and dir ~= "" and vim.fn.isdirectory(dir) == 0 then
        pcall(vim.fn.mkdir, dir, "p")
      end
    end
    if
      args.buf
      and vim.api.nvim_buf_is_valid(args.buf)
      and vim.bo[args.buf].buftype == ""
      and vim.bo[args.buf].modifiable
    then
      local p = get_prefs().prefs or {}
      if not vim.b[args.buf].just_formatted then
        -- Cache formatter availability per buffer to avoid repeated lookups.
        local has_formatter = vim.b[args.buf]._minimal_has_formatter
        if has_formatter == nil then
          has_formatter = false
          local ok_conf, conf = pcall(require, "conform")
          if ok_conf and conf and conf.list_formatters_for_buffer then
            local f_ok, fmts = pcall(conf.list_formatters_for_buffer, args.buf)
            if f_ok and type(fmts) == "table" and #fmts > 0 then has_formatter = true end
          end
          if not has_formatter then
            for _, c in ipairs(vim.lsp.get_clients({ bufnr = args.buf })) do
              if c:supports_method("textDocument/formatting") then has_formatter = true break end
            end
          end
          vim.b[args.buf]._minimal_has_formatter = has_formatter
        end
        if p.formatOnSave ~= false and has_formatter then
          pcall(get_lsp().format_buffer, {
            bufnr = args.buf,
            silent = true,
            timeout_ms = 200,
            sync = true,
            skip_auto_imports = (p.autoImportsOnSave ~= true),
          })
        elseif p.autoImportsOnSave == true and get_lsp().organize_lsp_imports then
          pcall(get_lsp().organize_lsp_imports, args.buf)
        end
        if p.trimTrailingWhitespaceOnSave == true then
          local pre_folds = {}
          if get_folding().capture_closed_folds then
            for _, w in ipairs(vim.fn.win_findbuf(args.buf)) do
              pre_folds[w] = get_folding().capture_closed_folds(w)
            end
          end
          pcall(vim.api.nvim_buf_call, args.buf, function()
            local view = vim.fn.winsaveview()
            vim.cmd([[silent! keeppatterns %s/\s\+$//e]])
            vim.fn.winrestview(view)
          end)
          if get_folding().refresh_folds_preserving_closed then
            for w, closed in pairs(pre_folds) do
              get_folding().refresh_folds_preserving_closed(w, closed)
            end
          end
        end
      else
        vim.b[args.buf].just_formatted = nil
      end
    end
  end,
})

-- Save (Ctrl+S) with auto-imports, formatting, and reliable disk sync
map({ "i", "n", "v", "s" }, "<C-s>", function()
  M.save_file()
end, { desc = "Auto-Import, Format & Save File" })

vim.api.nvim_create_user_command("Save", function()
  M.save_file()
end, { desc = "Save File" })
vim.api.nvim_create_user_command("SaveFile", function()
  M.save_file()
end, { desc = "Save File" })

-- Format Code (Alt+F)
map({ "i", "n", "v", "s" }, "<M-F>", get_lsp().format_buffer, { desc = "Format Document" })

vim.api.nvim_create_user_command("Format", function()
  get_lsp().format_buffer()
end, { desc = "Format Document" })
vim.api.nvim_create_user_command("FormatDocument", function()
  get_lsp().format_buffer()
end, { desc = "Format Document" })

-- Toggle Comments (Ctrl+/) for Single Line & Multiline in all languages
local function resolve_commentstring(buf)
  local ft = vim.bo[buf].filetype
  if package.loaded["ts-comments"] and ft ~= "" then
    local ok, ts_cs = pcall(vim.api.nvim_buf_call, buf, function()
      return vim.filetype.get_option(ft, "commentstring")
    end)
    if ok and type(ts_cs) == "string" and ts_cs:find("%%s") then
      return ts_cs
    end
  end
  return vim.bo[buf].commentstring
end

local function get_comment_parts(buf)
  local cs = resolve_commentstring(buf)
  if not cs or cs == "" or not cs:find("%%s") then
    cs = "// %s"
  end
  local prefix, suffix = cs:match("^(.-)%%s(.*)$")
  prefix = prefix or "// "
  suffix = suffix or ""
  if prefix ~= "" and not prefix:match("%s$") then
    prefix = prefix .. " "
  end
  if suffix ~= "" and not suffix:match("^%s") then
    suffix = " " .. suffix
  end
  return prefix, suffix
end

local function toggle_comment()
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then
    return
  end

  local mode = vim.fn.mode()
  if mode:match("[vV\22sS\19]") then
    if mode:match("[sS\19]") then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    local vstart = vim.fn.getpos("v")[2]
    local vcur = vim.fn.getcurpos()[2]
    local r1, r2 = math.min(vstart, vcur), math.max(vstart, vcur)
    local sel_lines = vim.api.nvim_buf_get_lines(buf, r1 - 1, r2, false)
    local all_blank = true
    for _, l in ipairs(sel_lines) do
      if not l:match("^%s*$") then
        all_blank = false
        break
      end
    end
    if all_blank then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
      local prefix, suffix = get_comment_parts(buf)
      for idx, l in ipairs(sel_lines) do
        sel_lines[idx] = l .. prefix .. suffix
      end
      vim.api.nvim_buf_set_lines(buf, r1 - 1, r2, false, sel_lines)
      vim.api.nvim_win_set_cursor(0, { r1, #sel_lines[1] - #suffix })
      safe_startinsert(buf, suffix == "")
    else
      pcall(vim.cmd, "normal gc")
      safe_startinsert(buf)
    end
    return
  end

  local cur = vim.api.nvim_win_get_cursor(0)
  local row = cur[1]
  local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
  if line:match("^%s*$") then
    local prefix, suffix = get_comment_parts(buf)
    local new_line = line .. prefix .. suffix
    vim.api.nvim_buf_set_lines(buf, row - 1, row, false, { new_line })
    vim.api.nvim_win_set_cursor(0, { row, #(line .. prefix) })
    safe_startinsert(buf, suffix == "")
  else
    pcall(vim.cmd, "normal gcc")
    safe_startinsert(buf)
  end
end

map({ "i", "n", "v", "s" }, "<C-/>", toggle_comment, { desc = "Toggle Comment" })

-- Toggle Multiline / Block Comments (Shift+Alt+A) like VS Code
local block_delims = {
  javascript = { open = "/*", close = "*/" },
  javascriptreact = { open = "{/*", close = "*/}" },
  typescript = { open = "/*", close = "*/" },
  typescriptreact = { open = "{/*", close = "*/}" },
  css = { open = "/*", close = "*/" },
  scss = { open = "/*", close = "*/" },
  less = { open = "/*", close = "*/" },
  c = { open = "/*", close = "*/" },
  cpp = { open = "/*", close = "*/" },
  objc = { open = "/*", close = "*/" },
  objcpp = { open = "/*", close = "*/" },
  cs = { open = "/*", close = "*/" },
  java = { open = "/*", close = "*/" },
  scala = { open = "/*", close = "*/" },
  groovy = { open = "/*", close = "*/" },
  go = { open = "/*", close = "*/" },
  rust = { open = "/*", close = "*/" },
  php = { open = "/*", close = "*/" },
  kotlin = { open = "/*", close = "*/" },
  swift = { open = "/*", close = "*/" },
  dart = { open = "/*", close = "*/" },
  zig = { open = "/*", close = "*/" },
  d = { open = "/*", close = "*/" },
  odin = { open = "/*", close = "*/" },
  v = { open = "/*", close = "*/" },
  solidity = { open = "/*", close = "*/" },
  glsl = { open = "/*", close = "*/" },
  wgsl = { open = "/*", close = "*/" },
  verilog = { open = "/*", close = "*/" },
  systemverilog = { open = "/*", close = "*/" },
  terraform = { open = "/*", close = "*/" },
  hcl = { open = "/*", close = "*/" },
  proto = { open = "/*", close = "*/" },
  sql = { open = "/*", close = "*/" },
  python = { open = '"""', close = '"""' },
  html = { open = "<!--", close = "-->" },
  xml = { open = "<!--", close = "-->" },
  markdown = { open = "<!--", close = "-->" },
  svg = { open = "<!--", close = "-->" },
  vue = { open = "<!--", close = "-->" },
  svelte = { open = "<!--", close = "-->" },
  astro = { open = "<!--", close = "-->" },
  lua = { open = "--[[", close = "]]" },
  sh = { open = ": '", close = "'" },
  bash = { open = ": '", close = "'" },
  zsh = { open = ": '", close = "'" },
  ruby = { open = "=begin", close = "=end" },
  haskell = { open = "{-", close = "-}" },
  ocaml = { open = "(*", close = "*)" },
  fsharp = { open = "(*", close = "*)" },
  nim = { open = "#[", close = "]#" },
}

local function is_editable_buffer(buf)
  return vim.bo[buf].filetype ~= "NvimTree"
    and vim.bo[buf].buftype ~= "terminal"
    and vim.bo[buf].filetype ~= "minimal_home"
    and not vim.b[buf].is_picker
    and vim.bo[buf].modifiable
end

local function get_selection_range(buf, mode)
  local vpos = vim.fn.getpos("v")
  local curpos = vim.fn.getpos(".")
  local line_count = vim.api.nvim_buf_line_count(buf)
  if line_count == 0 then
    return nil
  end

  local s_row = math.max(0, math.min(line_count - 1, vpos[2] - 1))
  local s_col = math.max(0, vpos[3] - 1)
  local e_row = math.max(0, math.min(line_count - 1, curpos[2] - 1))
  local e_col = math.max(0, curpos[3] - 1)

  if s_row > e_row or (s_row == e_row and s_col > e_col) then
    s_row, e_row = e_row, s_row
    s_col, e_col = e_col, s_col
  end

  local start_line = vim.api.nvim_buf_get_lines(buf, s_row, s_row + 1, false)[1] or ""
  local end_line = vim.api.nvim_buf_get_lines(buf, e_row, e_row + 1, false)[1] or ""

  if mode == "V" or mode == "S" then
    s_col = 0
    e_col = #end_line
  else
    s_col = math.min(s_col, #start_line)
    e_col = math.min(e_col, #end_line)
    if vim.o.selection ~= "exclusive" and e_col < #end_line then
      local ch = vim.fn.strcharpart(end_line:sub(e_col + 1), 0, 1)
      e_col = math.min(#end_line, e_col + math.max(1, #ch))
    end
  end

  return s_row, s_col, e_row, e_col
end

M.toggle_block_comment = function()
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then
    return
  end
  local ft = vim.bo[buf].filetype
  local delims = block_delims[ft]
  if not delims then
    local cs = resolve_commentstring(buf)
    if cs and cs:find("%%s") then
      local op, cl = cs:match("^%s*(.-)%s*%%s%s*(.-)%s*$")
      if op and cl and op ~= "" and cl ~= "" and op ~= cl then
        delims = { open = op, close = cl }
      end
    end
  end
  if not delims then
    delims = { open = "/*", close = "*/" }
  end
  local op = delims.open
  local cl = delims.close

  local mode = vim.fn.mode()
  if mode:match("^[vV\22sS\19]") then
    local s_row, s_col, e_row, e_col = get_selection_range(buf, mode)
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
    if not s_row then
      safe_startinsert(buf)
      return
    end

    local ok, text_lines = pcall(vim.api.nvim_buf_get_text, buf, s_row, s_col, e_row, e_col, {})
    if not ok or #text_lines == 0 then
      safe_startinsert(buf)
      return
    end

    local text = table.concat(text_lines, "\n")
    local pattern_op = "^%s*" .. vim.pesc(op) .. "%s?"
    local pattern_cl = "%s?" .. vim.pesc(cl) .. "%s*$"
    if text:find(pattern_op) and text:find(pattern_cl) then
      local unwrapped = text:gsub(pattern_op, "", 1):gsub(pattern_cl, "", 1)
      local new_lines = vim.split(unwrapped, "\n", { plain = true })
      vim.api.nvim_buf_set_text(buf, s_row, s_col, e_row, e_col, new_lines)
    else
      local wrapped = op .. " " .. text .. " " .. cl
      local new_lines = vim.split(wrapped, "\n", { plain = true })
      vim.api.nvim_buf_set_text(buf, s_row, s_col, e_row, e_col, new_lines)
    end
    safe_startinsert(buf)
  else
    local cur = vim.api.nvim_win_get_cursor(0)
    local row = cur[1] - 1
    local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1] or ""
    local indent = line:match("^(%s*)") or ""
    local content = line:sub(#indent + 1)

    local pattern_op = "^" .. vim.pesc(op) .. "%s?"
    local pattern_cl = "%s?" .. vim.pesc(cl) .. "$"
    if content:find(pattern_op) and content:find(pattern_cl) then
      local unwrapped = content:gsub(pattern_op, "", 1):gsub(pattern_cl, "", 1)
      vim.api.nvim_buf_set_lines(0, row, row + 1, false, { indent .. unwrapped })
      vim.api.nvim_win_set_cursor(0, { row + 1, math.min(#indent + #unwrapped, cur[2]) })
    else
      if content == "" then
        local new_line = indent .. op .. "  " .. cl
        vim.api.nvim_buf_set_lines(0, row, row + 1, false, { new_line })
        vim.api.nvim_win_set_cursor(0, { row + 1, #indent + #op + 1 })
      else
        local new_line = indent .. op .. " " .. content .. " " .. cl
        vim.api.nvim_buf_set_lines(0, row, row + 1, false, { new_line })
        vim.api.nvim_win_set_cursor(0, { row + 1, math.min(#new_line, cur[2] + #op + 1) })
      end
    end
    safe_startinsert(buf)
  end
end

map({ "i", "n", "v", "s" }, "<M-A>", M.toggle_block_comment, { desc = "Toggle Multiline Block Comment" })

-- Indent / Unindent Line or Selection (Ctrl+] adds a tab space, Ctrl+[ removes one tab space)
M.indent_line_or_selection = function(delta)
  local buf = vim.api.nvim_get_current_buf()
  if
    vim.bo[buf].filetype == "NvimTree"
    or vim.bo[buf].buftype == "terminal"
    or vim.bo[buf].filetype == "minimal_home"
    or vim.b[buf].is_picker
    or not vim.bo[buf].modifiable
  then
    return
  end

  local sw = vim.bo[buf].shiftwidth > 0 and vim.bo[buf].shiftwidth or vim.bo[buf].tabstop
  if not sw or sw <= 0 then
    sw = 2
  end
  local use_tabs = not vim.bo[buf].expandtab
  local tab_unit = use_tabs and "\t" or string.rep(" ", sw)

  local function adjust_line(line, skip_empty)
    if delta > 0 then
      if skip_empty and line == "" then
        return line, 0
      end
      return tab_unit .. line, #tab_unit
    else
      if line:sub(1, 1) == "\t" then
        return line:sub(2), -1
      end
      local spaces = line:match("^ +") or ""
      local rm = math.min(#spaces, sw)
      return line:sub(rm + 1), -rm
    end
  end

  -- Separate undo step
  vim.o.undolevels = vim.o.undolevels

  local m = vim.fn.mode()
  if m:match("[vV\22sS\19]") then
    local vstart = vim.fn.getpos("v")[2]
    local vcur = vim.fn.getcurpos()[2]
    local r1 = math.min(vstart, vcur)
    local r2 = math.max(vstart, vcur)
    local lines = vim.api.nvim_buf_get_lines(buf, r1 - 1, r2, false)
    local multi = (r1 < r2)
    for idx, line in ipairs(lines) do
      lines[idx] = adjust_line(line, multi)
    end
    vim.api.nvim_buf_set_lines(buf, r1 - 1, r2, false, lines)
    vim.cmd("normal! \27")
    vim.api.nvim_win_set_cursor(0, { r1, 0 })
    vim.cmd("normal! V")
    vim.api.nvim_win_set_cursor(0, { r2, 0 })
  else
    local cur = vim.api.nvim_win_get_cursor(0)
    local row, col = cur[1], cur[2]
    local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
    local new_line, col_delta = adjust_line(line, false)
    vim.api.nvim_buf_set_lines(buf, row - 1, row, false, { new_line })
    vim.api.nvim_win_set_cursor(0, { row, math.max(0, col + col_delta) })
    if m == "n" then
      safe_startinsert(buf)
    end
  end
end

map({ "i", "n", "v", "s" }, "<C-]>", function()
  M.indent_line_or_selection(1)
end, { desc = "Indent Line or Selection" })
map({ "i", "n", "v", "s" }, "<C-[>", function()
  M.indent_line_or_selection(-1)
end, { desc = "Unindent Line or Selection" })
map({ "i", "n", "v", "s" }, "<S-Tab>", function()
  M.indent_line_or_selection(-1)
end, { desc = "Unindent Line or Selection" })

-- New File (Ctrl+N)
map({ "i", "n", "v", "s" }, "<C-n>", function()
  get_homescreen().homescreen_new_file()
end, { desc = "New File" })

-- Select All (Ctrl+A): Selects entire buffer safely in editable buffers only
map({ "i", "n", "v", "s" }, "<C-a>", function()
  local buf = vim.api.nvim_get_current_buf()
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  local notes = vim.b[buf].minimal_notes_buf == true
  if
    (bt ~= "" and not notes)
    or ft == "NvimTree"
    or ft == "minimal_home"
    or vim.b[buf].is_picker
    or vim.b[buf].is_homescreen
  then
    return
  end
  local last_row = vim.api.nvim_buf_line_count(buf)
  local last_line = vim.api.nvim_buf_get_lines(buf, last_row - 1, last_row, false)[1] or ""
  if last_row == 1 and last_line == "" then
    return
  end
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>gg0vG$<C-g>", true, false, true), "n", false)
  if vim.o.selection == "exclusive" and #last_line > 0 then
    vim.schedule(function()
      if vim.api.nvim_get_current_buf() == buf and vim.fn.mode() == "s" then
        pcall(vim.api.nvim_win_set_cursor, 0, { last_row, #last_line })
      end
    end)
  end
end, { desc = "Select All" })

-- Selection Deletion (Backspace & Delete in Select and Visual modes).
-- While multi-cursor is active these defer to the range rebuild (the
-- plugin's buffer-local customs normally shadow these globals; the guard
-- covers the case where plugin maps were lost to a wedged deinit, where
-- the plain `"_d` would delete only the main selection).
map("s", "<BS>", function()
  if not is_editable_buffer(0) then
    return ""
  end
  if vim.g.minimal_mc_active and M._mc_delete_ranges_rebuild then
    return "<Cmd>lua _G._mc_delete_ranges_rebuild()<CR><Cmd>lua _G._mc_enter_insert_scheduled()<CR>"
  end
  return '<C-g>"_d<cmd>startinsert<cr>'
end, { expr = true, replace_keycodes = true, desc = "Delete Selection" })
map("s", "<Del>", function()
  if not is_editable_buffer(0) then
    return ""
  end
  if vim.g.minimal_mc_active and M._mc_delete_ranges_rebuild then
    return "<Cmd>lua _G._mc_delete_ranges_rebuild()<CR><Cmd>lua _G._mc_enter_insert_scheduled()<CR>"
  end
  return '<C-g>"_d<cmd>startinsert<cr>'
end, { expr = true, replace_keycodes = true, desc = "Delete Selection" })
map("x", "<BS>", function()
  if not is_editable_buffer(0) then
    return ""
  end
  if vim.g.minimal_mc_active and M._mc_delete_ranges_rebuild then
    return "<Cmd>lua _G._mc_delete_ranges_rebuild()<CR><Cmd>lua _G._mc_enter_insert_scheduled()<CR>"
  end
  return '"_d<cmd>startinsert<cr>'
end, { expr = true, replace_keycodes = true, desc = "Delete Selection" })
map("x", "<Del>", function()
  if not is_editable_buffer(0) then
    return ""
  end
  if vim.g.minimal_mc_active and M._mc_delete_ranges_rebuild then
    return "<Cmd>lua _G._mc_delete_ranges_rebuild()<CR><Cmd>lua _G._mc_enter_insert_scheduled()<CR>"
  end
  return '"_d<cmd>startinsert<cr>'
end, { expr = true, replace_keycodes = true, desc = "Delete Selection" })

-- Selection Auto-Surround (Quotes & Brackets wrap selected text in visual/select mode)
local function apply_surround_to_current_selection(buf, open_ch, close_ch, mode_override)
  local mode = mode_override or vim.fn.mode()
  local s_row, s_col, e_row, e_col = get_selection_range(buf, mode)

  if vim.fn.mode():match("^[vV\22sS\19]") then
    vim.cmd("normal! \27")
  end

  if not s_row or (s_row == e_row and s_col == e_col) then
    return false
  end

  local ok, lines = pcall(vim.api.nvim_buf_get_text, buf, s_row, s_col, e_row, e_col, {})
  if not ok or #lines == 0 then
    return false
  end

  lines[1] = open_ch .. lines[1]
  lines[#lines] = lines[#lines] .. close_ch
  local ok_set = pcall(vim.api.nvim_buf_set_text, buf, s_row, s_col, e_row, e_col, lines)
  if not ok_set then
    return false
  end

  local new_e_row = e_row + 1
  local cur_line = vim.api.nvim_buf_get_lines(buf, e_row, e_row + 1, false)[1] or ""
  local max_col = #cur_line
  local new_e_col = (s_row == e_row and (e_col + #open_ch + #close_ch) or #lines[#lines])
  return true, new_e_row, new_e_col, max_col
end

local function surround_selection(open_ch, close_ch)
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then
    return
  end

  -- Separate undo block so Ctrl+Z / Ctrl+U undos only the surround
  vim.o.undolevels = vim.o.undolevels

  if vim.g.minimal_mc_active then
    local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
    if ok_vc and vc_mod.get_num_virtual_cursors() > 0 then
      local orig_ve = vim.wo.ve
      vim.wo.ve = "onemore"
      vc_mod.visual_mode(function()
        local ok_s, r, c = apply_surround_to_current_selection(buf, open_ch, close_ch, "v")
        if ok_s and r and c then
          vim.fn.cursor({ r, c + 1, 0, c + 1 })
        end
      end)
      vim.wo.ve = orig_ve
    end
  end

  local ok_s, new_e_row, new_e_col, max_col = apply_surround_to_current_selection(buf, open_ch, close_ch)
  if not ok_s then
    safe_startinsert(buf)
    return
  end

  if new_e_col >= max_col then
    vim.api.nvim_win_set_cursor(0, { new_e_row, math.max(0, max_col - 1) })
    safe_startinsert(buf, true)
  else
    vim.api.nvim_win_set_cursor(0, { new_e_row, new_e_col })
    safe_startinsert(buf)
  end
end

local surround_pairs = {
  ['"'] = { '"', '"' },
  ["'"] = { "'", "'" },
  ["`"] = { "`", "`" },
  ["("] = { "(", ")" },
  [")"] = { "(", ")" },
  ["["] = { "[", "]" },
  ["]"] = { "[", "]" },
  ["{"] = { "{", "}" },
  ["}"] = { "{", "}" },
  ["<"] = { "<", ">" },
  [">"] = { "<", ">" },
}

local function is_active_snippet_placeholder_selection()
  local m = vim.api.nvim_get_mode().mode
  if m ~= "s" and m ~= "S" and m ~= "\19" then
    return false
  end
  if vim.snippet and vim.snippet.active and vim.snippet.active() then
    return true
  end
  local ls = package.loaded["luasnip"]
  if not ls or not (ls.session and ls.session.current_nodes) then
    return false
  end
  local buf = vim.api.nvim_get_current_buf()
  local node = ls.session.current_nodes[buf]
  if not node or not node.mark or not node.mark.pos_begin_end then
    return false
  end
  local ok, b, e = pcall(function()
    return node.mark:pos_begin_end()
  end)
  if not ok or not b or not e then
    return false
  end
  local v = vim.fn.getpos("v")
  local c = vim.fn.getpos(".")
  local vr, vc = v[2] - 1, v[3] - 1
  local cr, cc = c[2] - 1, c[3] - 1
  local sr, sc, er, ec
  if vr < cr or (vr == cr and vc <= cc) then
    sr, sc, er, ec = vr, vc, cr, cc
  else
    sr, sc, er, ec = cr, cc, vr, vc
  end
  return sr == b[1] and sc == b[2] and er == e[1] and (ec == e[2] or ec + 1 == e[2])
end

for key, pair in pairs(surround_pairs) do
  map({ "s", "x" }, key, function()
    local m = vim.api.nvim_get_mode().mode
    local in_select = (m == "s" or m == "S" or m == "\19")
    if
      is_active_snippet_placeholder_selection()
    then
      -- Replace active snippet placeholders (e.g. gopls `name string`) instead of wrapping them in quotes/brackets.
      -- Queue key BEFORE typeahead with remap ("mi") so autopairs runs, then prepend noremap delete-select ("ni").
      local replace_keys = vim.api.nvim_replace_termcodes('<C-g>"_c', true, false, true)
      vim.api.nvim_feedkeys(key, "mi", false)
      vim.api.nvim_feedkeys(replace_keys, "ni", false)
      return
    end
    surround_selection(pair[1], pair[2])
  end, { desc = "Surround Selection with " .. pair[1] .. pair[2] })
end

-- Word Navigation (Ctrl+Left / Ctrl+Right)
map({ "i", "n" }, "<C-Right>", M.move_word_right, { desc = "Jump Word Right" })
map({ "i", "n" }, "<C-Left>", M.move_word_left, { desc = "Jump Word Left" })

-- Arrow Selection (Shift+Up / Down / Left / Right — expr mappings stay cleanly in Select mode without boundary errors)
local function _mc_active()
  if vim.g.minimal_mc_active == true then return true end
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  return ok_vc and vc_mod.get_num_virtual_cursors and vc_mod.get_num_virtual_cursors() > 0
end

local function _mc_setup_visual_and_move(motion)
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  if not ok_vc then return end
  -- Save visual_start for every virtual cursor (so they have a selection anchor).
  pcall(vc_mod.visit_all, function(vc)
    if vc.visual_start_lnum == 0 or vc.visual_start_col == 0 then
      vc.visual_start_lnum = vc.lnum
      vc.visual_start_col = vc.col
    end
  end)
  -- Defer moving virtual cursors so it doesn't race the primary's visual motion.
  vim.schedule(function()
    if not _mc_active() then return end
    pcall(vc_mod.move_with_normal_command, 0, motion)
  end)
end

local function shift_select_expr(dir)
  local m = vim.fn.mode()
  local cur = vim.api.nvim_win_get_cursor(0)
  local row, col = cur[1], cur[2]
  local last_row = vim.api.nvim_buf_line_count(0)
  local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""

  local at_edge = (dir == "up" and row <= 1)
    or (dir == "down" and row >= last_row)
    or (dir == "left" and col <= 0)
    or (dir == "right" and col >= #line)

  if at_edge then
    return ""
  end

  local motion = ({ up = "g<Up>", down = "g<Down>", left = "h", right = "l" })[dir]
  local mc = _mc_active()
  if m == "i" then
    -- During multi-cursor, stay in Visual (not Select) so plugin can move all cursors.
    if mc then
      _mc_setup_visual_and_move(motion)
      return "<Esc>v" .. motion
    end
    return "<C-o>v" .. motion .. "<C-g>"
  elseif m == "s" or m == "S" then
    if mc then
      _mc_setup_visual_and_move(motion)
      return "<C-g>" .. motion
    end
    return "<C-g>" .. motion .. "<C-g>"
  elseif m == "n" then
    if mc then
      _mc_setup_visual_and_move(motion)
      return "v" .. motion
    end
    return "v" .. motion .. "<C-g>"
  elseif m == "v" or m == "V" or m == "\22" then
    if mc then
      _mc_setup_visual_and_move(motion)
    end
    return motion
  end
  return motion
end

for _, spec in ipairs({
  { "<S-Up>", "up", "Select Up" },
  { "<S-Down>", "down", "Select Down" },
  { "<S-Left>", "left", "Select Left" },
  { "<S-Right>", "right", "Select Right" },
}) do
  local lhs, dir, desc = spec[1], spec[2], spec[3]
  map({ "i", "s", "n", "x" }, lhs, function()
    return shift_select_expr(dir)
  end, { expr = true, replace_keycodes = true, desc = desc })
end

-- Plain navigation from Select mode cleanly exits selection and moves in Insert mode
for _, nav in ipairs({ "<Up>", "<Down>", "<Left>", "<Right>" }) do
  map("s", nav, function()
    local cur = vim.api.nvim_win_get_cursor(0)
    local line = vim.api.nvim_get_current_line()
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g><Esc>", true, false, true), "nx", false)
    safe_startinsert(0, cur[2] >= #line)
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(nav, true, false, true), "n", false)
  end, { desc = "Exit Selection and Move" })
end
map("s", "<Home>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g><Esc>", true, false, true), "nx", false)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  pcall(vim.api.nvim_win_set_cursor, 0, { row, 0 })
  safe_startinsert(0)
end, { desc = "Exit Selection and Move Home" })
map("s", "<End>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g><Esc>", true, false, true), "nx", false)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()
  pcall(vim.api.nvim_win_set_cursor, 0, { row, #line })
  safe_startinsert(0, true)
end, { desc = "Exit Selection and Move End" })
map("s", "<C-Left>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  safe_startinsert(0)
  M.move_word_left()
end, { desc = "Exit Selection and Jump Word Left" })
map("s", "<C-Right>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  safe_startinsert(0)
  M.move_word_right()
end, { desc = "Exit Selection and Jump Word Right" })

-- Word Selection (Ctrl+Shift+Right / Ctrl+Shift+Left) -- VS Code style, expr-based so selection extends reliably
local function ctrl_shift_word_select_expr(dir)
  if vim.bo.filetype == "NvimTree" then
    return ""
  end
  local m = vim.fn.mode()
  local motion = (dir == "right") and "w" or "b"
  local mc = _mc_active()
  if m == "i" then
    if mc then
      _mc_setup_visual_and_move(motion)
      return "<Esc>v" .. motion
    end
    return "<C-o>v" .. motion .. "<C-g>"
  elseif m == "s" or m == "S" then
    if mc then
      _mc_setup_visual_and_move(motion)
      return "<C-g>" .. motion
    end
    return "<C-g>" .. motion .. "<C-g>"
  elseif m == "n" then
    if mc then
      _mc_setup_visual_and_move(motion)
      return "v" .. motion
    end
    return "v" .. motion .. "<C-g>"
  elseif m == "v" or m == "V" or m == "\22" then
    if mc then
      _mc_setup_visual_and_move(motion)
    end
    return motion
  end
  return motion
end
for _, lhs in ipairs({ "<C-S-Right>", "<S-C-Right>" }) do
  map({ "i", "n", "s", "v", "x" }, lhs, function()
    return ctrl_shift_word_select_expr("right")
  end, { expr = true, replace_keycodes = true, desc = "Select Word Right" })
end
for _, lhs in ipairs({ "<C-S-Left>", "<S-C-Left>" }) do
  map({ "i", "n", "s", "v", "x" }, lhs, function()
    return ctrl_shift_word_select_expr("left")
  end, { expr = true, replace_keycodes = true, desc = "Select Word Left" })
end

-- Word Deletion (Ctrl+Backspace & Ctrl+Delete across all modes)
-- Word Deletion (Ctrl+Backspace backward, Ctrl+Del forward)
map({ "i", "n", "s" }, "<C-BS>", delete_word_backward_mc, { desc = "Delete Word Backward" })

map({ "i", "n", "s" }, "<C-Del>", delete_word_forward_mc, { desc = "Delete Word Forward" })

-- Line Deletion (Shift+Delete)
map({ "i", "n", "v", "s" }, "<S-Del>", M.delete_line, { desc = "Delete Line or Selection" })

-- Shift + BackSpace
map({ "i", "n" }, "<S-BS>", "<BS>", { desc = "Backspace" })
map({ "i", "n" }, "<S-BackSpace>", "<BS>", { desc = "Backspace" })
map({ "v", "s" }, "<S-BS>", function()
  if not is_editable_buffer(0) then
    return ""
  end
  return '<C-g>"_d<cmd>startinsert<cr>'
end, { expr = true, replace_keycodes = true, desc = "Delete Selection" })
map({ "v", "s" }, "<S-BackSpace>", function()
  if not is_editable_buffer(0) then
    return ""
  end
  return '<C-g>"_d<cmd>startinsert<cr>'
end, { expr = true, replace_keycodes = true, desc = "Delete Selection" })

-- Universal Paste: Shift+Insert
local function safe_shift_insert_paste()
  if safe_startinsert(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-r><C-o>+", true, false, true), "n", false)
  end
end
map({ "i", "n", "v", "s" }, "<S-Insert>", safe_shift_insert_paste, { desc = "Paste from Clipboard" })
map({ "i", "n", "v", "s" }, "<S-kInsert>", safe_shift_insert_paste, { desc = "Paste from Clipboard" })
map("t", "<S-Insert>", '<C-\\><C-n>"+pi', { desc = "Paste into Terminal" })

-- Quick Fix & Code Actions: Ctrl+. / Ctrl+Period (LSP quick fixes/imports first, Spell Check fallback)
local function smart_quick_fix()
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.bo[bufnr].buftype == "" and vim.bo[bufnr].filetype ~= "NvimTree" then
    local lnum = vim.api.nvim_win_get_cursor(0)[1] - 1
    local line_diags = vim.diagnostic.get(bufnr, { lnum = lnum })
    local has_ca = false
    for _, c in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
      if c.server_capabilities and c.server_capabilities.codeActionProvider then
        has_ca = true
        break
      end
    end
    if has_ca and #line_diags > 0 then
      get_lsp().show_code_actions()
      return
    end
    local bad = ""
    if vim.wo.spell then
      local ok_sb, sb = pcall(vim.fn.spellbadword)
      if ok_sb and type(sb) == "table" then
        bad = sb[1] or ""
      end
    end
    if has_ca and bad == "" then
      get_lsp().show_code_actions()
      return
    end
  end
  get_pickers().open_quick_fix_spell()
end
map({ "i", "n", "v", "s" }, "<C-.>", smart_quick_fix, { desc = "Quick Fix / Auto Import / Spell" })

-- Home / End Navigation
map("n", "<End>", function()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()
  pcall(vim.api.nvim_win_set_cursor, 0, { row, math.max(0, #line - 1) })
end, { desc = "Line End" })
map("i", "<Home>", "<C-o>0", { desc = "Line Start" })
map("i", "<End>", function()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()
  pcall(vim.api.nvim_win_set_cursor, 0, { row, #line })
end, { desc = "Line End" })
map("i", "<C-Home>", "<C-o>gg<C-o>0", { desc = "Document Start" })
map("i", "<C-End>", function()
  local lines = vim.api.nvim_buf_line_count(0)
  local last = vim.api.nvim_buf_get_lines(0, lines - 1, lines, false)[1] or ""
  vim.api.nvim_win_set_cursor(0, { lines, #last })
end, { desc = "Document End" })

-- Home / End Selection (boundary-safe expr mappings)
local function shift_home_end_expr(kind)
  local m = vim.fn.mode()
  local cur = vim.api.nvim_win_get_cursor(0)
  local row, col = cur[1], cur[2]
  local last_row = vim.api.nvim_buf_line_count(0)
  local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""

  local at_edge = (kind == "home" and col <= 0)
    or (kind == "end" and col >= #line)
    or (kind == "doc_home" and row <= 1 and col <= 0)
    or (kind == "doc_end" and row >= last_row and col >= #line)

  if at_edge then
    return ""
  end

  local motion = ({ home = "0", ["end"] = "$", doc_home = "gg0", doc_end = "G$" })[kind]
  if m == "i" then
    return "<C-o>v" .. motion .. "<C-g>"
  end
  if m == "s" or m == "S" then
    return "<C-g>" .. motion .. "<C-g>"
  end
  if m == "n" then
    return "v" .. motion .. "<C-g>"
  end
  return motion
end

map({ "i", "s", "n" }, "<S-Home>", function()
  return shift_home_end_expr("home")
end, { expr = true, replace_keycodes = true, desc = "Select to Line Start" })
map({ "i", "s", "n" }, "<S-End>", function()
  return shift_home_end_expr("end")
end, { expr = true, replace_keycodes = true, desc = "Select to Line End" })
map({ "i", "s", "n" }, "<C-S-Home>", function()
  return shift_home_end_expr("doc_home")
end, { expr = true, replace_keycodes = true, desc = "Select to Document Start" })
map({ "i", "s", "n" }, "<C-S-End>", function()
  return shift_home_end_expr("doc_end")
end, { expr = true, replace_keycodes = true, desc = "Select to Document End" })

-- Line Insertion (Ctrl+Enter & Ctrl+Shift+Enter)
map("i", "<C-CR>", function()
  if is_editable_buffer(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-o>o", true, false, true), "n", false)
  end
end, { desc = "Insert Line Below" })
map("i", "<C-S-CR>", function()
  if is_editable_buffer(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-o>O", true, false, true), "n", false)
  end
end, { desc = "Insert Line Above" })

-- Live In-File Find (Ctrl+F) — Ctrl+H is now free for <C-w>h (window left)
map({ "i", "n", "v", "s" }, "<C-f>", function()
  local f = core_utils.fresh()
  if f and f.open_find_replace then
    f.open_find_replace(false)
  end
end, { desc = "Find in File" })
-- Find & Replace: use <C-S-f> (Project Search) or :FindReplace command

-- Quick Open (Ctrl+P / Ctrl+O Exact Path), Command Palette (Ctrl+Shift+P), Document Symbols (Ctrl+Shift+O)
map({ "i", "n", "v", "s", "t" }, "<C-p>", function()
  if get_pickers().open_keybindings_panel then
    get_pickers().open_keybindings_panel()
  end
end, { desc = "Keyboard Shortcuts" })
map({ "i", "s", "v", "t" }, "<C-o>", function()
  if core_utils.open_file_finder then
    core_utils.open_file_finder("", { title = " Open File or Exact Path " })
  end
end, { desc = "Open File or Exact Path" })
if not (get_prefs().prefs and get_prefs().prefs.modalVimMode) then
  map("n", "<C-o>", function()
    if core_utils.open_file_finder then
      core_utils.open_file_finder("", { title = " Open File or Exact Path " })
    end
  end, { desc = "Open File or Exact Path" })
end
map({ "i", "n", "v", "s", "t" }, "<C-S-p>", function()
  if core_utils.open_file_finder then
    core_utils.open_file_finder(">")
  end
end, { desc = "Command Palette" })
map({ "i", "n", "v", "s" }, "<C-S-o>", function()
  core_utils.open_file_finder("@")
end, { desc = "Go to Symbol in File" })

-- LSP Go to Definition (F12), Find References (Shift+F12), Jump Back (Alt+-)
map({ "i", "n", "v", "s" }, "<F12>", function()
  local f = core_utils.fresh()
  if f and f.goto_definition then
    f.goto_definition()
  end
end, { desc = "Go to Definition" })
map({ "i", "n", "v", "s" }, "<S-F12>", function()
  local f = core_utils.fresh()
  if f and f.find_references then
    f.find_references()
  end
end, { desc = "Find References" })
map({ "i", "n", "v", "s" }, "<M-->", function()
  local f = core_utils.fresh()
  if f and f.jump_back then
    f.jump_back()
  end
end, { desc = "Jump Back" })

-- Case Conversion (Alt+U Uppercase / Alt+L Lowercase) & Block Selection (Ctrl+Shift+B)
map({ "i", "n", "v", "s" }, "<M-u>", function()
  local f = core_utils.fresh()
  if f and f.convert_case then
    f.convert_case(true)
  end
end, { desc = "Transform to Uppercase" })
map({ "i", "n", "v", "s" }, "<M-l>", function()
  local f = core_utils.fresh()
  if f and f.convert_case then
    f.convert_case(false)
  end
end, { desc = "Transform to Lowercase" })
-- Simple fallback when WM intercepts Alt+U/Alt+L
map({ "i", "n", "v", "s" }, "<F7>", function()
  local f = core_utils.fresh()
  if f and f.convert_case then
    f.convert_case(true)
  end
end, { desc = "Transform to Uppercase" })
map({ "i", "n", "v", "s" }, "<F8>", function()
  local f = core_utils.fresh()
  if f and f.convert_case then
    f.convert_case(false)
  end
end, { desc = "Transform to Lowercase" })

-- Color Picker (Alt+C)
map({ "i", "n", "v", "s" }, "<M-c>", function()
  get_pickers().open_color_picker()
end, { desc = "Open Color Picker" })

map({ "i", "n", "v", "s" }, "<C-S-b>", function()
  if not is_editable_buffer(0) then
    return ""
  end
  local f = core_utils.fresh()
  if f and f.block_select then
    return f.block_select("down")
  end
  return ""
end, { expr = true, replace_keycodes = true, desc = "Column / Block Selection" })

-- User Commands for Fresh Features & Toggles
vim.api.nvim_create_user_command("QuickOpen", function()
  core_utils.open_file_finder("")
end, {})
vim.api.nvim_create_user_command("OpenPath", function(opts)
  local arg = vim.trim(opts.args or "")
  if arg == "" then
    if core_utils.open_file_finder then
      core_utils.open_file_finder("", { title = " Open File or Exact Path " })
    end
    return
  end
  local resolved = vim.fn.fnamemodify(arg, ":p")
  if vim.fn.isdirectory(resolved) == 1 then
    if get_pickers().open_workspace_folder then
      get_pickers().open_workspace_folder(resolved)
    end
    return
  end
  local pdir = vim.fn.fnamemodify(resolved, ":h")
  if pdir and pdir ~= "" and vim.fn.isdirectory(pdir) == 0 then
    pcall(vim.fn.mkdir, pdir, "p")
  end
  pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(resolved))
  pcall(vim.cmd, "startinsert")
end, { nargs = "?", complete = "file" })

-- ============================================================================
-- SSH / Remote helpers
-- ============================================================================
local SSH_HOSTS_FILE = vim.fn.stdpath("config") .. "/ssh_hosts.json"
local function load_ssh_hosts()
  local f = io.open(SSH_HOSTS_FILE, "r")
  if not f then return {} end
  local raw = f:read("*a")
  f:close()
  local ok, data = pcall(vim.json.decode, raw)
  if not ok or type(data) ~= "table" then return {} end
  return data
end
local function save_ssh_hosts(hosts)
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(SSH_HOSTS_FILE, ":p:h"), "p")
  local f = io.open(SSH_HOSTS_FILE, "w")
  if not f then return false end
  f:write(vim.json.encode(hosts))
  f:close()
  return true
end

local function ssh_connect(host)
  if not host or host == "" then
    vim.notify("Usage: :SshConnect <user@host>", vim.log.levels.WARN)
    return
  end
  local term = require("minimal_terminal")
  if not term or not term.toggle_terminal then
    vim.notify("Terminal module not available", vim.log.levels.ERROR)
    return
  end
  -- Ensure terminal drawer is open
  local ok_win = false
  if term.get_term_win then
    local tw = term.get_term_win()
    ok_win = tw and vim.api.nvim_win_is_valid(tw)
  end
  if not ok_win then
    pcall(term.toggle_terminal)
  end
  -- Send ssh command to the active terminal buffer
  vim.defer_fn(function()
    local tw = term.get_term_win and term.get_term_win() or nil
    local buf = tw and vim.api.nvim_win_is_valid(tw) and vim.api.nvim_win_get_buf(tw) or vim.api.nvim_get_current_buf()
    local chan = vim.b[buf].terminal_job_id
    if chan and chan > 0 then
      pcall(vim.api.nvim_chan_send, chan, "ssh " .. host .. "\n")
      if tw and vim.api.nvim_win_is_valid(tw) then
        vim.api.nvim_set_current_win(tw)
        vim.cmd("startinsert")
      end
    else
      vim.notify("No terminal channel found. Open the terminal and try again.", vim.log.levels.WARN)
    end
  end, 350)
end

vim.api.nvim_create_user_command("Ssh", function(opts)
  vim.cmd("SshConnect " .. (opts.args or ""))
end, { nargs = "?", complete = "shellcmd" })
vim.api.nvim_create_user_command("SshHosts", function()
  local hosts = load_ssh_hosts()
  if #hosts == 0 then
    vim.notify("No saved hosts. Use :SshAddHost <user@host>", vim.log.levels.INFO)
    return
  end
  vim.ui.select(hosts, { prompt = "SSH host:" }, function(choice)
    if choice then ssh_connect(choice) end
  end)
end, {})
vim.api.nvim_create_user_command("SshConnect", function(opts)
  local host = vim.trim(opts.args or "")
  if host == "" then
    -- Pick from saved hosts
    local hosts = load_ssh_hosts()
    if #hosts == 0 then
      vim.notify("No saved hosts. Use :SshAddHost <user@host>", vim.log.levels.INFO)
      return
    end
    vim.ui.select(hosts, { prompt = "SSH host:" }, function(choice)
      if choice then ssh_connect(choice) end
    end)
  else
    ssh_connect(host)
  end
end, { nargs = "?", complete = "shellcmd" })

vim.api.nvim_create_user_command("SshAddHost", function(opts)
  local host = vim.trim(opts.args or "")
  if host == "" then
    vim.notify("Usage: :SshAddHost <user@host>", vim.log.levels.WARN)
    return
  end
  local hosts = load_ssh_hosts()
  for _, h in ipairs(hosts) do
    if h == host then
      vim.notify("Host already saved", vim.log.levels.INFO)
      return
    end
  end
  table.insert(hosts, host)
  if save_ssh_hosts(hosts) then
    vim.notify("Saved host: " .. host, vim.log.levels.INFO)
  else
    vim.notify("Failed to save host", vim.log.levels.ERROR)
  end
end, { nargs = 1 })

vim.api.nvim_create_user_command("SshRemoveHost", function(opts)
  local host = vim.trim(opts.args or "")
  local hosts = load_ssh_hosts()
  local new = {}
  for _, h in ipairs(hosts) do
    if h ~= host then table.insert(new, h) end
  end
  if save_ssh_hosts(new) then
    vim.notify("Removed host: " .. host, vim.log.levels.INFO)
  end
end, { nargs = 1, complete = function() return load_ssh_hosts() end })

vim.api.nvim_create_user_command("SshMount", function(opts)
  local arg = vim.trim(opts.args or "")
  -- Usage: :SshMount user@host:/remote/path /local/mountpoint
  local parts = vim.split(arg, "%s+", { trimempty = true })
  if #parts < 2 then
    vim.notify("Usage: :SshMount <user@host:/remote/path> <local-mountpoint>", vim.log.levels.WARN)
    return
  end
  local remote, mountpoint = parts[1], parts[2]
  if vim.fn.executable("sshfs") == 0 then
    vim.notify("sshfs not installed. Install it: sudo apt install sshfs", vim.log.levels.ERROR)
    return
  end
  local ok_mk, mk_err = pcall(vim.fn.mkdir, mountpoint, "p")
  if not ok_mk then
    vim.notify("Cannot create mount point '" .. mountpoint .. "': " .. tostring(mk_err), vim.log.levels.ERROR)
    return
  end
  local cmd = string.format("sshfs %s %s", vim.fn.shellescape(remote), vim.fn.shellescape(mountpoint))
  vim.notify("Mounting " .. remote .. " -> " .. mountpoint, vim.log.levels.INFO)
  vim.fn.jobstart(cmd, {
    on_exit = function(_, code)
      if code == 0 then
        vim.notify("Mounted. Open with :OpenPath " .. mountpoint, vim.log.levels.INFO)
      else
        vim.notify("Mount failed (exit " .. code .. ")", vim.log.levels.ERROR)
      end
    end,
  })
end, { nargs = "+" })

vim.api.nvim_create_user_command("SshUnmount", function(opts)
  local mountpoint = vim.trim(opts.args or "")
  if mountpoint == "" then
    vim.notify("Usage: :SshUnmount <mountpoint>", vim.log.levels.WARN)
    return
  end
  vim.fn.jobstart({ "fusermount", "-u", mountpoint }, {
    on_exit = function(_, code)
      if code == 0 then vim.notify("Unmounted " .. mountpoint, vim.log.levels.INFO)
      else vim.notify("Unmount failed", vim.log.levels.ERROR) end
    end,
  })
end, { nargs = 1, complete = "dir" })
vim.api.nvim_create_user_command("CommandPalette", function()
  core_utils.open_file_finder(">")
end, {})
vim.api.nvim_create_user_command("Commands", function()
  core_utils.open_file_finder(">")
end, {})
vim.api.nvim_create_user_command("DocumentSymbols", function()
  core_utils.open_file_finder("@")
end, {})
vim.api.nvim_create_user_command("FindReplace", function()
  local f = core_utils.fresh()
  if f and f.open_find_replace then
    f.open_find_replace(true)
  end
end, {})
vim.api.nvim_create_user_command("GoToDefinition", function()
  local f = core_utils.fresh()
  if f and f.goto_definition then
    f.goto_definition()
  end
end, {})
vim.api.nvim_create_user_command("FindReferences", function()
  local f = core_utils.fresh()
  if f and f.find_references then
    f.find_references()
  end
end, {})
vim.api.nvim_create_user_command("SpellToggle", function()
  local f = core_utils.fresh()
  if f and f.toggle_spell_check then
    f.toggle_spell_check()
  end
end, {})
vim.api.nvim_create_user_command("ToggleRelativeNumbers", function()
  local f = core_utils.fresh()
  if f and f.toggle_relative_numbers then
    f.toggle_relative_numbers()
  end
end, {})
vim.api.nvim_create_user_command("ToggleBreadcrumbs", function()
  local f = core_utils.fresh()
  if f and f.toggle_breadcrumbs then
    f.toggle_breadcrumbs()
  end
end, {})
vim.api.nvim_create_user_command("ToggleIndentGuides", function()
  local f = core_utils.fresh()
  if f and f.toggle_indent_guides then
    f.toggle_indent_guides()
  end
end, {})
vim.api.nvim_create_user_command("ToggleInlineDiagnostics", function()
  local f = core_utils.fresh()
  if f and f.toggle_inline_diagnostics then
    f.toggle_inline_diagnostics()
  end
end, {})
vim.api.nvim_create_user_command("CycleInlineDiagnosticStyle", function()
  local f = core_utils.fresh()
  if f and f.cycle_inline_diagnostic_style then
    f.cycle_inline_diagnostic_style()
  end
end, {})
vim.api.nvim_create_user_command("ToggleWordWrap", function()
  local f = core_utils.fresh()
  if f and f.toggle_word_wrap then
    f.toggle_word_wrap()
  end
end, {})
vim.api.nvim_create_user_command("DiffFile", function()
  local f = core_utils.fresh()
  if f and f.git_action then
    f.git_action("diff")
  end
end, {})

-- Project Search & Replace (Ctrl+Shift+F)
map({ "i", "n", "v", "s", "t" }, "<C-S-f>", function()
  get_panels().open_project_search()
end, { desc = "Project Search & Replace" })
-- Terminal-friendly backslash chord (works in TUI where Ctrl+Shift+F may not be sent)
map({ "i", "n", "v", "s" }, "<Bslash>ps", function()
  get_panels().open_project_search()
end, { desc = "Project Search & Replace (backslash)" })

-- Recent Files Switcher (Ctrl+E)
map({ "i", "n", "v", "s", "t" }, "<C-e>", function()
  local s = require("minimal_session")
  if s.open_recent_files_picker then
    s.open_recent_files_picker()
  end
end, { desc = "Recent Files Switcher" })

-- Hover Documentation Card (Alt+H)
map({ "i", "n", "v", "s" }, "<M-h>", function()
  get_lsp().show_hover_doc()
end, { desc = "Hover Documentation Card" })

-- Quick-Fix & Code Actions (Alt+Enter)
map({ "i", "n", "v", "s" }, "<M-CR>", function()
  get_lsp().show_code_actions()
end, { desc = "Quick-Fix & Code Actions" })

-- Instant Symbol Rename (F2 / Ctrl+Shift+R)
map({ "i", "n", "v", "s", "t" }, "<F2>", function()
  local cur = vim.api.nvim_get_current_buf()
  if
    cur
    and vim.api.nvim_buf_is_valid(cur)
    and vim.bo[cur].buftype == "terminal"
    and get_terminal().rename_terminal_tab
  then
    get_terminal().rename_terminal_tab()
  else
    get_lsp().rename_symbol()
  end
end, { desc = "Rename Symbol / Terminal Tab" })
-- Reload app (Ctrl+Shift+R): true restart via :restart, session restored.
-- Rename stays on F2.
map({ "i", "n", "v", "s", "t" }, "<C-S-r>", function()
  local ok_ch, ch = pcall(require, "minimal_chrome")
  if ok_ch and ch.save_focus_state then
    pcall(ch.save_focus_state)
  end
  if ok_ch and ch.save_stopwatch_state then
    pcall(ch.save_stopwatch_state)
  end
  if _G._minimal_reload_app then
    pcall(_G._minimal_reload_app)
  else
    local ok_s, sess = pcall(require, "minimal_session")
    if ok_s and sess then
      if sess.save_session then
        pcall(sess.save_session)
      end
      if sess.mark_reload_pending then
        pcall(sess.mark_reload_pending)
      end
    end
    vim.cmd("restart")
  end
end, { desc = "Reload App" })

-- Zen / Focus Mode (F11)
map({ "i", "n", "v", "s", "t" }, "<F11>", function()
  get_chrome().toggle_zen_mode()
end, { desc = "Toggle Zen Mode" })

-- In-Editor Markdown Live Preview (Ctrl+K Ctrl+V; i/s handled by _ck_insert_dispatch to avoid prefix lag)
map({ "n", "x" }, "<C-k><C-v>", function()
  get_markdown().toggle_markdown_preview()
end, { desc = "Markdown Live Preview" })

-- Theme Picker (Ctrl+K Ctrl+T)
map({ "n", "x" }, "<C-k><C-t>", function()
  if get_themes().open_theme_picker then
    get_themes().open_theme_picker()
  end
end, { desc = "Color Theme Picker" })

-- Desktop Fonts Picker (Ctrl+K Ctrl+F)
local function open_font_picker_now()
  if get_themes().open_font_picker then
    get_themes().open_font_picker()
  end
end
map({ "n", "x" }, "<C-k><C-f>", open_font_picker_now, { desc = "Desktop Font Picker" })

-- Open Folder (Ctrl+K Ctrl+O)
map({ "n", "x" }, "<C-k><C-o>", get_pickers().open_folder_picker, { desc = "Open Folder" })

-- Keyboard Shortcuts Panel (Ctrl+Shift+P is now Command Palette; shortcuts sheet available via :Keybindings or Command Palette)
vim.api.nvim_create_user_command("Keybindings", function()
  get_pickers().open_keybindings_panel()
end, {})
vim.api.nvim_create_user_command("ThemePicker", function()
  if get_themes().open_theme_picker then
    get_themes().open_theme_picker()
  end
end, {})
vim.api.nvim_create_user_command("Themes", function()
  if get_themes().open_theme_picker then
    get_themes().open_theme_picker()
  end
end, {})
vim.api.nvim_create_user_command("FontPicker", function()
  if get_themes().open_font_picker then
    get_themes().open_font_picker()
  end
end, {})
vim.api.nvim_create_user_command("Fonts", function()
  if get_themes().open_font_picker then
    get_themes().open_font_picker()
  end
end, {})

-- Interactive Settings Menu (Ctrl+, / Alt+, / :Settings / :Preferences)
local function open_settings_menu(category)
  local settings = require("minimal_settings")
  if settings.open then
    settings.open(category)
  else
    vim.notify("Settings module unavailable", vim.log.levels.ERROR)
  end
end

local function reset_all_settings()
  local settings = require("minimal_settings")
  if settings.reset_all then
    settings.reset_all()
  end
end

map({ "i", "n", "v", "s" }, "<C-,>", function()
  open_settings_menu()
end, { desc = "Open Settings Menu" })
map({ "i", "n", "v", "s" }, "<M-,>", function()
  open_settings_menu()
end, { desc = "Open Settings Menu" })
map("t", "<C-,>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "n", false)
  vim.schedule(function()
    open_settings_menu()
  end)
end, { desc = "Open Settings Menu" })
map("t", "<M-,>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "n", false)
  vim.schedule(function()
    open_settings_menu()
  end)
end, { desc = "Open Settings Menu" })
vim.api.nvim_create_user_command("Settings", function(opts)
  open_settings_menu(opts and opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })
vim.api.nvim_create_user_command("OpenSettings", function(opts)
  open_settings_menu(opts and opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })
vim.api.nvim_create_user_command("Preferences", function(opts)
  open_settings_menu(opts and opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })

-- Problems Panel (Ctrl+Shift+M / :Problems) & Quick Git Panel (Ctrl+Shift+G / :GitPanel)
local function open_problems_panel(opts)
  get_panels().open_problems(opts)
end

local function open_git_panel()
  get_panels().open_git_panel()
end

map({ "i", "n", "v", "s" }, "<C-S-m>", function()
  open_problems_panel()
end, { desc = "Open Problems Panel" })
map({ "i", "n", "v", "s" }, "<C-S-g>", function()
  open_git_panel()
end, { desc = "Open Git Changes Panel" })
map({ "i", "n", "v", "s" }, "\\td", function()
  get_panels().open_todo_panel()
end, { desc = "Open Todo Panel" })
vim.api.nvim_create_user_command("Problems", function(opts)
  open_problems_panel(opts and opts.args == "file" and { scope = "file" } or nil)
end, { nargs = "?" })
vim.api.nvim_create_user_command("GitPanel", function()
  open_git_panel()
end, {})
vim.api.nvim_create_user_command("GitStatus", function()
  open_git_panel()
end, {})
vim.api.nvim_create_user_command("ShipCheck", function()
  if get_panels().open_ship_check then
    get_panels().open_ship_check()
  end
end, {})

-- Sidebar Toggle (Ctrl+B) & Focus Toggle (Ctrl+Shift+E)
M.toggle_sidebar_focus = function()
  if get_chrome().ensure_ui_chrome then
    get_chrome().ensure_ui_chrome()
  end
  local ok, t = pcall(require, "nvim-tree.api")
  if not ok then
    return
  end

  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  local cur_ft = vim.bo[cur_buf].filetype
  local buf_name = vim.api.nvim_buf_get_name(cur_buf)

  local is_tree = (cur_ft == "NvimTree" or buf_name:match("NvimTree") ~= nil)

  if is_tree then
    local ed_win = find_editor_win()
    if ed_win and vim.api.nvim_win_is_valid(ed_win) then
      vim.api.nvim_set_current_win(ed_win)
      safe_startinsert(vim.api.nvim_win_get_buf(ed_win))
    end
  else
    if vim.fn.mode() ~= "n" then
      pcall(vim.cmd, "stopinsert")
    end
    if not t.tree.is_visible() then
      t.tree.open({ focus = true })
    else
      t.tree.focus()
    end
  end
end

M.toggle_tree = function()
  -- Focus Mode: no sidebar (no clutter).
  local _fc = get_chrome()
  if _fc._focus_state and _fc._focus_state.active and not (vim.bo.filetype == "NvimTree" and false) then
    local _ok, _t = pcall(require, "nvim-tree.api")
    local _vis = _ok and _t.tree and pcall(_t.tree.is_visible) and _t.tree.is_visible()
    if not _vis then
      vim.notify("Focus Mode: sidebar hidden", vim.log.levels.INFO)
      return
    end
  end
  if get_chrome().ensure_ui_chrome then
    get_chrome().ensure_ui_chrome()
  end
  local ok, t = pcall(require, "nvim-tree.api")
  if not ok then
    return
  end
  local was_in_tree = vim.bo.filetype == "NvimTree"
  vim.g.minimal_ignore_tree_stopinsert = true
  if t.tree.is_visible() then
    if was_in_tree then
      local ed = find_editor_win()
      if ed and vim.api.nvim_win_is_valid(ed) then
        vim.api.nvim_set_current_win(ed)
      end
    end
    t.tree.close()
  else
    t.tree.open({ focus = false })
    local tw = t.tree.winid()
    if tw and vim.api.nvim_win_is_valid(tw) and not vim.g._minimal_reload_restore then
      local ok_u, ui_m = pcall(require, "minimal_ui")
      if ok_u and ui_m and ui_m.pulse_sidebar_edge then
        ui_m.pulse_sidebar_edge(tw)
      end
    end
  end
  vim.g.minimal_ignore_tree_stopinsert = false
  safe_startinsert(0)
  if _G.enforce_buffer_mode then
    pcall(_G.enforce_buffer_mode)
  end
end

_G.toggle_tree = M.toggle_tree
_G.toggle_sidebar_focus = M.toggle_sidebar_focus
_G.toggle_terminal = function()
  return require("minimal_terminal").toggle_terminal()
end

-- Focus Mode keys (backup only): task + Pomodoro. Focus Mode must be ON.
map({ "i", "n", "v", "s" }, "<M-t>", function()
  get_chrome().set_focus_task()
end, { desc = "Focus: Set Task" })
map({ "i", "n", "v", "s" }, "<M-S-t>", function()
  get_chrome().toggle_focus_timer()
end, { desc = "Focus: Start/Pause Timer" })
map({ "i", "n", "v", "s" }, "<M-x>", function()
  local c = get_chrome()
  if c._focus_state and c._focus_state.active then
    if c.complete_focus_task then
      c.complete_focus_task()
    end
  else
    -- Keep old behaviour outside Focus Mode (checkbox).
    if M.markdown_toggle_checkbox then
      M.markdown_toggle_checkbox()
    end
  end
end, { desc = "Focus: Task Done" })
map({ "i", "n", "v", "s" }, "<M-S-x>", function()
  get_chrome().clear_focus_task()
end, { desc = "Focus: Delete Task" })
map({ "i", "n", "v", "s" }, "<M-C>", function()
  get_chrome().reset_focus_timer()
end, { desc = "Focus: Reset Timer" })
map({ "i", "n", "v", "s" }, "<M-w>", function()
  get_chrome().toggle_stopwatch()
end, { desc = "Stopwatch: Start/Pause" })
map({ "i", "n", "v", "s" }, "<M-S-w>", function()
  get_chrome().reset_stopwatch()
end, { desc = "Stopwatch: Reset" })

map({ "i", "n", "v", "s" }, "<C-b>", M.toggle_tree, { desc = "Toggle Sidebar" })
map("t", "<C-b>", "<C-\\><C-n><cmd>lua _G.toggle_tree()<cr>", { desc = "Toggle Sidebar" })

map({ "i", "n", "v", "s" }, "<C-S-e>", M.toggle_sidebar_focus, { desc = "Toggle Sidebar Focus" })
map("t", "<C-S-e>", "<C-\\><C-n><cmd>lua _G.toggle_sidebar_focus()<cr>", { desc = "Toggle Sidebar Focus" })

-- Built-in Terminal Drawer Toggle (Ctrl+`) in ALL modes
map({ "i", "n", "v", "s" }, "<C-`>", function()
  require("minimal_terminal").toggle_terminal()
end, { desc = "Toggle Built-in Terminal" })
map("t", "<C-`>", "<C-\\><C-n><cmd>lua _G.toggle_terminal()<cr>", { desc = "Toggle Built-in Terminal" })

-- Duplicate line / selection (Ctrl+Shift+D)
M.duplicate_line_or_selection = function()
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then
    return
  end
  local mode = vim.fn.mode()
  if mode:match("^[vV\22sS\19]") then
    local s = vim.fn.line("v")
    local e = vim.fn.line(".")
    if s <= 0 or e <= 0 then
      s = vim.fn.line("'<")
      e = vim.fn.line("'>")
    end
    if s > e then
      s, e = e, s
    end
    if s <= 0 then
      s = vim.fn.line(".")
      e = s
    end
    local lines = vim.api.nvim_buf_get_lines(buf, s - 1, e, false)
    vim.api.nvim_buf_set_lines(buf, e, e, false, lines)
  else
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
    vim.api.nvim_buf_set_lines(buf, row, row, false, { line })
    pcall(vim.api.nvim_win_set_cursor, 0, { row + 1, col })
  end
end
map({ "i", "n", "v", "s" }, "<C-S-d>", M.duplicate_line_or_selection, { desc = "Duplicate Line or Selection" })

-- Surround with... picker (Ctrl+K S)
M.surround_with = function()
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then
    return
  end
  local pairs_tbl = {
    { "(", ")" },
    { "[", "]" },
    { "{", "}" },
    { "<", ">" },
    { '"', '"' },
    { "'", "'" },
    { "`", "`" },
  }
  local labels = {
    "() Parentheses",
    "[] Brackets",
    "{} Braces",
    "<> Angles",
    '"" Double quotes',
    "'' Single quotes",
    "`` Backticks",
  }

  local mode = vim.fn.mode()
  local sel_range = nil
  local word_range = nil
  if mode:match("^[vV\22sS\19]") then
    local sr, sc, er, ec = get_selection_range(buf, mode)
    if sr and not (sr == er and sc == ec) then
      sel_range = { sr, sc, er, ec }
    end
  end
  if not sel_range then
    local wr, ws, we = find_word_bounds_at_cursor()
    if wr then
      word_range = { wr, ws, we }
    end
  end

  vim.ui.select(labels, { prompt = "Surround with..." }, function(choice, idx)
    if not choice or not idx or not pairs_tbl[idx] then
      return
    end
    if not vim.api.nvim_buf_is_valid(buf) or not is_editable_buffer(buf) then
      return
    end
    local open, close = pairs_tbl[idx][1], pairs_tbl[idx][2]
    if sel_range then
      local sr, sc, er, ec = sel_range[1], sel_range[2], sel_range[3], sel_range[4]
      pcall(vim.api.nvim_buf_set_text, buf, er, ec, er, ec, { close })
      pcall(vim.api.nvim_buf_set_text, buf, sr, sc, sr, sc, { open })
      pcall(vim.api.nvim_win_set_cursor, 0, { er + 1, ec + (sr == er and (#open + #close) or #close) })
    elseif word_range then
      local wr, ws, we = word_range[1], word_range[2], word_range[3]
      local line = vim.api.nvim_buf_get_lines(buf, wr - 1, wr, false)[1] or ""
      local word = line:sub(ws, we)
      pcall(vim.api.nvim_buf_set_text, buf, wr - 1, ws - 1, wr - 1, we, { open .. word .. close })
      pcall(vim.api.nvim_win_set_cursor, 0, { wr, we + #open + #close })
    end
    safe_startinsert(buf)
  end)
end
map({ "n", "x" }, "<C-k>s", M.surround_with, { desc = "Surround With..." })

-- Bookmarks (Ctrl+K Ctrl+B toggle / Ctrl+K b list)
map({ "n", "x" }, "<C-k><C-b>", function()
  if _G.toggle_bookmark then
    _G.toggle_bookmark()
  end
end, { desc = "Toggle Bookmark" })
map({ "n", "x" }, "<C-k>b", function()
  if _G.open_bookmarks_picker then
    _G.open_bookmarks_picker()
  end
end, { desc = "Open Bookmarks" })

-- Multiple Terminal Instances: Alt+N T (or Alt+n+t holding Alt) creates a new terminal & tab
for _, term_new_lhs in ipairs({ "<M-n>t", "<M-n><M-t>", "<M-n>T", "<M-N>t", "<M-N>T", "<M-N><M-t>" }) do
  map({ "i", "n", "v", "s", "t" }, term_new_lhs, get_terminal().new_terminal, { desc = "New Terminal Instance" })
end

-- Kill Active Terminal Instance: Shift+Alt+K kills active/focused terminal instance
map(
  { "i", "n", "v", "s", "t" },
  "<M-K>",
  get_terminal().kill_active_terminal,
  { desc = "Kill Active Terminal Instance" }
)

-- Smart PageDown and PageUp Navigation (VS Code behavior)
map({ "i", "n", "v", "s" }, "<PageDown>", M.smart_page_down, { desc = "Smart Page Down" })
map({ "i", "n", "v", "s" }, "<PageUp>", M.smart_page_up, { desc = "Smart Page Up" })

-- Resize Sidebar / Terminal: Alt+Left / Alt+Right (and Alt+Up / Alt+Down)
map({ "n", "i", "s", "t", "v" }, "<M-Left>", function()
  local t = get_terminal()
  if t.handle_alt_left then
    t.handle_alt_left()
  end
end, { desc = "Shrink Sidebar Width" })
map({ "n", "i", "s", "t", "v" }, "<M-Right>", function()
  local t = get_terminal()
  if t.handle_alt_right then
    t.handle_alt_right()
  end
end, { desc = "Grow Sidebar Width" })

vim.api.nvim_create_user_command("SidebarGrow", function()
  get_terminal().resize_sidebar(2)
end, { desc = "Grow Sidebar Width" })
vim.api.nvim_create_user_command("SidebarShrink", function()
  get_terminal().resize_sidebar(-2)
end, { desc = "Shrink Sidebar Width" })

-- Move Line Above / Below: Alt+Up / Alt+Down (and Resize Terminal in terminal pane)
map(
  { "n", "i", "s", "t", "v" },
  "<M-Up>",
  get_terminal().handle_alt_up,
  { desc = "Move Line Up (or Resize Terminal Up)" }
)
map(
  { "n", "i", "s", "t", "v" },
  "<M-Down>",
  get_terminal().handle_alt_down,
  { desc = "Move Line Down (or Resize Terminal Down)" }
)

-- Copy Line Below / Above (Shift+Alt+Down / Shift+Alt+Up)
map({ "n", "i", "s", "v" }, "<M-S-Down>", get_terminal().copy_line_down, { desc = "Copy Line Below (Duplicate Down)" })
map({ "n", "i", "s", "v" }, "<M-S-Up>", get_terminal().copy_line_up, { desc = "Copy Line Above (Duplicate Up)" })

-- Multi-Cursor & Multi-Select & Multi-Edit (VS Code Parity)
-- NOTE: <C-M-x> and <C-A-x> are the same key in Neovim; register once.
-- Plugin commands only exist after ensure_multicursor() loads the plugin,
-- so every entry point must call it first (bare <cmd> maps errored E492).
map({ "n", "i", "s", "v" }, "<C-M-Down>", function()
  if not is_editable_buffer(0) then
    return
  end
  ensure_multicursor()
  pcall(vim.cmd, "MultipleCursorsAddDown")
end, { desc = "Add Cursor Below" })
map({ "n", "i", "s", "v" }, "<C-M-Up>", function()
  if not is_editable_buffer(0) then
    return
  end
  ensure_multicursor()
  pcall(vim.cmd, "MultipleCursorsAddUp")
end, { desc = "Add Cursor Above" })

map({ "n", "i", "s", "v" }, "<C-d>", M.multicursor_add_next, { desc = "Add Selection to Next Match (Multi-Select)" })
map({ "n", "i", "s", "v" }, "<C-S-l>", M.multicursor_select_all, { desc = "Select All Occurrences (Multi-Edit)" })
map({ "n", "x" }, "<C-k><C-d>", function()
  if not is_editable_buffer(0) then
    return
  end
  ensure_multicursor()
  pcall(vim.cmd, "MultipleCursorsJumpNextMatch")
end, { desc = "Skip Match and Jump to Next" })

-- Alt+Click / Ctrl+Click: Add or remove cursor at mouse position (VS Code parity)
-- Uses the multiple-cursors plugin API directly for reliability.
M.mc_mouse_add_cursor = function()
  ensure_multicursor()
  local m = vim.fn.mode()
  if m == "s" or m == "S" or m == "\19" then
    local seq = vim.api.nvim_replace_termcodes("<C-g><Cmd>lua _G.mc_mouse_add_cursor()<CR>", true, false, true)
    vim.api.nvim_feedkeys(seq, "ni", false)
    return
  end
  local mp = vim.fn.getmousepos()
  if not mp or mp.winid <= 0 or not vim.api.nvim_win_is_valid(mp.winid) then
    return
  end
  local target_buf = vim.api.nvim_win_get_buf(mp.winid)
  local target_bt = vim.bo[target_buf].buftype
  local target_ft = vim.bo[target_buf].filetype
  if target_bt == "terminal" then
    return
  end
  if target_ft == "NvimTree" then
    pcall(vim.api.nvim_set_current_win, mp.winid)
    return
  end
  -- Mirror the <C-M-Up>/<C-M-Down> (AddUp/AddDown) path: operate purely
  -- through the plugin on the click buffer — main cursor, mode and focus
  -- stay put. Two guards the arrow path gets for free:
  -- 1) mc active in a DIFFERENT buffer: deinit cleanly first, else the
  --    click coords land in the old buffer's virtual list (garbage typing).
  -- 2) visual/select mode: collapse selection sync (normal! bypasses the
  --    plugin escape -> deinit), select already routed here via <C-g>.
  local ok_mc, mc_mod = pcall(require, "multiple-cursors")
  if not ok_mc then
    if mp.line > 0 then
      local col = math.max(0, (mp.column or 1) - 1)
      pcall(vim.api.nvim_win_set_cursor, mp.winid, { mp.line, col })
    end
    safe_startinsert(vim.api.nvim_win_get_buf(mp.winid))
    return
  end
  local mc_bufnr, mc_inited = nil, false
  for i = 1, 32 do
    local n, v = debug.getupvalue(mc_mod.deinit, i)
    if not n then
      break
    end
    if n == "bufnr" then
      mc_bufnr = v
    end
    if n == "initialised" then
      mc_inited = (v == true)
    end
  end
  if mc_inited and mc_bufnr and mc_bufnr ~= target_buf then
    local ok_d = pcall(mc_mod.deinit, true)
    if not ok_d then
      mc_force_reset()
    end
  end
  if vim.api.nvim_get_current_win() ~= mp.winid then
    pcall(vim.api.nvim_set_current_win, mp.winid)
  end
  local m2 = vim.fn.mode()
  if m2 == "v" or m2 == "V" or m2 == "\22" then
    pcall(vim.cmd, "normal! \27")
  end
  -- Clamp click column to line end (+1 = after last char, insert-style).
  if mp.line and mp.line >= 1 then
    local buf_line = vim.api.nvim_buf_get_lines(target_buf, mp.line - 1, mp.line, false)[1] or ""
    if mp.column and mp.column > #buf_line + 1 then
      mp.column = #buf_line + 1
    end
  end
  local ok_call = pcall(mc_mod.mouse_add_delete_cursor)
  if not ok_call then
    pcall(mc_mod.deinit, true)
    mc_force_reset()
    pcall(mc_mod.mouse_add_delete_cursor)
  end
  -- The visual collapse above (normal! Esc) lands in Normal mode, and the
  -- ModeChanged snap-back to insert is suppressed while mc is active --
  -- the user would be stranded in Normal with inert virtual cursors
  -- (typing does nothing, Esc does not deinit). In non-modal mode, route
  -- back to Insert through the plugin's n-mode i so typing mirrors again.
  -- Scheduled + mode-checked: queueing "i" immediately can land while the
  -- mode is still Select/Visual (select-guard feedkeys still draining),
  -- where it fires replace-char and inserts a literal "i" per cursor.
  if not get_ui_state().vim_mode_active and vim.fn.mode() == "n" then
    vim.schedule(function()
      if vim.g.minimal_mc_active and vim.fn.mode() == "n" then
        vim.api.nvim_input("i")
      end
    end)
  end
end

local function ctrl_click_goto_definition()
  local ok_m, mp = pcall(vim.fn.getmousepos)
  if not ok_m or not mp or not mp.winid or mp.winid <= 0 or not vim.api.nvim_win_is_valid(mp.winid) then
    return
  end
  local tbuf = vim.api.nvim_win_get_buf(mp.winid)
  if not tbuf or not vim.api.nvim_buf_is_valid(tbuf) then
    return
  end
  local bt = vim.bo[tbuf].buftype
  local ft = vim.bo[tbuf].filetype
  local bname = vim.api.nvim_buf_get_name(tbuf)
  if
    (bt ~= "" and not bname:match("^jdt://"))
    or ft == "NvimTree"
    or ft == "minimal_home"
    or vim.b[tbuf].is_picker
    or vim.b[tbuf].is_homescreen
  then
    return
  end
  local m = vim.fn.mode()
  if m:match("[vVsS\22\19]") then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
  end
  pcall(vim.api.nvim_set_current_win, mp.winid)
  if mp.line and mp.line > 0 then
    local col = math.max(0, (mp.column or 1) - 1)
    pcall(vim.api.nvim_win_set_cursor, mp.winid, { mp.line, col })
  end
  local f = core_utils.fresh()
  if f and f.goto_definition then
    f.goto_definition()
  end
end

map({ "n", "i", "s", "v" }, "<M-LeftMouse>", M.mc_mouse_add_cursor, { desc = "Alt+Click: Add/Remove Cursor" })
map({ "n", "i", "s", "v" }, "<C-LeftMouse>", ctrl_click_goto_definition, { desc = "Ctrl+Click: Go to Definition" })

M.multicursor_visual_ends = function()
  if not is_editable_buffer(0) then
    return
  end
  ensure_multicursor()
  local m = vim.fn.mode()
  if m == "s" or m == "S" or m == "\19" then
    local seq = vim.api.nvim_replace_termcodes("<C-g><Cmd>lua _G._minimal_mc_visual_ends()<CR>", true, false, true)
    vim.api.nvim_feedkeys(seq, "ni", false)
    return
  elseif m == "v" or m == "V" then
    normalize_to_inclusive_visual()
  end
  vim.g.minimal_mc_active = true
  pcall(vim.cmd, "MultipleCursorsAddVisualArea")
end
_G._minimal_mc_visual_ends = M.multicursor_visual_ends

map({ "n", "v", "s", "x" }, "<M-S-i>", M.multicursor_visual_ends, { desc = "Add Cursors to Ends of Selected Lines" })

-- Vim Relative Line Jumping (Alt+k / Alt+j) & Go to Line (Ctrl+G / Alt+G)
map({ "i", "n", "v", "s" }, "<M-k>", function()
  get_pickers().relative_jump("up")
end, { desc = "Jump Relative Lines Up" })
map({ "i", "n", "v", "s" }, "<M-j>", function()
  get_pickers().relative_jump("down")
end, { desc = "Jump Relative Lines Down" })
map({ "i", "n", "v", "s" }, "<C-g>", get_pickers().goto_line, { desc = "Go to Line or Relative Jump" })
map({ "i", "n", "v", "s" }, "<M-g>", get_pickers().goto_line, { desc = "Go to Line or Relative Jump" })

-- Tab Navigation: Ctrl+PageDown / Ctrl+PageUp (plus Ctrl+Tab / Ctrl+Shift+Tab)
-- When inside integrated terminal, toggles terminal instances; when inside editor, toggles editor file tabs!
local function tab_next_ctx()
  local tw = get_terminal().get_term_win and get_terminal().get_term_win()
  if vim.bo.buftype == "terminal" or (tw and vim.api.nvim_get_current_win() == tw) then
    get_terminal().term_next()
  else
    get_chrome().tab_next()
  end
end
local function tab_prev_ctx()
  local tw = get_terminal().get_term_win and get_terminal().get_term_win()
  if vim.bo.buftype == "terminal" or (tw and vim.api.nvim_get_current_win() == tw) then
    get_terminal().term_prev()
  else
    get_chrome().tab_prev()
  end
end
map({ "i", "n", "v", "s", "t" }, "<C-PageDown>", tab_next_ctx, { desc = "Next Tab (Editor or Terminal)" })
map({ "i", "n", "v", "s", "t" }, "<C-PageUp>", tab_prev_ctx, { desc = "Previous Tab (Editor or Terminal)" })
map({ "i", "n", "v", "s", "t" }, "<C-Tab>", tab_next_ctx, { desc = "Next Tab (Editor or Terminal)" })
map({ "i", "n", "v", "s", "t" }, "<C-S-Tab>", tab_prev_ctx, { desc = "Previous Tab (Editor or Terminal)" })

-- Tab Position Reordering (VS Code style: Ctrl+Shift+PageUp/Down)
map({ "i", "n", "v", "s", "t" }, "<C-S-PageUp>", function()
  local c = get_chrome()
  if c.move_tab_left then
    c.move_tab_left()
  end
end, { desc = "Move Tab Left" })
map({ "i", "n", "v", "s", "t" }, "<C-S-PageDown>", function()
  local c = get_chrome()
  if c.move_tab_right then
    c.move_tab_right()
  end
end, { desc = "Move Tab Right" })

-- Terminal paste in terminal mode
map("t", "<C-v>", '<C-\\><C-n>"+pi', { desc = "Paste into Terminal" })

-- Jump to Visual Tab 1-9 (Alt+1 through Alt+9)
for i = 1, 9 do
  local function go_tab_i()
    local ok, bl = pcall(require, "bufferline")
    if ok and bl.go_to then
      bl.go_to(i)
      safe_startinsert(0)
      return
    end
    local bufs = core_utils.get_listed_editor_bufs and core_utils.get_listed_editor_bufs() or {}
    if bufs[i] and vim.api.nvim_buf_is_valid(bufs[i]) then
      local ed = core_utils.find_editor_win and core_utils.find_editor_win()
      if ed then
        vim.api.nvim_set_current_win(ed)
      end
      pcall(vim.api.nvim_set_current_buf, bufs[i])
      safe_startinsert(bufs[i])
    end
  end
  map({ "i", "n", "v", "s", "t" }, "<M-" .. i .. ">", go_tab_i, { desc = "Go to Tab " .. i })
end

-- Safe Quit (Ctrl+Q): Autosave named files, guard unsaved untitled files, and stop terminal jobs cleanly
M.quit_minimal = function(force)
  if vim.g.minimal_mc_active and M.handle_escape then
    pcall(M.handle_escape)
  end
  get_terminal().autosave_all_modified()
  if not force then
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if get_chrome().is_unnamed_unsaved(b) then
        if get_chrome().minimal_confirm then
          get_chrome().minimal_confirm({
            title = "Unsaved File",
            message = "An untitled file has unsaved changes.",
            choices = {
              { label = "Save As...", key = "s", hl = "DiagnosticOk" },
              { label = "Discard & Quit", key = "d", hl = "DiagnosticError" },
              { label = "Cancel", key = "c", hl = "Comment" },
            },
            default_idx = 1,
          }, function(idx)
            if idx == 1 then
              if core_utils.save_file_as then
                core_utils.save_file_as(b)
              end
            elseif idx == 2 then
              M.quit_minimal(true)
            end
          end)
        else
          vim.notify("Save or close this file first", vim.log.levels.WARN)
        end
        return
      end
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "terminal" then
      local chan = vim.bo[b].channel
      if chan and chan > 0 then
        pcall(vim.fn.jobstop, chan)
      end
    end
  end
  vim.g.minimal_is_quitting = true
  pcall(vim.cmd, "qa!")
end

-- Close File (Ctrl+Shift+W) & Quit (Ctrl+Q)
-- Normal mode: <C-w> is the native window prefix again (h, j, k, l, arrows, s, v, c, o, =).
-- Insert/Visual/Select modes and \bd close the active file.
map({ "i", "v", "s" }, "<C-w>", function()
  get_chrome().close_buffer()
end, { desc = "Close Active File" })
map("n", "<C-w>", function()
  local buf = vim.api.nvim_get_current_buf()
  local ft = vim.bo[buf].filetype
  if ft == "minimal_home" or vim.b[buf].is_homescreen or ft == "NvimTree" then
    return ""
  end
  local vs = get_ui_state()
  local vim_now = (vs and ((vs.vim_mode_activeNow and vs.vim_mode_activeNow()) or vs.vim_mode_active))
    or (_G.vim_mode_active == true)
  if not (get_prefs().prefs and get_prefs().prefs.modalVimMode) or not vim_now then
    vim.schedule(function()
      get_chrome().close_buffer()
    end)
    return ""
  end
  return "<C-w>"
end, { expr = true, replace_keycodes = true, desc = "Close Active File / Window Prefix" })
map({ "i", "n", "v", "s" }, "<Bslash>bd", function()
  get_chrome().close_buffer()
end, { desc = "Close Active File" })

-- Split View Keys (\v*, Ctrl+Alt+Arrows resize, ]d/[d problems)
local function win_cmd(c)
  local win = vim.api.nvim_get_current_win()
  if not win or vim.api.nvim_win_get_config(win).relative ~= "" then
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].buftype ~= "" or vim.bo[buf].filetype == "minimal_home" or vim.bo[buf].filetype == "NvimTree" then
    return
  end
  pcall(vim.cmd, "silent! " .. c)
end
-- After a split the new window holds a duplicate of the current buffer
-- (stock vim vsplit). Offer a file for it instead: the file picker opens in
-- the fresh split, and Esc keeps the duplicate for side-by-side viewing.
M.offer_file_for_split = function()
  vim.schedule(function()
    if vim.g.minimal_is_quitting or vim.fn.getcmdwintype() ~= "" then return end
    local cu = require("minimal_core_utils")
    if cu.open_file_finder then
      cu.open_file_finder("", { title = " Open File in Split (Esc = keep current) " })
    end
  end)
end
M.split_right = function()
  win_cmd("rightbelow vsplit")
  M.offer_file_for_split()
end
M.split_below = function()
  win_cmd("rightbelow split")
  M.offer_file_for_split()
end
M.close_split = function()
  if #vim.api.nvim_list_wins() <= 1 then
    vim.notify("One split left", vim.log.levels.INFO)
    return
  end
  win_cmd("close")
end
M.window_only = function()
  win_cmd("only")
end
M.window_equalize = function()
  -- Release stale winfixwidth/winfixheight on normal editor splits so wincmd =
  -- actually equalizes them, while keeping sidebar/terminal dimensions pinned.
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_is_valid(w) then
      local cfg = vim.api.nvim_win_get_config(w)
      if cfg.relative == "" then
        local b = vim.api.nvim_win_get_buf(w)
        if b and vim.api.nvim_buf_is_valid(b) then
          local ft = vim.bo[b].filetype
          local bt = vim.bo[b].buftype
          if ft == "NvimTree" then
            pcall(function() vim.wo[w].winfixwidth = true end)
          elseif bt == "terminal" then
            pcall(function() vim.wo[w].winfixheight = true end)
          elseif bt == "" then
            pcall(function()
              vim.wo[w].winfixwidth = false
              vim.wo[w].winfixheight = false
            end)
          end
        end
      end
    end
  end
  pcall(vim.cmd, "silent! wincmd =")
end
M.next_diagnostic = function()
  if vim.diagnostic and vim.diagnostic.jump then
    pcall(function()
      vim.diagnostic.jump({ count = 1, float = true })
    end)
  elseif vim.diagnostic and vim.diagnostic.goto_next then
    pcall(function()
      vim.diagnostic.goto_next({ float = true })
    end)
  end
end
M.prev_diagnostic = function()
  if vim.diagnostic and vim.diagnostic.jump then
    pcall(function()
      vim.diagnostic.jump({ count = -1, float = true })
    end)
  elseif vim.diagnostic and vim.diagnostic.goto_prev then
    pcall(function()
      vim.diagnostic.goto_prev({ float = true })
    end)
  end
end
-- Split chords use backslash directly (see direct <Bslash> maps below).
-- Removed <Bslash>vs/hs/vc/vo to avoid duplicate keybinds in the control panel.
-- Direct backslash chords (do not rely on <Bslash> -> <Space> remap,
-- which may not chain with the leader timeout). Work in both normal and
-- insert mode so they are usable without fighting enforce_buffer_mode.
for _, _m in ipairs({ "n", "i" }) do
  map(_m, "<Bslash>vs", function()
    vim.cmd("stopinsert")
    M.split_right()
  end, { desc = "Split Right", nowait = true })
  map(_m, "<Bslash>hs", function()
    vim.cmd("stopinsert")
    M.split_below()
  end, { desc = "Split Below", nowait = true })
  map(_m, "<Bslash>vc", function()
    vim.cmd("stopinsert")
    M.close_split()
  end, { desc = "Close Split", nowait = true })
  map(_m, "<Bslash>vo", function()
    vim.cmd("stopinsert")
    M.window_only()
  end, { desc = "Only This Split", nowait = true })
  map(_m, "<Bslash>ve", function()
    vim.cmd("stopinsert")
    M.window_equalize()
  end, { desc = "Equalize Splits", nowait = true })
end
map("n", "<Bslash>v", function() end, { desc = "Leader prefix (no-op)", nowait = false })
map("n", "<Bslash>vH", function()
  win_cmd("wincmd H")
end, { desc = "Move Split Far Left" })
map("n", "<Bslash>vJ", function()
  win_cmd("wincmd J")
end, { desc = "Move Split Far Below" })
map("n", "<Bslash>vK", function()
  win_cmd("wincmd K")
end, { desc = "Move Split Far Above" })
map("n", "<Bslash>vL", function()
  win_cmd("wincmd L")
end, { desc = "Move Split Far Right" })
map("n", "<C-A-Left>", function()
  pcall(vim.cmd, "silent! vertical resize -2")
end, { desc = "Shrink Split Width" })
map("n", "<C-A-Right>", function()
  pcall(vim.cmd, "silent! vertical resize +2")
end, { desc = "Grow Split Width" })
map("n", "]d", function()
  M.next_diagnostic()
end, { desc = "Next Problem" })
map("n", "[d", function()
  M.prev_diagnostic()
end, { desc = "Previous Problem" })
vim.api.nvim_create_user_command("SplitRight", function()
  M.split_right()
end, {})
vim.api.nvim_create_user_command("SplitBelow", function()
  M.split_below()
end, {})
vim.api.nvim_create_user_command("CloseSplit", function()
  M.close_split()
end, {})
vim.api.nvim_create_user_command("WindowOnly", function()
  M.window_only()
end, {})
vim.api.nvim_create_user_command("WindowEqualize", function()
  M.window_equalize()
end, {})
vim.api.nvim_create_user_command("NextProblem", function()
  M.next_diagnostic()
end, {})
vim.api.nvim_create_user_command("PrevProblem", function()
  M.prev_diagnostic()
end, {})
map({ "i", "n", "v", "s", "t" }, "<C-q>", M.quit_minimal, { desc = "Quit Notepad" })

local function collect_dismissible_floats()
  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_is_valid(cur_win) and vim.api.nvim_win_get_buf(cur_win) or nil
  local cur_is_modal = cur_buf
    and vim.api.nvim_buf_is_valid(cur_buf)
    and (vim.b[cur_buf].is_picker or vim.b[cur_buf].is_renaming)
  if cur_is_modal or get_ui_state().active_menu_close_fn ~= nil then
    return {}
  end

  local wins = {}
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) and w ~= cur_win then
      local cfg = vim.api.nvim_win_get_config(w)
      if cfg and cfg.relative and cfg.relative ~= "" then
        local wbuf = vim.api.nvim_win_get_buf(w)
        local wft = vim.api.nvim_buf_is_valid(wbuf) and vim.bo[wbuf].filetype or ""
        local is_protected = vim.b[wbuf].is_toast
          or vim.b[wbuf].is_spotlight_dimmer
          or vim.b[wbuf].is_picker
          or vim.b[wbuf].is_renaming
          or wft == "color-picker"
        if not is_protected then
          table.insert(wins, w)
        end
      end
    end
  end
  return wins
end

M.dismiss_active_popups = function()
  local pum_open = (vim.fn.pumvisible() == 1)
  local float_wins = collect_dismissible_floats()
  local dismissed = pum_open or (#float_wins > 0)

  if not dismissed then
    return false
  end

  -- Schedule closure so calling from an expr=true keymap never hits Neovim
  -- textlock (E565).
  vim.schedule(function()
    if vim.fn.pumvisible() == 1 then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-e>", true, false, true), "ni", false)
    end

    for _, w in ipairs(collect_dismissible_floats()) do
      pcall(vim.api.nvim_win_close, w, true)
    end
  end)

  return true
end

M.handle_escape = function()
  local dismissed = M.dismiss_active_popups()
  clear_multicursor_state()
  local m = vim.fn.mode()
  if m:match("[vVsS\x16\x13]") then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
  end
  if not dismissed then
    vim.cmd("nohlsearch")
  end
  if not vim.fn.mode():match("^i") then
    safe_startinsert(0)
  end
end

-- Smart Escape:
--   - When Modal Vim Mode is OFF: clears popups/multi-cursors/selection and stays in Insert Mode.
--   - When Modal Vim Mode is ON:
--       1. Dismisses open completion/popups/multi-cursors/selection first (keeping current mode).
--       2. Otherwise toggles between Insert mode <-> Normal mode.
M.smart_escape = function()
  if not (get_prefs().prefs and get_prefs().prefs.modalVimMode) then
    M.handle_escape()
    return
  end

  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_get_current_buf()
  local cur_ft = vim.bo[cur_buf].filetype
  local wcfg = vim.api.nvim_win_get_config(cur_win)
  if wcfg and wcfg.relative and wcfg.relative ~= "" and not vim.b[cur_buf].is_toast then
    local close_fn = get_ui_state().active_menu_close_fn
    if type(close_fn) == "function" then
      pcall(close_fn)
    else
      pcall(vim.api.nvim_win_close, cur_win, true)
    end
    return
  end
  if
    vim.bo[cur_buf].buftype ~= ""
    or cur_ft == "NvimTree"
    or cur_ft == "minimal_home"
    or vim.b[cur_buf].is_homescreen
    or vim.b[cur_buf].is_picker
    or vim.b[cur_buf].is_renaming
  then
    return
  end

  if package.loaded["cmp"] then
    local ok_cmp, cmp = pcall(require, "cmp")
    if ok_cmp and cmp.visible and cmp.visible() then
      pcall(cmp.abort)
      return
    end
  end

  if M.dismiss_active_popups() then
    return
  end

  if vim.g.minimal_mc_active then
    M.handle_escape()
    return
  end

  local m = vim.fn.mode()
  if m:match("[vVsS\x16\x13]") then
    if get_ui_state().vim_mode_active and m:match("[vV\x16]") then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
    else
      M.handle_escape()
    end
    return
  end

  if m:match("^i") then
    if get_ui_state().set_vim_mode then
      get_ui_state().set_vim_mode(true)
    else
      pcall(vim.cmd, "stopinsert")
    end
    return
  end

  -- Already in Normal mode with nothing open: clear search highlight and return to Insert mode.
  pcall(vim.cmd, "nohlsearch")
  if get_ui_state().set_vim_mode then
    get_ui_state().set_vim_mode(false)
  else
    pcall(vim.cmd, "startinsert")
  end
end

map({ "i", "s", "x", "n" }, "<Esc>", M.smart_escape, { desc = "Smart Escape (Dismiss Popups / Enter Normal Mode)" })

-- Plain <LeftMouse> press: keep native handling (cursor positioning and
-- the drag-select anchor) by returning the key expr-style, and defer the
-- multi-cursor collapse to a scheduled callback so it runs after the
-- native press. A consuming callback map (the old plugin custom map)
-- never starts a core drag anchor, so drag-select after Alt+Click/Ctrl+D
-- silently did nothing.
local function mc_collapse_on_click_schedule(target_buf)
  if not vim.g.minimal_mc_active then
    return
  end
  if target_buf and vim.api.nvim_buf_is_valid(target_buf) and vim.bo[target_buf].filetype == "NvimTree" then
    return
  end
  vim.schedule(function()
    if vim.g.minimal_mc_active then
      clear_multicursor_state()
    end
  end)
end

-- Track mouse drag globally so a click-and-drag selection is not cancelled
-- by the scheduled startinsert below.
_G._minimal_drag_happened = false
map({ "n", "i", "v", "x", "s" }, "<LeftDrag>", function()
  _G._minimal_drag_happened = true
  return "<LeftDrag>"
end, { expr = true, replace_keycodes = true, silent = true, desc = "Mouse drag (native)" })


map("n", "<LeftMouse>", function()
  _G._minimal_drag_happened = false
  local cur_bt = vim.bo.buftype
  local mp = vim.fn.getmousepos()
  local target_win = (mp and mp.winid and mp.winid > 0 and vim.api.nvim_win_is_valid(mp.winid)) and mp.winid or nil
  local target_buf = target_win and vim.api.nvim_win_get_buf(target_win) or nil
  mc_collapse_on_click_schedule(target_buf)
  if cur_bt == "terminal" or (target_buf and vim.bo[target_buf].buftype == "terminal") then
    return "<LeftMouse>"
  end
  if target_buf and not get_ui_state().vim_mode_active then
    local target_ft = vim.bo[target_buf].filetype
    if
      vim.bo[target_buf].buftype == ""
      and target_ft ~= "NvimTree"
      and target_ft ~= "minimal_home"
      and not vim.b[target_buf].is_homescreen
    then
      vim.defer_fn(function()
        if _G._minimal_drag_happened then
          return
        end
        if get_ui_state().vim_mode_active then
          return
        end
        local m = vim.fn.mode()
        if m:match("[vVsS\22\19]") then
          return
        end
        local cb = vim.api.nvim_get_current_buf()
        local cft = vim.api.nvim_buf_is_valid(cb) and vim.bo[cb].filetype or ""
        if
          vim.bo[cb].buftype == ""
          and vim.bo[cb].modifiable
          and not vim.bo[cb].readonly
          and cft ~= "NvimTree"
          and cft ~= "minimal_home"
          and not vim.b[cb].is_homescreen
        then
          pcall(vim.cmd, "startinsert")
        end
      end, 20)
    end
  end
  return "<LeftMouse>"
end, { expr = true, replace_keycodes = true, desc = "Click and Start Typing" })

map("i", "<LeftMouse>", function()
  local mp = vim.fn.getmousepos()
  local target_buf = (mp and mp.winid and mp.winid > 0 and vim.api.nvim_win_is_valid(mp.winid))
      and vim.api.nvim_win_get_buf(mp.winid)
    or nil
  mc_collapse_on_click_schedule(target_buf)
  return "<LeftMouse>"
end, { expr = true, replace_keycodes = true, desc = "Click (native; collapses multi-cursor)" })

map({ "x", "s" }, "<LeftMouse>", function()
  local mp = vim.fn.getmousepos()
  local target_buf = (mp and mp.winid and mp.winid > 0 and vim.api.nvim_win_is_valid(mp.winid))
      and vim.api.nvim_win_get_buf(mp.winid)
    or nil
  mc_collapse_on_click_schedule(target_buf)
  return "<LeftMouse>"
end, { expr = true, replace_keycodes = true, desc = "Click (native; collapses multi-cursor)" })

-- Disable colon command line access (unless Modal Vim Mode is enabled)
if not (get_prefs().prefs and get_prefs().prefs.modalVimMode) then
  map("n", ":", function()
    safe_startinsert(0)
  end)
end

-- Toggle Vim Normal mode command (works regardless of modalVimMode setting)
vim.api.nvim_create_user_command("ModalVimToggle", function()
  if get_ui_state().toggle_vim_mode then
    get_ui_state().toggle_vim_mode()
  end
end, { desc = "Toggle Vim Mode" })
vim.api.nvim_create_user_command("MinimalVimMode", function()
  if get_ui_state().toggle_vim_mode then
    get_ui_state().toggle_vim_mode()
  end
end, { desc = "Toggle Vim Mode" })
-- Toggle Vim Normal mode (only active when Modal Vim Mode is enabled in Settings)
map({ "i", "n", "v", "s" }, "<M-;>", function()
  if get_ui_state().toggle_vim_mode then
    get_ui_state().toggle_vim_mode()
  end
end, { desc = "Toggle Vim Mode" })
map({ "i", "n", "v", "s" }, "<A-;>", function()
  if get_ui_state().toggle_vim_mode then
    get_ui_state().toggle_vim_mode()
  end
end, { desc = "Toggle Vim Mode" })

-- =============================================================================
-- EXHAUSTIVE KEYBOARD SAFETY FOR 15.6" LAPTOPS (deferred after first paint)
-- =============================================================================
vim.defer_fn(function()
  local function block_if_unmapped(modes, lhs)
    for _, m in ipairs(modes) do
      local existing = vim.fn.maparg(lhs, m, false, true)
      if not existing or next(existing) == nil then
        map(m, lhs, "<nop>", { desc = "Blocked Unassigned Key", silent = true })
      end
    end
  end

  local all_edit_modes = { "i", "s", "n", "v" }
  if get_prefs().prefs and get_prefs().prefs.modalVimMode then
    -- In modal Vim mode, don't block keys; let Neovim/Vim handle them.
    all_edit_modes = {}
  end

  -- 1. Block unassigned Ctrl keys so they never output digraphs, registers, or control characters
  --    (Never touch <C-h>=BS/Replace, <C-i>=Tab, <C-m>=CR, <C-[>=Esc/Unindent, <C-p>=QuickOpen, <C-\>=Split)
  local unassigned_ctrl = {
    "<C-l>",
    "<C-r>",
    "<C-t>",
    "<C-^>",
    "<C-@>",
  }
  for _, k in ipairs(unassigned_ctrl) do
    block_if_unmapped(all_edit_modes, k)
  end
  -- Always block register/null-byte Insert/Select prompts so stray Ctrl+R/Ctrl+@ never swallow <Cmd> feedkeys callbacks
  for _, k in ipairs({ "<C-r>", "<C-^>", "<C-@>" }) do
    block_if_unmapped({ "i", "s" }, k)
  end
  block_if_unmapped({ "s", "n", "v" }, "<C-Space>")
  map("i", "<S-Space>", " ", { desc = "Shift+Space Inserts Space", silent = true })
  map("s", "<S-Space>", "<nop>", { desc = "Blocked Shift+Space in Select", silent = true })

  -- 2. Prevent Insert key from ever entering Replace mode (-- REPLACE --)
  map({ "i", "n", "v", "s" }, "<Insert>", function()
    safe_startinsert(0)
  end, { desc = "Prevent Replace Mode" })
  map({ "i", "n", "v", "s" }, "<S-Insert>", safe_shift_insert_paste, { desc = "Paste from Clipboard" })

  -- 3. Block unassigned F-keys (F1-F12 hardware range, plus F13-F24 some
  -- keyboards emit). Anything already mapped (F2 rename, F11 zen) is kept.
  -- Use all_edit_modes like main: with modalVimMode enabled that list is
  -- empty, so ~288 <nop> maps are not created. The extra maps only slowed
  -- key lookups (typing lag) in backup.
  for i = 1, 24 do
    block_if_unmapped(all_edit_modes, "<F" .. i .. ">")
  end
  for i = 1, 12 do
    block_if_unmapped(all_edit_modes, "<S-F" .. i .. ">")
    block_if_unmapped(all_edit_modes, "<C-F" .. i .. ">")
    block_if_unmapped(all_edit_modes, "<M-F" .. i .. ">")
    block_if_unmapped(all_edit_modes, "<C-S-F" .. i .. ">")
  end

  -- 4. NOTE: the exhaustive modifier+letter/digit/symbol <nop> matrix
  -- (~2,000 global maps) was removed. It bloated Neovim's keymap table,
  -- slowed nvim-cmp's InsertEnter map scan, and cluttered the keybinding
  -- editor, while only guarding against exotic stray chords. Unmapped
  -- modified keys now fall through to Neovim defaults (no-op in normal
  -- mode); the genuinely harmful Insert-mode cases (<C-r>, <C-@>, <C-Space>)
  -- remain blocked above.

  -- 5. Standardize 15.6" Laptop Numpad keys (Both NumLock ON and NumLock OFF)
  local numpad_keys = {
    ["<k0>"] = "0",
    ["<k1>"] = "1",
    ["<k2>"] = "2",
    ["<k3>"] = "3",
    ["<k4>"] = "4",
    ["<k5>"] = "5",
    ["<k6>"] = "6",
    ["<k7>"] = "7",
    ["<k8>"] = "8",
    ["<k9>"] = "9",
    ["<kPlus>"] = "+",
    ["<kMinus>"] = "-",
    ["<kMultiply>"] = "*",
    ["<kDivide>"] = "/",
    ["<kPoint>"] = ".",
    ["<kEnter>"] = "<CR>",
  }
  for k, v in pairs(numpad_keys) do
    map({ "i", "c", "s" }, k, v)
    map("n", k, function()
      if safe_startinsert(0) then
        vim.api.nvim_feedkeys(v, "m", false)
      end
    end)
  end

  -- NumLock OFF navigation keys on full 15.6" keypad
  map({ "i", "n", "s" }, "<kHome>", "<Home>")
  map({ "i", "n", "s" }, "<kEnd>", "<End>")
  map({ "i", "n", "s" }, "<kPageUp>", "<PageUp>")
  map({ "i", "n", "s" }, "<kPageDown>", "<PageDown>")
  map({ "i", "n", "s" }, "<kLeft>", "<Left>")
  map({ "i", "n", "s" }, "<kRight>", "<Right>")
  map({ "i", "n", "s" }, "<kUp>", "<Up>")
  map({ "i", "n", "s" }, "<kDown>", "<Down>")
  map({ "i", "n", "v", "s" }, "<kInsert>", function()
    safe_startinsert(0)
  end)
  map({ "i", "n", "s" }, "<kDel>", "<Del>")
  map({ "i", "n", "v", "s" }, "<kOrigin>", "<nop>")

  -- 6. Neutralize stray hardware and laptop media keys (only valid Vim keycodes)
  local stray_hardware_keys = { "<Help>", "<Undo>" }
  for _, hk in ipairs(stray_hardware_keys) do
    map({ "i", "n", "v", "s" }, hk, "<nop>")
  end
end, 200)

-- 7. Smooth Scroll Navigation on Ctrl+Up / Ctrl+Down (mode-safe: never inserts ^O or breaks selection)
map("i", "<C-Up>", "<C-o><C-y>", { desc = "Scroll Viewport Up" })
map("i", "<C-Down>", "<C-o><C-e>", { desc = "Scroll Viewport Down" })
map({ "n", "v" }, "<C-Up>", "<C-y>", { desc = "Scroll Viewport Up" })
map({ "n", "v" }, "<C-Down>", "<C-e>", { desc = "Scroll Viewport Down" })
map("s", "<C-Up>", "<C-g><C-y><C-g>", { desc = "Scroll Viewport Up" })
map("s", "<C-Down>", "<C-g><C-e><C-g>", { desc = "Scroll Viewport Down" })

-- Keyboard Shortcuts command aliases (use the curated Shortcuts Panel from minimal_pickers)
vim.api.nvim_create_user_command("Keybindings", function()
  if get_pickers().open_keybindings_panel then
    get_pickers().open_keybindings_panel()
  end
end, {})
vim.api.nvim_create_user_command("MinimalKeybinds", function()
  if get_pickers().open_keybindings_panel then
    get_pickers().open_keybindings_panel()
  end
end, {})

-- Apply fallback auto-pairs if nvim-autopairs is unavailable
pcall(_fallback_autopairs_setup)

-- =============================================================================
-- KEYBINDINGS EDITOR (view + rebind + persist + conflicts + reset)
-- =============================================================================
local overrides_file = vim.fn.stdpath("state") .. "/keybind_overrides.json"
M.keybind_overrides = M.keybind_overrides or {}
local _kb_orig_actions = {}

local function kb_find_map(mode, lhs)
  local norm = vim.api.nvim_replace_termcodes(lhs, true, true, true)
  for _, km in ipairs(vim.api.nvim_get_keymap(mode)) do
    if km.lhs == lhs or vim.api.nvim_replace_termcodes(km.lhs or "", true, true, true) == norm then
      return km
    end
  end
  return nil
end

local function load_keybind_overrides()
  local f = io.open(overrides_file, "r")
  if not f then
    M.keybind_overrides = {}
    return
  end
  local content = f:read("*a")
  f:close()
  local ok, data = pcall(vim.fn.json_decode, content)
  if ok and type(data) == "table" then
    M.keybind_overrides = data
  else
    M.keybind_overrides = {}
  end
end

local function save_keybind_overrides()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(overrides_file, ":p:h"), "p")
  local f = io.open(overrides_file, "w")
  if f then
    f:write(vim.fn.json_encode(M.keybind_overrides))
    f:close()
  end
end

M.apply_keybind_overrides = function()
  load_keybind_overrides()
  for _, o in ipairs(M.keybind_overrides or {}) do
    if o.mode and o.new_lhs and o.new_lhs ~= "" then
      local orig_km = o.old_lhs and kb_find_map(o.mode, o.old_lhs) or nil
      local action = (orig_km and (orig_km.callback or (orig_km.rhs and orig_km.rhs ~= "" and orig_km.rhs)))
        or (o.rhs and o.rhs ~= "" and o.rhs)
        or _kb_orig_actions[o.mode .. "\0" .. (o.old_lhs or "")]
      if action then
        if o.old_lhs and o.old_lhs ~= "" then
          _kb_orig_actions[o.mode .. "\0" .. o.old_lhs] = action
          pcall(vim.keymap.del, o.mode, o.old_lhs)
        end
        local opts = {
          desc = o.desc or (orig_km and orig_km.desc) or "User Override",
          silent = true,
          expr = orig_km and orig_km.expr == 1 or false,
          replace_keycodes = orig_km and orig_km.replace_keycodes == 1 or false,
        }
        pcall(vim.keymap.set, o.mode, o.new_lhs, action, opts)
      end
    end
  end
end

M.open_keybindings_editor = function()
  load_keybind_overrides()
  local modes = { "n", "i", "v", "x", "s", "o", "t", "c" }
  local entries = {}
  local seen = {}
  for _, m in ipairs(modes) do
    for _, km in ipairs(vim.api.nvim_get_keymap(m)) do
      local desc = km.desc or ""
      local lhs = km.lhs or ""
      local rhs = km.rhs or ""
      if desc ~= "" and lhs ~= "" and (rhs ~= "" or km.callback ~= nil) then
        local key = m .. "\0" .. lhs
        if not seen[key] then
          seen[key] = true
          if not _kb_orig_actions[key] then
            _kb_orig_actions[key] = km.callback or rhs
          end
          table.insert(entries, {
            mode = m,
            lhs = lhs,
            rhs = rhs,
            callback = km.callback,
            expr = (km.expr == 1),
            replace_keycodes = (km.replace_keycodes == 1),
            desc = desc,
          })
        end
      end
    end
  end
  table.sort(entries, function(a, b)
    if a.desc ~= b.desc then
      return a.desc:lower() < b.desc:lower()
    end
    if a.mode ~= b.mode then
      return a.mode < b.mode
    end
    return a.lhs < b.lhs
  end)

  -- build all_items for the shortcuts-style search
  local all_items = {}
  for _, e in ipairs(entries) do
    local overridden = false
    for _, ov in ipairs(M.keybind_overrides or {}) do
      if ov.mode == e.mode and ov.new_lhs == e.lhs then
        overridden = true
        break
      end
    end
    table.insert(all_items, {
      key = e.lhs,
      desc = e.desc,
      cat = (overridden and "EDITED" or e.mode:upper()),
      entry = e,
      overridden = overridden,
    })
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(120, math.max(90, ui.width - 6))
  local height = math.min(24, math.max(10, ui.height - 6))
  local row = math.max(1, math.floor((ui.height - height) / 3))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = " Keybindings Editor (Enter/Tab=edit, Ctrl+R=reset) ",
    title_pos = "center",
    zindex = 55,
  })

  vim.cmd("stopinsert")
  vim.wo[win].cursorline = true
  vim.wo[win].wrap = false
  vim.wo[win].sidescrolloff = 0
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  if get_chrome().style_minimal_float_win then
    get_chrome().style_minimal_float_win(win)
  else
    pcall(function()
      vim.wo[win].winblend = 6
    end)
  end
  local sel_bg = (vim.o.background == "light") and "#7aaee8" or "#3e4451"
  pcall(vim.api.nvim_set_hl, 0, "KeybindRowSel", { bg = sel_bg, blend = 0 })

  local index_map = {}
  local active_idx = 1
  local last_matches = {}
  local function close_panel()
    get_ui_state().clear_active_menu(close_panel)
    local ok_ui, ui_mod = pcall(require, "minimal_ui")
    if ok_ui and ui_mod and ui_mod.animate_close_window then
      ui_mod.animate_close_window(win)
    else
      pcall(vim.api.nvim_win_close, win, true)
    end
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
    local cb = vim.api.nvim_get_current_buf()
    if
      cb
      and vim.api.nvim_buf_is_valid(cb)
      and vim.bo[cb].buftype == ""
      and vim.bo[cb].modifiable
      and not vim.bo[cb].readonly
      and vim.bo[cb].filetype ~= "minimal_home"
      and not vim.b[cb].is_homescreen
    then
      pcall(vim.cmd, "startinsert")
    end
  end
  get_ui_state().register_active_menu(close_panel, win)

  local sb
  local function render()
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local query = sb and sb.get_text() or ""
    local ql = query:lower()
    local lines = {}
    local hl_ops = {}

    local ok_u, ui_m = pcall(require, "minimal_ui")
    if ok_u and ui_m and ui_m.apply_float_gradient_hls then
      ui_m.apply_float_gradient_hls()
    end
    local search_line = sb and sb.get_display_line("  / ", "Filter keybindings...") or "  / ▏"
    table.insert(lines, search_line)
    table.insert(lines, "")
    table.insert(hl_ops, { group = "FolderPickerSearch", line = 0, s = 0, e = 4 })

    local matches = {}
    for _, it in ipairs(all_items) do
      if
        ql == ""
        or it.key:lower():find(ql, 1, true)
        or it.desc:lower():find(ql, 1, true)
        or (it.cat and it.cat:lower():find(ql, 1, true))
      then
        table.insert(matches, it)
      end
    end

    if active_idx == nil or active_idx < 1 then
      active_idx = 1
    end
    last_matches = matches
    if active_idx > #matches and #matches > 0 then
      active_idx = #matches
    end
    local active_entry = (#matches > 0) and matches[active_idx] or nil
    if #matches == 0 then
      table.insert(lines, "   No matching keybindings")
    else
      local inner_w = width - 6
      local key_col_w = 24
      for idx_m, it in ipairs(matches) do
        local key_str = it.key
        if #key_str > key_col_w - 1 then
          key_str = key_str:sub(1, key_col_w - 1)
        end
        local cat_str = (it.cat or "")
        if #cat_str > 12 then
          cat_str = cat_str:sub(1, 12)
        end
        local desc_max = math.max(12, inner_w - key_col_w - #cat_str - 2)
        local desc_str = it.desc
        if #desc_str > desc_max then
          desc_str = desc_str:sub(1, desc_max - 2) .. ".."
        end
        local prefix = "  "
        local left = prefix .. key_str .. string.rep(" ", math.max(1, key_col_w - #key_str)) .. desc_str
        local r_gap = math.max(1, width - 4 - #left - #cat_str)
        local row_line = left .. string.rep(" ", r_gap) .. cat_str
        table.insert(lines, row_line)
        local l_idx = #lines - 1
        table.insert(hl_ops, { group = "KeybindKey", line = l_idx, s = 2, e = 2 + #key_str })
        table.insert(hl_ops, { group = "KeybindDesc", line = l_idx, s = 2 + key_col_w, e = #left })
        table.insert(hl_ops, { group = "Comment", line = l_idx, s = #left + r_gap, e = #row_line })
        if it == active_entry then
          table.insert(hl_ops, { group = "KeybindRowSel", line = l_idx, s = 0, e = #row_line })
        end
        index_map[#lines] = it
      end
    end

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false

    local ns_id = vim.api.nvim_create_namespace("keybinds_editor_hl")
    vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
    for _, op in ipairs(hl_ops) do
      pcall(vim.api.nvim_buf_add_highlight, buf, ns_id, op.group, op.line, op.s, op.e)
    end

    -- keep cursor on the active entry row so the selection highlight follows
    pcall(function()
      for ln = 1, #lines do
        if index_map[ln] == active_entry then
          vim.api.nvim_win_set_cursor(win, { ln, 0 })
          break
        end
      end
    end)
  end

  if get_pickers().make_searchbar then
    sb = get_pickers().make_searchbar("", function()
      active_idx = 1
      render()
    end)
  end
  if sb and get_pickers().bind_searchbar_keys then
    get_pickers().bind_searchbar_keys(buf, sb)
  end

  local function get_entry()
    local cursor = vim.api.nvim_win_get_cursor(win)
    return index_map[cursor[1]]
  end

  local function rebind_current()
    local it = get_entry()
    if not it then
      -- move cursor to first entry and retry
      for ln = 1, (vim.api.nvim_buf_line_count(buf)) do
        if index_map[ln] then
          pcall(vim.api.nvim_win_set_cursor, win, { ln, 0 })
          it = get_entry()
          break
        end
      end
    end
    if not it then
      vim.notify("Move cursor to a keybind row first.", vim.log.levels.WARN)
      return
    end
    local e = it.entry

    local parent_win = win
    local win_row = (_G.win_inline_float_row and _G.win_inline_float_row(parent_win))
      or math.max(0, vim.api.nvim_win_get_cursor(parent_win)[1] - 2)

    local buf = vim.api.nvim_create_buf(false, true)
    vim.b[buf].is_renaming = true
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].swapfile = false
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { e.lhs })

    local width = math.max(24, #e.lhs + 6)
    local prev_guicursor = vim.o.guicursor
    vim.o.guicursor = (get_prefs().get_default_guicursor and get_prefs().get_default_guicursor()) or prev_guicursor
    local float_win = vim.api.nvim_open_win(buf, true, {
      relative = "win",
      win = parent_win,
      row = win_row,
      col = 1,
      width = width,
      height = 1,
      style = "minimal",
      border = "rounded",
      title = " Rebind ",
      title_pos = "center",
      zindex = 100,
    })

    vim.wo[float_win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"

    local function commit_rebind()
      local text = vim.trim(vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or "")
      vim.o.guicursor = prev_guicursor
      pcall(vim.api.nvim_win_close, float_win, true)
      if parent_win and vim.api.nvim_win_is_valid(parent_win) then
        vim.api.nvim_set_current_win(parent_win)
      end
      if text == "" or text == e.lhs then
        render()
        return
      end
      local existing = vim.fn.maparg(text, e.mode)
      if existing ~= "" then
        local choice = vim.fn.confirm("Key '" .. text .. "' is already used. Replace it?", "&Yes\n&No", 2)
        if choice ~= 1 then
          render()
          return
        end
      end
      local action = e.callback or (e.rhs ~= "" and e.rhs or nil) or _kb_orig_actions[e.mode .. "\0" .. e.lhs]
      if not action then
        vim.notify("Cannot rebind '" .. e.lhs .. "' (empty action)", vim.log.levels.WARN)
        render()
        return
      end
      table.insert(
        M.keybind_overrides,
        { mode = e.mode, old_lhs = e.lhs, new_lhs = text, rhs = e.rhs or "", desc = e.desc }
      )
      save_keybind_overrides()
      pcall(vim.keymap.del, e.mode, e.lhs)
      pcall(vim.keymap.set, e.mode, text, action, {
        desc = e.desc,
        silent = true,
        expr = e.expr == true,
        replace_keycodes = e.replace_keycodes == true,
      })
      e.lhs = text
      it.key = text
      it.overridden = true
      it.cat = "EDITED"
      vim.notify("Updated: " .. e.desc .. " -> " .. text, vim.log.levels.INFO)
      render()
    end

    local function cancel_rebind()
      vim.o.guicursor = prev_guicursor
      pcall(vim.api.nvim_win_close, float_win, true)
      if parent_win and vim.api.nvim_win_is_valid(parent_win) then
        vim.api.nvim_set_current_win(parent_win)
      end
    end

    vim.keymap.set({ "i", "n", "s" }, "<CR>", commit_rebind, { buffer = buf, nowait = true })
    vim.keymap.set({ "i", "n", "s" }, "<Esc>", cancel_rebind, { buffer = buf, nowait = true })

    -- Allow Left/Right/Home/End navigation out of Select mode into Insert mode
    vim.keymap.set("s", "<Left>", function()
      vim.cmd("stopinsert")
      vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
      pcall(vim.cmd, "startinsert")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<Home>", function()
      vim.cmd("stopinsert")
      vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
      pcall(vim.cmd, "startinsert")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<Right>", function()
      vim.cmd("stopinsert")
      local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
      vim.api.nvim_win_set_cursor(float_win, { 1, #line })
      pcall(vim.cmd, "startinsert!")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<End>", function()
      vim.cmd("stopinsert")
      local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
      vim.api.nvim_win_set_cursor(float_win, { 1, #line })
      pcall(vim.cmd, "startinsert!")
    end, { buffer = buf, nowait = true })

    -- Close on window/buffer leave (like sidebar rename)
    safe_autocmd({ "BufLeave", "WinLeave" }, {
      buffer = buf,
      once = true,
      callback = function()
        vim.o.guicursor = prev_guicursor
        pcall(vim.api.nvim_win_close, float_win, true)
      end,
    })

    -- Auto-select existing keybind in Select mode so typing immediately replaces it
    pcall(vim.cmd, "startinsert")
    vim.cmd("normal! 0v$" .. vim.api.nvim_replace_termcodes("<C-g>", true, false, true))
  end

  local function reset_current()
    local it = get_entry()
    if not it then
      return
    end
    local e = it.entry
    if not it.overridden then
      vim.notify("This keybind is already default.", vim.log.levels.INFO)
      return
    end
    local new_overrides = {}
    for _, ov in ipairs(M.keybind_overrides or {}) do
      if ov.mode == e.mode and ov.new_lhs == e.lhs then
        local cur_km = kb_find_map(e.mode, ov.new_lhs)
        local action = (cur_km and (cur_km.callback or (cur_km.rhs ~= "" and cur_km.rhs)))
          or _kb_orig_actions[ov.mode .. "\0" .. (ov.old_lhs or "")]
          or (ov.rhs ~= "" and ov.rhs or nil)
        pcall(vim.keymap.del, e.mode, ov.new_lhs)
        if ov.old_lhs and ov.old_lhs ~= "" and action then
          pcall(vim.keymap.set, ov.mode, ov.old_lhs, action, {
            desc = ov.desc or e.desc,
            silent = true,
            expr = cur_km and cur_km.expr == 1 or false,
            replace_keycodes = cur_km and cur_km.replace_keycodes == 1 or false,
          })
          e.lhs = ov.old_lhs
          it.key = ov.old_lhs
          it.overridden = false
          it.cat = ov.mode:upper()
        end
      else
        table.insert(new_overrides, ov)
      end
    end
    M.keybind_overrides = new_overrides
    save_keybind_overrides()
    vim.notify("Reset: " .. e.desc, vim.log.levels.INFO)
    render()
  end

  -- keymaps
  if sb then
    -- searchbar handles its own input; keep Enter/r for actions
  end
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_panel, { buffer = buf, nowait = true, silent = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_panel, { buffer = buf, nowait = true, silent = true })
  M._kb_rebind = rebind_current
  M._kb_reset = reset_current

  -- Navigation (theme-selector style)
  local function move_active(delta)
    if #last_matches == 0 then
      return
    end
    active_idx = active_idx + delta
    if active_idx < 1 then
      active_idx = #last_matches
    end
    if active_idx > #last_matches then
      active_idx = 1
    end
    render()
  end
  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", function()
    move_active(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", function()
    move_active(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", function()
    move_active(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", function()
    move_active(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<PageUp>", function()
    move_active(-10)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<PageDown>", function()
    move_active(10)
  end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function()
    if M._kb_rebind then
      M._kb_rebind()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", function()
    if M._kb_rebind then
      M._kb_rebind()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set(
    { "n", "i", "s", "v" },
    "<2-LeftMouse>",
    "<Cmd>lua _G._kb_rebind()<CR>",
    { buffer = buf, nowait = true }
  )
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-r>", "<Cmd>lua _G._kb_reset()<CR>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-S-r>", function()
    for _, ov in ipairs(M.keybind_overrides or {}) do
      local cur_km = ov.new_lhs and kb_find_map(ov.mode, ov.new_lhs) or nil
      local action = (cur_km and (cur_km.callback or (cur_km.rhs ~= "" and cur_km.rhs)))
        or _kb_orig_actions[ov.mode .. "\0" .. (ov.old_lhs or "")]
        or (ov.rhs and ov.rhs ~= "" and ov.rhs or nil)
      if ov.new_lhs then
        pcall(vim.keymap.del, ov.mode, ov.new_lhs)
      end
      if ov.old_lhs and ov.old_lhs ~= "" and action then
        pcall(vim.keymap.set, ov.mode, ov.old_lhs, action, { desc = ov.desc, silent = true })
      end
    end
    for _, it in ipairs(all_items) do
      if it.overridden then
        it.overridden = false
        it.cat = it.entry.mode:upper()
      end
    end
    M.keybind_overrides = {}
    save_keybind_overrides()
    vim.notify("Keybinds reset to defaults", vim.log.levels.INFO)
    render()
  end, { buffer = buf, nowait = true, silent = true })

  render()
end
vim.api.nvim_create_user_command("MinimalKeybindsEditor", function()
  M.open_keybindings_editor()
end, {})
vim.api.nvim_create_user_command("KeybindingsEditor", function()
  M.open_keybindings_editor()
end, {})

-- =============================================================================
-- GIT HUNK ACTIONS (via gitsigns) - preview/stage/reset/diff/blame
-- =============================================================================
local function gs()
  local ok, m = pcall(require, "gitsigns")
  return ok and m or nil
end

M.git_preview_hunk = function()
  local m = gs()
  if m then
    pcall(m.preview_hunk)
  end
end
M.git_stage_hunk = function()
  local m = gs()
  if m then
    pcall(m.stage_hunk)
  end
end
M.git_reset_hunk = function()
  local m = gs()
  if m then
    pcall(m.reset_hunk)
  end
end
-- Side-by-side diff: saved Git text on the left, your file on the right.
-- Uses native diffthis (always works, even without gitsigns). Close with
-- :diffoff or press q in either pane. Old text is a read-only temp buffer.
M.git_diff_split = function()
  local buf = vim.api.nvim_get_current_buf()
  local path = vim.api.nvim_buf_get_name(buf)
  if path == "" then
    vim.notify("Save the file first", vim.log.levels.WARN)
    return
  end
  local fdir = vim.fn.fnamemodify(path, ":p:h")
  local function open_with_head(repo_root, rel_path, head)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    -- Temporarily collapse cramped terminal drawer / sidebar so the two diff panes
    -- get full editor width and height.
    local term = get_terminal()
    local tw = term.get_term_win and term.get_term_win() or nil
    local reopened_term = (tw and vim.api.nvim_win_is_valid(tw))
    if reopened_term and term.close_terminal_drawer then
      pcall(term.close_terminal_drawer)
    end
    local tree_was_open = false
    local ok_t, t_api = pcall(require, "nvim-tree.api")
    if ok_t and t_api.tree and pcall(t_api.tree.is_visible) and t_api.tree.is_visible() then
      tree_was_open = true
      pcall(t_api.tree.close)
    end

    local cur_win = vim.api.nvim_get_current_win()
    local saved_win_opts = {
      number = vim.wo[cur_win].number,
      wrap = vim.wo[cur_win].wrap,
      foldenable = vim.wo[cur_win].foldenable,
      spell = vim.wo[cur_win].spell,
    }
    local old_buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(old_buf, 0, -1, false, head)
    vim.bo[old_buf].modifiable = false
    vim.bo[old_buf].buftype = "nofile"
    vim.bo[old_buf].filetype = (#head <= 800) and vim.bo[buf].filetype or ""
    vim.bo[old_buf].bufhidden = "wipe"
    vim.b[old_buf].minimal_diff_old = true
    vim.b[old_buf].ibl_disable = true
    local prev_buf_ibl = vim.b[buf].ibl_disable
    vim.b[buf].ibl_disable = true
    pcall(vim.api.nvim_buf_set_name, old_buf, "HEAD:" .. rel_path)
    -- Left pane = old text, right pane = your file. Keep cursor in your file.
    vim.cmd("silent! leftabove vsplit")
    local left_win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(left_win, old_buf)
    vim.wo[left_win].diff = true
    vim.wo[left_win].number = true
    vim.wo[left_win].relativenumber = false
    vim.wo[left_win].wrap = false
    vim.wo[left_win].foldenable = false
    vim.wo[left_win].spell = false
    vim.wo[left_win].cursorline = false
    vim.api.nvim_set_current_win(cur_win)
    vim.wo[cur_win].diff = true
    vim.wo[cur_win].number = true
    vim.wo[cur_win].wrap = false
    vim.wo[cur_win].foldenable = false
    vim.wo[cur_win].spell = false
    vim.cmd("wincmd =")
    vim.cmd("diffupdate")
    pcall(vim.cmd, "silent! normal! ]c")
    local diff_closed = false
    local function close_diff()
      if diff_closed then
        return
      end
      diff_closed = true
      pcall(vim.keymap.del, { "n", "i", "v", "s", "x" }, "<Esc>", { buffer = buf })
      pcall(vim.keymap.del, "n", "q", { buffer = buf })
      vim.b[buf].ibl_disable = prev_buf_ibl
      pcall(vim.cmd, "silent! diffoff!")
      if left_win and vim.api.nvim_win_is_valid(left_win) and left_win ~= cur_win then
        pcall(vim.api.nvim_win_close, left_win, true)
      end
      if vim.api.nvim_buf_is_valid(old_buf) then
        pcall(vim.api.nvim_buf_delete, old_buf, { force = true })
      end
      for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) then
        pcall(function()
          vim.wo[w].diff = false
          vim.wo[w].scrollbind = false
          vim.wo[w].cursorbind = false
        end)
      end
    end
    if cur_win and vim.api.nvim_win_is_valid(cur_win) then
      pcall(function()
        vim.wo[cur_win].number = saved_win_opts.number
        vim.wo[cur_win].wrap = saved_win_opts.wrap
        vim.wo[cur_win].foldenable = saved_win_opts.foldenable
        vim.wo[cur_win].spell = saved_win_opts.spell
      end)
    end
    if tree_was_open and ok_t and t_api.tree then
      pcall(t_api.tree.open, { focus = false })
      local ntw = t_api.tree.winid and t_api.tree.winid()
      if ntw and vim.api.nvim_win_is_valid(ntw) then
        pcall(function()
          vim.wo[ntw].diff = false
          vim.wo[ntw].scrollbind = false
          vim.wo[ntw].cursorbind = false
        end)
      end
    end
    if cur_win and vim.api.nvim_win_is_valid(cur_win) then
      pcall(vim.api.nvim_set_current_win, cur_win)
    end
  end
  vim.keymap.set({ "n" }, "q", close_diff, { buffer = old_buf, nowait = true, desc = "Close diff" })
  vim.keymap.set({ "n" }, "q", close_diff, { buffer = buf, nowait = true, desc = "Close diff" })
  vim.keymap.set(
    { "n", "i", "v", "s", "x" },
    "<Esc>",
    close_diff,
    { buffer = old_buf, nowait = true, desc = "Close diff" }
  )
  vim.keymap.set({ "n", "i", "v", "s", "x" }, "<Esc>", close_diff, { buffer = buf, nowait = true, desc = "Close diff" })
  vim.api.nvim_create_user_command("GitDiffOff", close_diff, { desc = "Close diff view" })
  vim.notify("Side-by-side diff open. Press Esc or q to close.", vim.log.levels.INFO)
  end

  local function finish_with_root(repo_root)
    repo_root = vim.trim(repo_root):gsub("/+$", "")
    local full_p = vim.fn.fnamemodify(path, ":p")
    local rel_path = full_p
    if full_p:sub(1, #repo_root + 1) == repo_root .. "/" then
      rel_path = full_p:sub(#repo_root + 2)
    end
    if vim.system then
      vim.system({ "git", "-C", repo_root, "show", "HEAD:" .. rel_path }, { text = true }, function(hres)
        vim.schedule(function()
          if hres.code ~= 0 then
            vim.notify("No saved version in Git yet", vim.log.levels.INFO)
            return
          end
          local head = vim.split(hres.stdout or "", "\n", { plain = true })
          if #head > 0 and head[#head] == "" then
            table.remove(head, #head)
          end
          open_with_head(repo_root, rel_path, head)
        end)
      end)
    else
      local head = vim.fn.systemlist({ "git", "-C", repo_root, "show", "HEAD:" .. rel_path })
      if vim.v.shell_error ~= 0 then
        vim.notify("No saved version in Git yet", vim.log.levels.INFO)
        return
      end
      open_with_head(repo_root, rel_path, head)
    end
  end

  if vim.system then
    vim.system({ "git", "-C", fdir, "rev-parse", "--show-toplevel" }, { text = true }, function(rres)
      vim.schedule(function()
        local top = vim.trim(rres.stdout or "")
        if rres.code ~= 0 or top == "" then
          vim.notify("Not in a Git repository", vim.log.levels.INFO)
          return
        end
        finish_with_root(top)
      end)
    end)
  else
    local root_out = vim.fn.systemlist({ "git", "-C", fdir, "rev-parse", "--show-toplevel" })
    if vim.v.shell_error ~= 0 or not root_out or not root_out[1] or root_out[1] == "" then
      vim.notify("Not in a Git repository", vim.log.levels.INFO)
      return
    end
    finish_with_root(root_out[1])
  end
end

M.git_diff_this = function()
  -- Prefer the native side-by-side above; fall back to gitsigns if needed.
  local ok = pcall(M.git_diff_split)
  if not ok then
    local m = gs()
    if m then
      pcall(m.diffthis)
    end
  end
end
M.git_blame_line = function()
  local m = gs()
  if m then
    pcall(m.blame_line, { full = true })
  end
end
M.git_next_hunk = function()
  local m = gs()
  if m then
    pcall(m.next_hunk)
  end
end
M.git_prev_hunk = function()
  local m = gs()
  if m then
    pcall(m.prev_hunk)
  end
end

for _, cmd in ipairs({
  { "GitPreviewHunk", M.git_preview_hunk },
  { "GitStageHunk", M.git_stage_hunk },
  { "GitResetHunk", M.git_reset_hunk },
  { "GitDiffThis", M.git_diff_this },
  { "GitBlameLine", M.git_blame_line },
  { "GitNextHunk", M.git_next_hunk },
  { "GitPrevHunk", M.git_prev_hunk },
}) do
  vim.api.nvim_create_user_command(cmd[1], function()
    cmd[2]()
  end, {})
end

-- Keybinds (VS Code-like-ish)
map("n", "]h", function()
  M.git_next_hunk()
end, { desc = "Next Git Hunk" })
map("n", "[h", function()
  M.git_prev_hunk()
end, { desc = "Prev Git Hunk" })
map("n", "gp", function()
  M.git_preview_hunk()
end, { desc = "Preview Git Hunk" })
map("n", "gs", function()
  M.git_stage_hunk()
end, { desc = "Stage Git Hunk" })
for _, k in ipairs({ "grn", "gra", "grr", "gri", "grt", "grx" }) do
  pcall(vim.keymap.del, "n", k)
end
map("n", "gr", function()
  M.git_reset_hunk()
end, { desc = "Reset Git Hunk" })

-- =============================================================================
-- MARKDOWN BASICS
-- =============================================================================

M.markdown_toggle_checkbox = function()
  local line = vim.api.nvim_get_current_line()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  if line:match("%[ %]") then
    line = line:gsub("%[ %]", "[x]")
  elseif line:match("%[x%]") then
    line = line:gsub("%[x%]", "[ ]")
  else
    -- Add checkbox at start of line
    line = "- [ ] " .. line:gsub("^%s*[-*+]%s*", "")
  end
  vim.api.nvim_set_current_line(line)
  vim.api.nvim_win_set_cursor(0, { row, 0 })
end

M.markdown_open_link = function()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local url = nil
  -- Check markdown links [text](https://...) spanning the cursor first
  local pos = 1
  while pos <= #line do
    local s, e, href = line:find("%b[](%b())", pos)
    if not s then
      break
    end
    if (col + 1) >= s and (col + 1) <= e then
      local inner = href:sub(2, -2)
      if inner:match("^https?://") then
        url = inner
        break
      end
    end
    pos = e + 1
  end
  if not url then
    local before = line:sub(1, col):match("(%S+)$") or ""
    local after = line:sub(col + 1):match("^(%S+)") or ""
    local tok = before .. after
    url = tok:match("%((https?://[^%)]+)%)") or tok:match("(https?://%S+)")
  end
  if url and url:match("^https?://") then
    if vim.ui and vim.ui.open then
      pcall(vim.ui.open, url)
    elseif vim.system then
      pcall(vim.system, { "xdg-open", url }, { detach = true })
    else
      pcall(vim.fn.jobstart, { "xdg-open", url }, { detach = true })
    end
  else
    vim.notify("No URL under cursor", vim.log.levels.WARN)
  end
end

local function md_wrap_selection_or_cursor(open_s, close_s, empty_offset)
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then
    return
  end
  local mode = vim.fn.mode()
  if mode:match("^[vV\22sS\19]") then
    local sr, sc, er, ec = get_selection_range(buf, mode)
    vim.cmd("normal! \27")
    if sr and not (sr == er and sc == ec) then
      local ok_t, lines = pcall(vim.api.nvim_buf_get_text, buf, sr, sc, er, ec, {})
      if ok_t and lines and #lines > 0 then
        lines[1] = open_s .. lines[1]
        lines[#lines] = lines[#lines] .. close_s
        pcall(vim.api.nvim_buf_set_text, buf, sr, sc, er, ec, lines)
        local end_col = (sr == er) and (ec + #open_s + #close_s) or #lines[#lines]
        pcall(vim.api.nvim_win_set_cursor, 0, { er + 1, end_col })
      end
    end
    pcall(vim.cmd, "startinsert")
  else
    local line = vim.api.nvim_get_current_line()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local before = line:sub(1, col)
    local after = line:sub(col + 1)
    vim.api.nvim_set_current_line(before .. open_s .. close_s .. after)
    vim.api.nvim_win_set_cursor(0, { row, col + (empty_offset or #open_s) })
  end
end

M.markdown_toggle_bold = function()
  md_wrap_selection_or_cursor("**", "**", 2)
end
M.markdown_toggle_italic = function()
  md_wrap_selection_or_cursor("*", "*", 1)
end
M.markdown_wrap_code = function()
  md_wrap_selection_or_cursor("`", "`", 1)
end
M.markdown_wrap_link = function()
  md_wrap_selection_or_cursor("[", "]()", 1)
end

-- Markdown keymaps (buffer-local <M-l> stays in minimal_markdown.lua
-- so global Alt+L remains free for Transform to Lowercase in code files)
map({ "i", "n", "v", "s" }, "<M-o>", function()
  M.markdown_open_link()
end, { desc = "Markdown: Open Link" })
map("n", "gx", function()
  M.markdown_open_link()
end, { desc = "Open Link Under Cursor" })
map({ "i", "n", "v", "s" }, "<M-b>", function()
  M.markdown_toggle_bold()
end, { desc = "Markdown: Toggle Bold" })
map({ "i", "n", "v", "s" }, "<M-i>", function()
  M.markdown_toggle_italic()
end, { desc = "Markdown: Toggle Italic" })
map({ "i", "n", "v", "s" }, "<M-e>", function()
  M.markdown_wrap_code()
end, { desc = "Markdown: Wrap as Code" })

-- TEST RUNNER (run nearest test in terminal)
-- Find test name at/above cursor: def test_x / func TestX / it(...) / test(...).
-- Old code used <cword> only, so cursor on a blank/assert line selected
-- nothing and pytest -k / jest -t matched 0 tests with no clear reason.
local function _nearest_test_name()
  local cur = vim.api.nvim_win_get_cursor(0)[1]
  local lines = vim.api.nvim_buf_get_lines(0, 0, math.min(cur + 2, vim.api.nvim_buf_line_count(0)), false)
  for i = #lines, 1, -1 do
    local l = lines[i]
    local n = l:match("def%s+(test[%w_]*)")
      or l:match("func%s+(Test[%w_]*)")
      or l:match("function%s+(test[%w_]*)")
      or l:match("it%(%s*['\"](.-)['\"]")
      or l:match("test%(%s*['\"](.-)['\"]")
      or l:match("describe%(%s*['\"](.-)['\"]")
    if n and n ~= "" then
      return n
    end
  end
  return vim.fn.expand("<cword>")
end

M.run_nearest_test = function()
  if get_prefs().prefs and get_prefs().prefs.testRunner == false then
    vim.notify("Test runner disabled in Settings", vim.log.levels.WARN)
    return
  end
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    vim.notify("No file", vim.log.levels.WARN)
    return
  end
  local ft = vim.bo.filetype
  local cmd = nil
  local name = _nearest_test_name()
  if ft == "python" then
    cmd = "python3 -m pytest " .. vim.fn.shellescape(file) .. " -k " .. vim.fn.shellescape(name) .. " -q"
  elseif ft == "javascript" or ft == "typescript" or ft == "javascriptreact" or ft == "typescriptreact" then
    cmd = "npx jest " .. vim.fn.shellescape(file) .. " -t " .. vim.fn.shellescape(name)
  elseif ft == "go" then
    cmd = "go test -run " .. vim.fn.shellescape(name) .. " -v ."
  else
    vim.notify("No test runner for filetype: " .. ft, vim.log.levels.WARN)
    return
  end
  vim.cmd("botright 12split | terminal " .. cmd)
end
vim.api.nvim_create_user_command("RunNearestTest", function()
  M.run_nearest_test()
end, {})
for _, lhs in ipairs({ "<Bslash>tn" }) do
  map("n", lhs, function()
    M.run_nearest_test()
  end, { desc = "Run Nearest Test" })
end

local test_badge_ns = vim.api.nvim_create_namespace("minimal_test_badges")
local function set_inline_test_badge(bufnr, line_1idx, passed, elapsed_ms)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  local l0 = math.max(0, math.min(vim.api.nvim_buf_line_count(bufnr) - 1, (tonumber(line_1idx) or 1) - 1))
  pcall(vim.api.nvim_buf_clear_namespace, bufnr, test_badge_ns, math.max(0, l0 - 1), l0 + 2)
  local txt = passed and string.format("  ✓ passed (%dms)", math.floor(elapsed_ms or 0))
    or string.format("  ✗ failed (%dms)", math.floor(elapsed_ms or 0))
  local hl = passed and "DiagnosticOk" or "DiagnosticError"
  pcall(vim.api.nvim_buf_set_extmark, bufnr, test_badge_ns, l0, 0, {
    virt_text = { { txt, hl } },
    virt_text_pos = "eol",
  })
  safe_autocmd({ "TextChanged", "TextChangedI" }, {
    buffer = bufnr,
    once = true,
    callback = function()
      if vim.api.nvim_buf_is_valid(bufnr) then
        pcall(vim.api.nvim_buf_clear_namespace, bufnr, test_badge_ns, 0, -1)
      end
    end,
  })
end
M._set_inline_test_badge = set_inline_test_badge

-- Inline test runner: runs non-blockingly and shows results in a float + inline status badge
M.run_nearest_test_inline = function()
  if get_prefs().prefs and get_prefs().prefs.testRunner == false then
    vim.notify("Test runner disabled in Settings", vim.log.levels.WARN)
    return
  end
  local src_buf = vim.api.nvim_get_current_buf()
  local cur_lnum = vim.api.nvim_win_get_cursor(0)[1]
  local file = vim.api.nvim_buf_get_name(src_buf)
  if file == "" then
    vim.notify("No file", vim.log.levels.WARN)
    return
  end
  local ft = vim.bo[src_buf].filetype
  local cmd_argv = nil
  local name = _nearest_test_name()
  if ft == "python" then
    cmd_argv = { "python3", "-m", "pytest", file, "-k", name, "-q" }
  elseif ft == "javascript" or ft == "typescript" or ft == "javascriptreact" or ft == "typescriptreact" then
    cmd_argv = { "npx", "jest", file, "-t", name }
  elseif ft == "go" then
    cmd_argv = { "go", "test", "-run", name, "-v", "." }
  else
    vim.notify("No test runner for filetype: " .. ft, vim.log.levels.WARN)
    return
  end

  local t0 = vim.uv.hrtime()
  vim.notify("Running " .. (name ~= "" and name or "test") .. "...", vim.log.levels.INFO)

  local function show_test_result(code, raw_out)
    local ms = (vim.uv.hrtime() - t0) / 1e6
    local lines = vim.split(vim.trim(raw_out or ""), "\n", { plain = true })
    if #lines == 0 or (#lines == 1 and lines[1] == "") then
      lines = { code == 0 and ("✓ Passed: " .. name) or ("✗ Failed (exit " .. tostring(code) .. ")") }
    end
    set_inline_test_badge(src_buf, cur_lnum, code == 0, ms)

    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].buftype = "nofile"
    local width = math.min(120, vim.o.columns - 4)
    local height = math.min(#lines + 2, math.floor(vim.o.lines * 0.6))
    local win = vim.api.nvim_open_win(buf, true, {
      relative = "editor",
      width = width,
      height = height,
      col = math.floor((vim.o.columns - width) / 2),
      row = math.floor((vim.o.lines - height) / 2),
      style = "minimal",
      border = "rounded",
      title = string.format(" Test Results (%dms) ", math.floor(ms)),
      title_pos = "center",
    })
    for i, l in ipairs(lines) do
      if l:match("PASSED") or l:match("passed") or l:match("ok$") or l:match("✓") then
        vim.api.nvim_buf_add_highlight(buf, -1, "DiagnosticOk", i - 1, 0, -1)
      elseif l:match("FAILED") or l:match("failed") or l:match("FAIL") or l:match("✗") then
        vim.api.nvim_buf_add_highlight(buf, -1, "DiagnosticError", i - 1, 0, -1)
      end
    end
    local function close_onboard()
      if win and vim.api.nvim_win_is_valid(win) then
        pcall(vim.api.nvim_win_close, win, true)
      end
      vim.schedule(function()
        local ed = core_utils.find_editor_win and core_utils.find_editor_win() or nil
        if ed and vim.api.nvim_win_is_valid(ed) then
          vim.api.nvim_set_current_win(ed)
          local b = vim.api.nvim_win_get_buf(ed)
          local bft = vim.bo[b].filetype
          if bft == "minimal_home" or vim.b[b].is_homescreen then
            if _G.set_picker_cursor then
              pcall(_G.set_picker_cursor, "HomescreenCursorHidden")
            end
          else
            pcall(vim.cmd, "startinsert")
          end
        end
      end)
    end
    vim.keymap.set("n", "q", close_onboard, { buffer = buf, nowait = true })
    vim.keymap.set("n", "<Esc>", close_onboard, { buffer = buf, nowait = true })
    -- Also closable from insert mode (the float opens enter=true and can
    -- steal focus at boot; without this it feels stuck).
    vim.keymap.set("i", "<Esc>", close_onboard, { buffer = buf, nowait = true })
  end

  if vim.system then
    vim.system(cmd_argv, { text = true }, function(res)
      vim.schedule(function()
        show_test_result(res.code or 1, (res.stdout or "") .. "\n" .. (res.stderr or ""))
      end)
    end)
  else
    local out = vim.fn.system(cmd_argv)
    show_test_result(vim.v.shell_error, out)
  end
end
vim.api.nvim_create_user_command("RunNearestTestInline", function()
  M.run_nearest_test_inline()
end, {})
for _, lhs in ipairs({ "<Bslash>tN" }) do
  map("n", lhs, function()
    M.run_nearest_test_inline()
  end, { desc = "Run Nearest Test (inline)" })
end

-- New feature keybinds
for _, lhs in ipairs({ "<Bslash>kk" }) do
  map("n", lhs, function()
    if M.open_keybindings_editor then
      M.open_keybindings_editor()
    end
  end, { desc = "Keybindings Editor" })
end
map("n", "<Bslash>s", function() end, { desc = "Leader prefix (no-op)", nowait = false })
map("n", "<Bslash>sn", function()
  if M.snippet_new then
    M.snippet_new()
  end
end, { desc = "Snippet: New" })
map("n", "<Bslash>sp", function()
  if M.snippet_picker then
    M.snippet_picker()
  end
end, { desc = "Snippet: Picker" })
map("n", "<Bslash>se", function()
  if M.snippet_edit then
    M.snippet_edit()
  end
end, { desc = "Snippet: Edit" })
map("n", "<Bslash>o", function() end, { desc = "Leader prefix (no-op)", nowait = false })
map("n", "<Bslash>on", function()
  if M.minimal_onboard then
    M.minimal_onboard()
  end
end, { desc = "Onboarding" })
map("n", "<Bslash>w", function() end, { desc = "Leader prefix (no-op)", nowait = false })
map("n", "<Bslash>wa", function()
  if M.workspace_add then
    M.workspace_add()
  end
end, { desc = "Workspace: Add Folder" })
map("n", "<Bslash>ws", function()
  if M.workspace_switch then
    M.workspace_switch()
  end
end, { desc = "Workspace: Switch" })
map("n", "<Bslash>wl", function()
  if M.workspace_list then
    M.workspace_list()
  end
end, { desc = "Workspace: List" })
map("n", "<Bslash>g", function() end, { desc = "Leader prefix (no-op)", nowait = false })
map("n", "<Bslash>gd", function()
  if M.git_diff_this then
    M.git_diff_this()
  end
end, { desc = "Git: Diff This (split)" })
map("n", "<Bslash>sc", function()
  if get_panels().open_ship_check then
    get_panels().open_ship_check()
  end
end, { desc = "Ship Check" })
map("n", "<Bslash>gD", function()
  if M.git_diff_split then
    M.git_diff_split()
  end
end, { desc = "Git: Side-by-side Diff" })

-- DAP (Debug Adapter Protocol) - lazy keybinds (dap loaded in chrome deferred)
local function _dap()
  if not _G.dap_available and _G.ensure_dap then
    pcall(_G.ensure_dap)
  end
  return _G.dap
end
map("n", "<F5>", function()
  local d = _dap()
  if d then
    d.continue()
  else
    vim.notify("DAP not ready", vim.log.levels.WARN)
  end
end, { desc = "DAP Continue" })
map("n", "<F10>", function()
  local d = _dap()
  if d then
    d.step_over()
  end
end, { desc = "DAP Step Over" })
map("n", "<Bslash>d", function() end, { desc = "Leader prefix (no-op)", nowait = false })
map("n", "<Bslash>di", function()
  local d = _dap()
  if d then
    d.step_into()
  end
end, { desc = "DAP Step Into" })
map("n", "<S-F11>", function()
  local d = _dap()
  if d then
    d.step_out()
  end
end, { desc = "DAP Step Out" })
map("n", "<Bslash>db", function()
  local d = _dap()
  if d then
    d.toggle_breakpoint()
  end
end, { desc = "DAP Toggle Breakpoint" })
map("n", "<Bslash>dB", function()
  local d = _dap()
  if d and _G.dap_conditional_breakpoint then
    _G.dap_conditional_breakpoint()
  else
    vim.notify("DAP not ready", vim.log.levels.WARN)
  end
end, { desc = "DAP Conditional Breakpoint" })
map("n", "<Bslash>dL", function()
  local d = _dap()
  if d and _G.dap_logpoint then
    _G.dap_logpoint()
  else
    vim.notify("DAP not ready", vim.log.levels.WARN)
  end
end, { desc = "DAP Logpoint" })
map("n", "<Bslash>dr", function()
  local d = _dap()
  if d then
    d.run_last()
  end
end, { desc = "DAP Run Last" })
map("n", "<Bslash>du", function()
  _dap()
  if _G.dapui then
    _G.dapui.toggle()
  else
    vim.notify("DAP UI not ready", vim.log.levels.WARN)
  end
end, { desc = "DAP UI Toggle" })

vim.api.nvim_create_user_command("DapStatus", function()
  if _G.dap_available then
    vim.notify("nvim-dap is available", vim.log.levels.INFO)
  else
    vim.notify("DAP not installed", vim.log.levels.WARN)
  end
end, {})


-- Snippet Manager (VS Code-style snippets)
local snippets_dir = vim.fn.stdpath("config") .. "/snippets"
pcall(vim.fn.mkdir, snippets_dir, "p")

M.snippet_file_for_ft = function(ft)
  ft = ft or vim.bo.filetype
  if ft == "" then
    ft = "global"
  end
  return snippets_dir .. "/" .. ft .. ".json"
end

M.snippets_list = function()
  local ft = vim.bo.filetype
  local files = { snippets_dir .. "/" .. ft .. ".json", snippets_dir .. "/global.json" }
  local out = {}
  for _, f in ipairs(files) do
    if vim.fn.filereadable(f) == 1 then
      local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(f), "\n"))
      if ok and type(data) == "table" then
        for name, info in pairs(data) do
          table.insert(out, { name = name, prefix = (type(info) == "table" and info.prefix) or name, file = f })
        end
      end
    end
  end
  return out
end

M.snippet_new = function()
  local target_ft = vim.bo.filetype
  vim.ui.input({ prompt = "Snippet prefix (trigger): " }, function(prefix)
    if not prefix or prefix == "" then
      return
    end
    vim.ui.input({ prompt = "Snippet body (use $1, $2 for tab stops): " }, function(body)
      if not body or body == "" then
        return
      end
      vim.ui.input({ prompt = "Description (optional): " }, function(desc)
        if desc == nil then
          return
        end
        local f = M.snippet_file_for_ft(target_ft)
        local data = {}
        if vim.fn.filereadable(f) == 1 then
          local ok, d = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(f), "\n"))
          if ok and type(d) == "table" then
            data = d
          end
        end
        data[prefix] = { prefix = prefix, body = { body }, description = desc }
        local okw = pcall(function()
          local fh = assert(io.open(f, "w"))
          fh:write(vim.fn.json_encode(data))
          fh:close()
        end)
        if okw then
          vim.notify("Snippet '" .. prefix .. "' saved", vim.log.levels.INFO)
        else
          vim.notify("Failed to save snippet", vim.log.levels.ERROR)
        end
      end)
    end)
  end)
end

M.snippet_edit = function()
  local f = M.snippet_file_for_ft()
  if vim.fn.filereadable(f) ~= 1 then
    vim.fn.writefile({ "{}" }, f)
  end
  vim.cmd("edit " .. vim.fn.fnameescape(f))
end

M.snippet_picker = function()
  local items = M.snippets_list()
  if #items == 0 then
    vim.notify("No snippets", vim.log.levels.INFO)
    return
  end
  vim.ui.select(items, {
    prompt = "Snippets:",
    format_item = function(it)
      return it.prefix .. "  (" .. it.name .. ")"
    end,
  }, function(choice)
    if not choice then
      return
    end
    -- insert snippet body
    local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(choice.file), "\n"))
    if not ok or type(data) ~= "table" then
      return
    end
    local info = data[choice.name]
    if not info then
      return
    end
    local body = info.body
    if type(body) == "table" then
      body = table.concat(body, "\n")
    end
    -- Expand with tab stops via Neovim built-in snippet engine (VS Code format)
    local ok_snip = pcall(vim.snippet.expand, body)
    if not ok_snip then
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      local lines = vim.split(body, "\n")
      vim.api.nvim_put(lines, "c", true, true)
    end
  end)
end

vim.api.nvim_create_user_command("SnippetNew", function()
  M.snippet_new()
end, {})
vim.api.nvim_create_user_command("SnippetEdit", function()
  M.snippet_edit()
end, {})
vim.api.nvim_create_user_command("Snippets", function()
  M.snippet_picker()
end, {})

-- Onboarding wizard (first-run / auto-detect tooling)
M.minimal_onboard = function()
  local tools = {
    { "node", "Node.js (JS/TS LSP)" },
    { "python3", "Python (pyright/pylsp)" },
    { "go", "Go (gopls)" },
    { "rustc", "Rust (rust-analyzer)" },
    { "gcc", "C/C++ (clangd)" },
    { "clangd", "clangd LSP" },
    { "pyright", "pyright LSP" },
    { "gopls", "gopls LSP" },
    { "rust-analyzer", "rust-analyzer LSP" },
    { "lua-language-server", "lua-language-server" },
    { "prettier", "Prettier formatter" },
    { "black", "Black formatter" },
    { "stylua", "StyLua formatter" },
    { "gofmt", "gofmt" },
    { "git", "Git" },
  }
  local lines = { "Minimal Onboarding — tooling detection", "========================================", "" }
  for _, t in ipairs(tools) do
    local found = vim.fn.executable(t[1]) == 1
    table.insert(lines, (found and "  [OK]   " or "  [MISS] ") .. t[1] .. "  — " .. t[2])
  end
  table.insert(lines, "")
  table.insert(lines, "Tip: install missing LSPs/formatters via your package manager, then restart.")
  table.insert(lines, "Settings: :Settings  |  Keybindings: :KeybindingsEditor  |  Themes: :ThemePicker")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local pad = 2
  local content_width = 0
  for _, l in ipairs(lines) do
    local w = vim.fn.strdisplaywidth(l)
    if w > content_width then
      content_width = w
    end
  end
  local width = math.max(84, math.min(content_width + pad * 2, vim.o.columns - 6))
  local height = math.min(#lines + 2, vim.o.lines - 4)
  local padded = {}
  for _, l in ipairs(lines) do
    local w = vim.fn.strdisplaywidth(l)
    local right = math.max(pad, width - pad - w)
    table.insert(padded, string.rep(" ", pad) .. l .. string.rep(" ", right))
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, padded)
  vim.bo[buf].modifiable = false
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2),
    row = math.floor((vim.o.lines - height) / 2),
    style = "minimal",
    border = "rounded",
    title = " Onboarding ",
    title_pos = "center",
  })
  vim.keymap.set("n", "q", function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = buf, nowait = true })
  vim.keymap.set("n", "<Esc>", function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("MinimalOnboard", function()
  M.minimal_onboard()
end, {})
vim.api.nvim_create_user_command("Onboard", function()
  M.minimal_onboard()
end, {})

-- Multi-root workspaces (VS Code parity)
local workspace_state_file = vim.fn.stdpath("state") .. "/minimal_workspaces.json"
M.workspace_folders = M.workspace_folders or {}
local function load_workspaces()
  local f = io.open(workspace_state_file, "r")
  if not f then
    return
  end
  local data = f:read("*a")
  f:close()
  local ok, decoded = pcall(vim.fn.json_decode, data)
  if ok and type(decoded) == "table" then
    M.workspace_folders = decoded
  end
end
local function save_workspaces()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(workspace_state_file, ":p:h"), "p")
  local f = io.open(workspace_state_file, "w")
  if f then
    f:write(vim.fn.json_encode(M.workspace_folders))
    f:close()
  end
end
load_workspaces()

M.workspace_add = function(path)
  local function do_add(chosen)
    if not chosen or chosen == "" then
      return
    end
    local norm = core_utils.normalize_dir_path and core_utils.normalize_dir_path(chosen)
      or vim.fn.fnamemodify(chosen, ":p"):gsub("/+$", "")
    for _, f in ipairs(M.workspace_folders) do
      if f == norm then
        vim.notify("Already in workspace", vim.log.levels.INFO)
        return
      end
    end
    table.insert(M.workspace_folders, norm)
    save_workspaces()
    vim.notify("Added workspace folder: " .. norm, vim.log.levels.INFO)
  end
  if path and path ~= "" then
    do_add(path)
  else
    vim.ui.input({ prompt = "Add folder: ", default = vim.fn.getcwd(), completion = "dir" }, do_add)
  end
end
M.workspace_remove = function()
  if #M.workspace_folders == 0 then
    vim.notify("No workspace folders", vim.log.levels.INFO)
    return
  end
  vim.ui.select(M.workspace_folders, { prompt = "Remove folder:" }, function(choice)
    if not choice then
      return
    end
    local new = {}
    for _, f in ipairs(M.workspace_folders) do
      if f ~= choice then
        table.insert(new, f)
      end
    end
    M.workspace_folders = new
    save_workspaces()
    vim.notify("Removed: " .. choice, vim.log.levels.INFO)
  end)
end
M.workspace_list = function()
  if #M.workspace_folders == 0 then
    vim.notify("Workspace folders: (none) — using cwd: " .. vim.fn.getcwd(), vim.log.levels.INFO)
    return
  end
  local lines = { "Workspace folders:" }
  for i, f in ipairs(M.workspace_folders) do
    table.insert(lines, "  " .. i .. ". " .. f)
  end
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
end
M.workspace_switch = function()
  if #M.workspace_folders == 0 then
    M.workspace_add()
    return
  end
  vim.ui.select(M.workspace_folders, { prompt = "Switch root:" }, function(choice)
    if not choice then
      return
    end
    vim.cmd("cd " .. vim.fn.fnameescape(choice))
    vim.notify("cwd: " .. choice, vim.log.levels.INFO)
  end)
end
vim.api.nvim_create_user_command("WorkspaceAdd", function(opts)
  M.workspace_add(opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })
vim.api.nvim_create_user_command("WorkspaceRemove", function()
  M.workspace_remove()
end, {})
vim.api.nvim_create_user_command("WorkspaceList", function()
  M.workspace_list()
end, {})
vim.api.nvim_create_user_command("WorkspaceSwitch", function()
  M.workspace_switch()
end, {})

-- List Alt-based shortcuts (useful when disabling Alt keybinds)
M.list_alt_shortcuts = function()
  local items = {
    { "Alt+Up/Down", "Move line up/down", "Alt+Up/Down (no direct fallback; use :MoveLine or Leader)" },
    { "Shift+Alt+Up/Down", "Duplicate line", "Ctrl+Shift+D / :DuplicateLine" },
    { "Alt+Left/Right", "Resize sidebar/terminal", "Ctrl+K Ctrl+O / settings" },
    { "Alt+Click", "Add/remove cursor", "Ctrl+Click" },
    { "Alt+-", "Jump back", "Ctrl+O" },
    { "Alt+1..9", "Jump to tab", "Ctrl+PgUp/PgDn / Ctrl+Tab" },
    { "Ctrl+Shift+PageUp/Down", "Reorder tab", "Ctrl+Shift+PageUp/Down" },
    { "Alt+M (Markdown)", "Markdown outline", "Ctrl+Shift+O" },
    { "Alt+P (Markdown)", "Markdown preview", "Ctrl+K Ctrl+V" },
    { "Alt+X (Focus off / Md)", "Toggle checkbox", ":MdToggleCheckbox" },
    { "Alt+B/I (Markdown)", "Bold/Italic", ":MdBold / :MdItalic" },
    { "Alt+E/L (Markdown)", "Wrap as code/link", ":MdCode / :MdLink" },
    { "Alt+O / gx (Markdown)", "Open link", "gx" },
    { "Alt+N T (or Alt+n+t)", "New terminal tab", ":TerminalNew" },
    { "Shift+Alt+K", "Kill terminal tab", ":TerminalKill" },
    { "Alt+Arrows", "Resize terminal/sidebar", "mouse drag divider" },
    { "Alt+Enter", "Quick fix", "Ctrl+." },
    { "Alt+;", "Toggle modal Vim", ":ModalVimToggle" },
    { "Alt+C", "Color picker", ":PickColors (Alt+C)" },
    { "Alt+T", "Focus: set task", ":FocusTask" },
    { "Alt+Shift+T", "Focus: start/pause timer", ":FocusTimer" },
    { "Alt+X", "Focus: task done (or checkbox)", ":FocusTaskDone" },
    { "Alt+Shift+X", "Focus: delete task", ":FocusTaskClear" },
    { "Alt+Shift+C", "Focus: reset timer", ":FocusTimerReset" },
    { "Alt+W", "Stopwatch: start/pause", ":StopwatchToggle" },
    { "Alt+Shift+W", "Stopwatch: reset", ":StopwatchReset" },
    { "Left-click timer icon", "Stopwatch: start/pause", "mouse on timer icon in bar" },
    { "Right-click timer icon", "Stopwatch: reset", "mouse on timer icon in bar" },
    { "Left-click tomato", "Pomodoro: start/pause", "mouse on tomato timer in bar" },
    { "Right-click tomato", "Pomodoro: reset", "mouse on tomato timer in bar" },
  }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(
    buf,
    0,
    -1,
    false,
    { "Alt-based shortcuts (sacrificed when disabled):", "================================================", "" }
  )
  for _, it in ipairs(items) do
    vim.api.nvim_buf_set_lines(buf, -1, -1, false, { string.format("  %-22s %-26s -> %s", it[1], it[2], it[3]) })
  end
  vim.api.nvim_buf_set_lines(
    buf,
    -1,
    -1,
    false,
    { "", "Fallbacks: Ctrl+Shift+P (command palette), Ctrl+P (shortcuts), * keys." }
  )
  vim.bo[buf].modifiable = false
  local width = 92
  local height = math.min(#items + 6, vim.o.lines - 4)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2),
    row = math.floor((vim.o.lines - height) / 2),
    style = "minimal",
    border = "rounded",
    title = " Alt Shortcuts ",
    title_pos = "center",
    zindex = 100,
  })
  vim.keymap.set("n", "q", function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = buf, nowait = true })
  vim.keymap.set("n", "<Esc>", function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("AltShortcuts", function()
  M.list_alt_shortcuts()
end, {})
vim.api.nvim_create_user_command("OpenSettingsJson", function()
  if get_prefs().open_settings_json then
    get_prefs().open_settings_json()
  end
end, {})

-- Enforce workbench.disableAltShortcuts: drop any remaining global Alt maps
-- registered outside the map() helper (direct vim.keymap.set calls).
if get_prefs().prefs and get_prefs().prefs.disableAltShortcuts then
  for _, mode in ipairs({ "n", "i", "v", "s", "x", "o", "t", "c" }) do
    for _, m in ipairs(vim.api.nvim_get_keymap(mode)) do
      if m.lhs:lower():find("<[ma]-") then
        pcall(vim.keymap.del, mode, m.lhs)
      end
    end
  end
end

_G.multicursor_add_next = M.multicursor_add_next
_G.multicursor_select_all = M.multicursor_select_all
_G.mc_mouse_add_cursor = M.mc_mouse_add_cursor
_G._kb_rebind = function()
  if M._kb_rebind then
    return M._kb_rebind()
  end
end
_G._kb_reset = function()
  if M._kb_reset then
    return M._kb_reset()
  end
end
_G._mc_select_word_v = M._mc_select_word_v
_G._mc_delete_ranges_rebuild = M._mc_delete_ranges_rebuild
_G._mc_enter_insert_scheduled = M._mc_enter_insert_scheduled
return M
