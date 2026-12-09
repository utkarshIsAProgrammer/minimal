-- =============================================================================
-- MINIMAL CODE EDITOR - EDITING ACTIONS, MULTI-CURSOR & KEYBOARD SAFETY
-- =============================================================================
local M = {}
if _G._minimal_keys_loaded then return M end
_G._minimal_keys_loaded = true

local packadd_safe = _G.packadd_safe
local find_editor_win = _G.find_editor_win

-- 13. Word Navigation & Deletion Helpers
-- All column math uses 0-indexed columns (nvim_win_set_cursor convention):
--   col = 0  -> cursor before first char
--   col = N  -> cursor after Nth char (0-indexed), before char at index N

-- Move cursor to end of current/next word.
-- Returns 0-indexed column AFTER the last char of the word (exclusive selection end).
local function next_word_col(line, col)
  local len = #line
  local idx = col + 1  -- 1-indexed char at/after cursor

  -- Skip whitespace at/after cursor
  while idx <= len and line:sub(idx, idx):match("%s") do
    idx = idx + 1
  end
  if idx > len then return nil end

  local ch = line:sub(idx, idx)
  if ch:match("[%w_]") then
    -- We're on a word: skip to end of word
    while idx <= len and line:sub(idx, idx):match("[%w_]") do
      idx = idx + 1
    end
    return idx - 1  -- 0-indexed col after last word char
  else
    -- We're on a symbol: skip the symbol run
    while idx <= len and not line:sub(idx, idx):match("[%w_]") and not line:sub(idx, idx):match("%s") do
      idx = idx + 1
    end
    -- Skip whitespace after symbol
    while idx <= len and line:sub(idx, idx):match("%s") do
      idx = idx + 1
    end
    if idx > len then return nil end
    return idx - 1
  end
end

_G.delete_word_backward_str = function(str)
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
  if col <= 0 then return nil end
  local idx = col  -- 1-indexed char just before cursor

  -- Skip whitespace backwards
  while idx > 0 and line:sub(idx, idx):match("%s") do
    idx = idx - 1
  end
  if idx <= 0 then return 0 end

  if line:sub(idx, idx):match("[%w_]") then
    -- We're on a word: skip to start of word
    while idx > 0 and line:sub(idx, idx):match("[%w_]") do
      idx = idx - 1
    end
    return idx  -- 0-indexed col before first word char
  else
    -- We're on a symbol: skip the symbol run backwards
    while idx > 0 and not line:sub(idx, idx):match("[%w_]") and not line:sub(idx, idx):match("%s") do
      idx = idx - 1
    end
    -- Skip whitespace backwards
    while idx > 0 and line:sub(idx, idx):match("%s") do
      idx = idx - 1
    end
    if idx <= 0 then return 0 end
    -- Skip word chars backwards to find start of previous word
    while idx > 0 and line:sub(idx, idx):match("[%w_]") do
      idx = idx - 1
    end
    return idx  -- 0-indexed col before first word char
  end
end

local function has_nonspace_after(line, col)
  for i = col + 1, #line do
    if not line:sub(i, i):match("%s") then return true end
  end
  return false
end

local function last_nonspace_col(line)
  for i = #line, 1, -1 do
    if not line:sub(i, i):match("%s") then return i - 1 end
  end
  return 0
end

_G.move_word_right = function()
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

_G.move_word_left = function()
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
_G.select_word_right = function()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local idx = col + 1
  while idx <= #line and line:sub(idx, idx):match("%s") do idx = idx + 1 end
  if idx > #line then return end
  if line:sub(idx, idx):match("[%w_]") then
    while idx <= #line and line:sub(idx, idx):match("[%w_]") do idx = idx + 1 end
  else
    idx = idx + 1
  end
  -- With exclusive selection: cursor at idx-1 (0-indexed col after last word char)
  -- gives selection [anchor, idx-1) = all chars up to but not including idx-1.
  -- Wait: exclusive means [anchor, cursor). To include char at position p, cursor must be p+1.
  -- idx is 1-indexed position after last word char. So 0-indexed cursor = idx-1.
  -- That puts cursor ON the last char, not after it. For exclusive, we need cursor = idx (1-indexed) = idx (0-indexed after conversion).
  -- Actually: idx is 1-indexed. char at line:sub(idx, idx) is the first char AFTER the word.
  -- 0-indexed column = idx - 1 puts cursor before that char = after last word char. ✓
  vim.api.nvim_win_set_cursor(0, { row, math.min(idx - 1, #line) })
end

_G.select_word_left = function()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  if col <= 0 then return end
  local idx = col  -- 1-indexed char just before cursor

  -- Skip whitespace backwards
  while idx > 0 and line:sub(idx, idx):match("%s") do idx = idx - 1 end
  if idx <= 0 then return end

  -- idx is at last non-whitespace char before cursor
  if line:sub(idx, idx):match("[%w_]") then
    -- Skip word chars backwards to find word start
    while idx > 0 and line:sub(idx, idx):match("[%w_]") do idx = idx - 1 end
    -- idx is 0-indexed col before first word char
    vim.api.nvim_win_set_cursor(0, { row, idx })
  else
    -- On a symbol: skip symbol run backwards
    while idx > 0 and not line:sub(idx, idx):match("[%w_]") and not line:sub(idx, idx):match("%s") do idx = idx - 1 end
    -- Skip whitespace backwards
    while idx > 0 and line:sub(idx, idx):match("%s") do idx = idx - 1 end
    if idx <= 0 then
      vim.api.nvim_win_set_cursor(0, { row, 0 })
    else
      -- Skip word chars backwards
      while idx > 0 and line:sub(idx, idx):match("[%w_]") do idx = idx - 1 end
      vim.api.nvim_win_set_cursor(0, { row, idx })
    end
  end
end


local function delete_word_backward()
  if not _G.is_editable_buffer(0) then return end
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
  if not _G.is_editable_buffer(0) then return end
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

-- Line Deletion (Shift+Delete & Ctrl+Shift+K like VS Code / Notepad)
_G.delete_line = function()
  if not _G.is_editable_buffer(0) then return end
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
_G.smart_page_down = function()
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
      if new_top > 0 then view.topline = new_top end
      pcall(vim.fn.winrestview, view)
    end
  end
  if vim.fn.mode() ~= "i" and vim.bo[buf].buftype == "" then
    vim.cmd("startinsert")
  end
end

_G.smart_page_up = function()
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
  if vim.fn.mode() ~= "i" and vim.bo[buf].buftype == "" then
    vim.cmd("startinsert")
  end
end


-- =============================================================================
-- MULTI-CURSOR & MULTI-EDIT ENGINE (VS Code-style Multi-Select & Multiedit)
-- =============================================================================
local mc_configured = false
local function set_autopairs_enabled(enabled)
  local ok_ap, ap = pcall(require, 'nvim-autopairs')
  local want = enabled and not (_G.minimal_prefs and _G.minimal_prefs.autoClosingBrackets == false)
  if ok_ap and ap then
    if want and ap.enable then pcall(ap.enable) elseif not want and ap.disable then pcall(ap.disable) end
  end
end
_G.set_autopairs_enabled = set_autopairs_enabled

-- Fallback simple auto-pairs (used only if nvim-autopairs is missing)
local function _fallback_autopairs_setup()
  local ok = pcall(require, 'nvim-autopairs')
  if ok then return end
  if _G.minimal_prefs and _G.minimal_prefs.autoClosingBrackets == false then return end
  if _G.minimal_prefs and _G.minimal_prefs.autoPairsFallback == false then return end
  local pair_map = { ["("]=")", ["["]="]", ["{"]="}", ['"']='"', ["'"] = "'" }
  for open_ch, close_ch in pairs(pair_map) do
    vim.keymap.set("i", open_ch, function()
      local col = vim.api.nvim_win_get_cursor(0)[2]
      local line = vim.api.nvim_get_current_line()
      local nextch = line:sub(col+1, col+1)
      if nextch == close_ch then return open_ch end
      return open_ch .. close_ch .. "<Left>"
    end, { expr = true, replace_keycodes = false, desc = "Auto pair (fallback)" })
  end
  vim.keymap.set("i", "<BS>", function()
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local line = vim.api.nvim_get_current_line()
    local prev = line:sub(col, col)
    local nxt = line:sub(col+1, col+1)
    for o, c in pairs(pair_map) do
      if prev == o and nxt == c then return "<Del><BS>" end
    end
    return "<BS>"
  end, { expr = true, replace_keycodes = true, desc = "Delete pair (fallback)" })
  -- Enter between pairs expands with indentation (VS Code style)
  vim.keymap.set("i", "<CR>", function()
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local line = vim.api.nvim_get_current_line()
    local prev = line:sub(col, col)
    local nxt = line:sub(col+1, col+1)
    for o, c in pairs(pair_map) do
      if prev == o and nxt == c then
        local indent = line:match("^%s*") or ""
        return "<CR>" .. indent .. "  <CR>" .. indent .. "<Up><End>"
      end
    end
    return "<CR>"
  end, { expr = true, replace_keycodes = true, desc = "Expand pair on Enter (fallback)" })
  -- Tab jumps over closing bracket
  vim.keymap.set("i", "<Tab>", function()
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local line = vim.api.nvim_get_current_line()
    local nxt = line:sub(col+1, col+1)
    for _, c in pairs(pair_map) do
      if nxt == c then return "<Right>" end
    end
    return "<Tab>"
  end, { expr = true, replace_keycodes = true, desc = "Jump over closing pair (fallback)" })
end
_G._fallback_autopairs_setup = _fallback_autopairs_setup

local function mc_visual_replace_char(ch)
  local ok_del, del_mod = pcall(require, "multiple-cursors.visual_mode.delete_yank_change_put")
  if ok_del and del_mod.c then
    del_mod.c()
    vim.api.nvim_feedkeys(ch, "ni", false)
  end
end

local function mc_visual_paste()
  local clip = vim.fn.getreg("+") or ""
  local lines = vim.split(clip, "\n", { plain = true })
  local ok_vc, vc_mod = pcall(require, "multiple-cursors.virtual_cursors")
  local ok_common, common = pcall(require, "multiple-cursors.common")
  if not (ok_vc and ok_common) then return end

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
    vim.cmd("startinsert!")
  else
    vim.cmd("startinsert")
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
    local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
    if p.inline_diagnostics ~= false and (p.inlineDiagnosticStyle == "virtual_lines" or p.inlineDiagnosticStyle == "current_line" or not p.inlineDiagnosticStyle) then
      pcall(vim.diagnostic.config, {
        virtual_lines = false,
        virtual_text = { prefix = " · ", spacing = 3, current_line = true },
      })
    end
    if p.inlayHints == true and vim.lsp and vim.lsp.inlay_hint then
      pcall(vim.lsp.inlay_hint.enable, false)
    end
    if vim.g.neovide then
      vim.g.neovide_cursor_trail_size = 0
      vim.g.neovide_cursor_animation_length = 0.015
      vim.g.neovide_cursor_short_animation_length = 0
    end
  else
    if _G.apply_minimal_diagnostic_config then
      pcall(_G.apply_minimal_diagnostic_config)
    end
    local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
    if p.inlayHints == true and vim.lsp and vim.lsp.inlay_hint then
      pcall(vim.lsp.inlay_hint.enable, true)
    end
    if _G.apply_neovide_instant_settings then
      pcall(_G.apply_neovide_instant_settings)
    end
    if _G.flush_mc_fold_refresh then
      pcall(_G.flush_mc_fold_refresh, buf)
    end
  end
end

local function ensure_multicursor()
  if mc_configured then return end
  mc_configured = true
  packadd_safe("multiple-cursors.nvim")
  local ok_mc, mc = pcall(require, "multiple-cursors")
  if ok_mc then
    local mc_custom_maps = {
      { { "i", "n", "x", "s" }, "<Esc>", nil },
      {
        { "i", "n", "x" },
        "<LeftMouse>",
        function()
          local mp = vim.fn.getmousepos()
          if mp and mp.winid > 0 and vim.api.nvim_win_is_valid(mp.winid) then
            local target_buf = vim.api.nvim_win_get_buf(mp.winid)
            local target_bt = vim.bo[target_buf].buftype
            local target_ft = vim.bo[target_buf].filetype
            if target_bt == "terminal" then
              _G.handle_escape()
              pcall(vim.api.nvim_set_current_win, mp.winid)
              pcall(vim.cmd, "startinsert")
              return
            end
            if target_ft == "NvimTree" then
              pcall(vim.api.nvim_set_current_win, mp.winid)
              return
            end
            _G.handle_escape()
            pcall(vim.api.nvim_set_current_win, mp.winid)
            if mp.line > 0 then
              local col = math.max(0, (mp.column or 1) - 1)
              pcall(vim.api.nvim_win_set_cursor, mp.winid, { mp.line, col })
            end
            pcall(vim.cmd, "startinsert")
          end
        end,
        "nowrap",
      },
      { { "x", "s" }, "<BS>", function() require("multiple-cursors.visual_mode.delete_yank_change_put").c() end, "nowrap" },
      { { "x", "s" }, "<Del>", function() require("multiple-cursors.visual_mode.delete_yank_change_put").c() end, "nowrap" },
      { { "x", "s" }, "<C-v>", mc_visual_paste, "nowrap" },
      { "i", { "<C-BS>", "<C-BackSpace>" }, function() delete_word_backward() end },
      { "i", { "<C-Del>", "<C-Delete>" }, function() delete_word_forward() end },
    }
    -- Allow direct typing over multi-cursor visual selections (VS Code behavior)
    local replace_chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-+=*/\\|!@#$%^&;:,." .. "?"
    for idx = 1, #replace_chars do
      local ch = replace_chars:sub(idx, idx)
      table.insert(mc_custom_maps, { { "x", "s" }, ch, function() mc_visual_replace_char(ch) end, "nowrap" })
    end
    table.insert(mc_custom_maps, { { "x", "s" }, "<Space>", function() mc_visual_replace_char(" ") end, "nowrap" })

    mc.setup({
      match_visible_only = false,
      pre_hook = function()
        vim.g.minimal_mc_active = true
        vim.opt.selection = "inclusive"
        set_autopairs_enabled(false)
        mc_set_fast_ui(true)
      end,
      post_hook = function()
        vim.g.minimal_mc_active = false
        vim.opt.selection = "exclusive"
        set_autopairs_enabled(true)
        mc_set_fast_ui(false, args.buf)
      end,
      custom_key_maps = mc_custom_maps,
    })
  end
end
vim.schedule(ensure_multicursor)

local function clear_multicursor_state(target_buf)
  local was_active = (vim.g.minimal_mc_active == true)
  local ok_m, mc_mod = pcall(require, "multiple-cursors")
  if ok_m and mc_mod.deinit then
    pcall(mc_mod.deinit, true)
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
  vim.opt.selection = "exclusive"
  set_autopairs_enabled(true)
  if was_active then
    mc_set_fast_ui(false, target_buf)
  end
end

vim.api.nvim_create_autocmd("BufLeave", {
  callback = function(args)
    if vim.g.minimal_mc_active then
      clear_multicursor_state(args.buf)
    end
  end,
})

local function step_back_one_char(lnum, col)
  if col <= 1 then return 1 end
  local line = vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or ""
  if #line == 0 then return 1 end
  local char_idx = vim.fn.charidx(line, math.min(col - 1, #line))
  if char_idx > 0 then
    return vim.fn.byteidx(line, char_idx - 1) + 1
  end
  return 1
end

local function step_forward_one_char(lnum, col)
  local line = vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or ""
  if #line == 0 then return col end
  local char_idx = vim.fn.charidx(line, col - 1)
  local next_idx = vim.fn.byteidx(line, char_idx + 1) + 1
  if next_idx <= col then
    next_idx = col + 1
  end
  if next_idx > #line + 1 then next_idx = #line + 1 end
  return next_idx
end

-- Convert an exclusive visual selection to an inclusive one WITHOUT leaving
-- visual mode. Leaving/re-entering visual mode (Esc + v) desyncs the
-- multiple-cursors plugin, which reads the selection synchronously.
local function step_forward_one_char(lnum, col)
  local line = vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or ""
  if #line == 0 then return col end
  local char_idx = vim.fn.charidx(line, col - 1)
  local next_idx = vim.fn.byteidx(line, char_idx + 1) + 1
  if next_idx <= col then
    next_idx = col + 1
  end
  if next_idx > #line + 1 then next_idx = #line + 1 end
  return next_idx
end

-- Convert an exclusive visual selection to an inclusive one WITHOUT leaving
-- visual mode. Leaving/re-entering visual mode (Esc + v) desyncs the
-- multiple-cursors plugin, which reads the selection synchronously.
local function normalize_to_inclusive_visual()
  local m = vim.fn.mode()
  if m ~= "v" and m ~= "V" then return end
  if vim.o.selection == "inclusive" then return end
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
  if #line == 0 then return nil end

  local idx = col0 + 1
  if idx > #line or not line:sub(idx, idx):match("[%w_]") then
    if col0 >= 1 and line:sub(col0, col0):match("[%w_]") then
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

_G._mc_select_word_v = function(row, s_col, e_col, then_all)
  vim.g.minimal_mc_active = true
  vim.opt.selection = "inclusive"
  vim.fn.cursor({ row, s_col, 0, s_col })
  vim.cmd("normal! v")
  vim.fn.cursor({ row, e_col, 0, e_col })
  if then_all then
    pcall(vim.cmd, "MultipleCursorsAddMatches")
  end
end

_G.multicursor_add_next = function()
  ensure_multicursor()
  local ok, mcp = pcall(require, "multiple-cursors")
  if not ok then return end
  local m = vim.fn.mode()
  if m == "s" or m == "S" or m == "\19" then
    local seq = vim.api.nvim_replace_termcodes("<C-g><Cmd>lua _G.multicursor_add_next()<CR>", true, false, true)
    vim.api.nvim_feedkeys(seq, "ni", false)
    return
  elseif m == "v" or m == "V" then
    normalize_to_inclusive_visual()
    vim.g.minimal_mc_active = true
  elseif m == "i" then
    local ok_vc, vc = pcall(require, "multiple-cursors.virtual_cursors")
    if not ok_vc or vc.get_num_virtual_cursors() == 0 then
      local row, s_col, e_col = find_word_bounds_at_cursor()
      if row then
        local seq = vim.api.nvim_replace_termcodes(
          string.format("<C-\\><C-n><Cmd>lua _G._mc_select_word_v(%d,%d,%d,false)<CR>", row, s_col, e_col),
          true, false, true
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

_G.multicursor_select_all = function()
  ensure_multicursor()
  local ok, _ = pcall(require, "multiple-cursors")
  if not ok then return end
  local m = vim.fn.mode()
  if m == "s" or m == "S" or m == "\19" then
    local seq = vim.api.nvim_replace_termcodes("<C-g><Cmd>lua _G.multicursor_select_all()<CR>", true, false, true)
    vim.api.nvim_feedkeys(seq, "ni", false)
    return
  elseif m == "v" or m == "V" then
    normalize_to_inclusive_visual()
  elseif m == "i" then
    local row, s_col, e_col = find_word_bounds_at_cursor()
    vim.opt.selection = "inclusive"
    vim.g.minimal_mc_active = true
    if row then
      local seq = vim.api.nvim_replace_termcodes(
        string.format("<C-\\><C-n><Cmd>lua _G._mc_select_word_v(%d,%d,%d,true)<CR>", row, s_col, e_col),
        true, false, true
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
local map = function(modes, lhs, rhs, opts)
  opts = opts or {}
  if type(rhs) == "function" then
    local orig_cb = rhs
    rhs = function(...)
      local ok, result = pcall(orig_cb, ...)
      if not ok then
        -- swallow silently
        return nil
      end
      return result
    end
  end
  return _orig_map(modes, lhs, rhs, opts)
end

-- Smart folding helper: if cursor sits on a block header line (foldlevel == 0)
-- whose next line opens a foldable block (foldlevel > 0), apply the fold on
-- the block body while keeping the cursor on the header line.
_G.fold_action = function(op)
  local w = vim.api.nvim_get_current_win()
  if not w or not vim.api.nvim_win_is_valid(w) then return end
  local b = vim.api.nvim_win_get_buf(w)
  if vim.bo[b].buftype ~= "" or vim.bo[b].filetype == "NvimTree" or vim.bo[b].filetype == "minimal_home" then
    return
  end
  if not vim.wo[w].foldenable then
    vim.notify("Enable Folding in Settings (Editor → Enable Folding)", vim.log.levels.INFO)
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
map("n", "za", function() _G.fold_action("za") end, { desc = "Fold: toggle under cursor" })
map("n", "zo", function() _G.fold_action("zo") end, { desc = "Fold: open under cursor" })
map("n", "zc", function() _G.fold_action("zc") end, { desc = "Fold: close under cursor" })
map("n", "<leader>za", function() _G.fold_action("za") end, { desc = "Fold: toggle under cursor" })
map("n", "<leader>zo", function() _G.fold_action("zo") end, { desc = "Fold: open under cursor" })
map("n", "<leader>zc", function() _G.fold_action("zc") end, { desc = "Fold: close under cursor" })
map("n", "<leader>zM", function() _G.fold_action("zM") end, { desc = "Fold: close all" })
map("n", "<leader>zR", function() _G.fold_action("zR") end, { desc = "Fold: open all" })
map({ "i", "n", "v", "s" }, "<C-S-[>", function() _G.fold_action("zc") end, { desc = "Fold: close block under cursor" })
map({ "i", "n", "v", "s" }, "<C-{>", function() _G.fold_action("zc") end, { desc = "Fold: close block under cursor" })
map({ "i", "n", "v", "s" }, "<C-S-]>", function() _G.fold_action("zo") end, { desc = "Fold: open block under cursor" })
map({ "i", "n", "v", "s" }, "<C-}>", function() _G.fold_action("zo") end, { desc = "Fold: open block under cursor" })

-- Ctrl+C and Ctrl+X Line/Selection Behavior
local function copy_action()
  local buf = vim.api.nvim_get_current_buf()
  local ft = vim.bo[buf].filetype
  if ft == "NvimTree" or ft == "minimal_home" or vim.b[buf].is_picker then return end
  local mode = vim.fn.mode()
  if mode == "s" or mode == "v" or mode == "V" or mode == "\22" then
    if mode == "s" then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    pcall(vim.cmd, 'normal! "+y')
    if _G.is_editable_buffer(buf) or vim.bo[buf].buftype == "terminal" then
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
  if not _G.is_editable_buffer(buf) then
    copy_action()
    return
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

map({ "i", "n", "s", "x" }, "<C-c>", copy_action, { desc = "Copy Selection or Current Line" })
map({ "i", "n", "s", "x" }, "<C-x>", cut_action, { desc = "Cut Selection or Current Line" })

-- Paste (Ctrl+V) — safe in all modes (never triggers Normal-mode redo <C-r>)
local function _schedule_format_after_paste()
  local p = _G.minimal_prefs or {}
  if not p.formatOnPaste then return end
  vim.schedule(function()
    vim.schedule(function()
      pcall(_G.format_buffer, { bufnr = vim.api.nvim_get_current_buf(), silent = true, timeout_ms = 1500, skip_auto_imports = true })
    end)
  end)
end

map("i", "<C-v>", function()
  if _G.is_editable_buffer(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-r><C-o>+", true, false, true), "n", false)
    _schedule_format_after_paste()
  end
end, { desc = "Paste Clipboard" })
map("n", "<C-v>", function()
  if _G.is_editable_buffer(0) then
    pcall(vim.cmd, 'normal! "+p')
    pcall(vim.cmd, "startinsert")
    _schedule_format_after_paste()
  end
end, { desc = "Paste Clipboard" })
map("s", "<C-v>", function()
  if _G.is_editable_buffer(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<C-g>"+p<cmd>startinsert<cr>', true, false, true), "n", false)
    _schedule_format_after_paste()
  end
end, { desc = "Paste Over Selection" })
map("x", "<C-v>", function()
  if _G.is_editable_buffer(0) then
    pcall(vim.cmd, 'normal! "+p')
    pcall(vim.cmd, "startinsert")
    _schedule_format_after_paste()
  end
end, { desc = "Paste Over Selection" })

-- Undo (Ctrl+U & Ctrl+Z)
local function safe_undo()
  if not _G.is_editable_buffer(0) then return end
  pcall(vim.cmd, "silent! undo")
  pcall(vim.cmd, "startinsert")
end
local function safe_redo()
  if not _G.is_editable_buffer(0) then return end
  pcall(vim.cmd, "silent! redo")
  pcall(vim.cmd, "startinsert")
end
map({ "i", "n", "v", "s" }, "<C-u>", safe_undo, { desc = "Undo Last Action" })
map({ "i", "n", "v", "s" }, "<C-z>", safe_undo, { desc = "Undo Last Action" })

-- Redo (Ctrl+Y & Ctrl+Shift+Z)
map({ "i", "n", "v", "s" }, "<C-y>", safe_redo, { desc = "Redo" })
map({ "i", "n", "v", "s" }, "<C-S-z>", safe_redo, { desc = "Redo" })
map({ "i", "n", "v", "s" }, "<C-S-Z>", safe_redo, { desc = "Redo" })

-- Robust Save File Handler: Supports named, unnamed (floating Save As), directory auto-creation, and sync format/imports
_G.save_file = function(opts)
  opts = opts or {}
  local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then return end

  local bt = vim.bo[bufnr].buftype
  local ft = vim.bo[bufnr].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[bufnr].is_homescreen or vim.b[bufnr].is_picker then
    return
  end

  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" then
    if _G.save_file_as then
      _G.save_file_as(bufnr)
    end
    return
  end

  -- Ensure parent directory exists
  local dir = vim.fn.fnamemodify(name, ":p:h")
  if dir and dir ~= "" and vim.fn.isdirectory(dir) == 0 then
    pcall(vim.fn.mkdir, dir, "p")
  end

  -- Respect formatOnSave, autoImportsOnSave, and trimTrailingWhitespaceOnSave preferences
  local p = _G.minimal_prefs or {}
  if p.trimTrailingWhitespaceOnSave == true then
    pcall(vim.api.nvim_buf_call, bufnr, function()
      local view = vim.fn.winsaveview()
      vim.cmd([[silent! keeppatterns %s/\s\+$//e]])
      vim.fn.winrestview(view)
    end)
  end
  if p.formatOnSave ~= false then
    vim.b[bufnr].just_formatted = true
    pcall(_G.format_buffer, {
      bufnr = bufnr,
      silent = true,
      timeout_ms = 1500,
      skip_auto_imports = (p.autoImportsOnSave == false),
    })
  elseif p.autoImportsOnSave ~= false and _G.organize_lsp_imports then
    pcall(_G.organize_lsp_imports, bufnr)
  end

  local ok, err = pcall(function()
    vim.api.nvim_buf_call(bufnr, function()
      vim.cmd("silent! write!")
    end)
  end)

  if ok then
    pcall(function()
      vim.bo[bufnr].modified = false
    end)
    local fname = vim.fn.fnamemodify(name, ":t")
    vim.notify("Saved " .. fname, vim.log.levels.INFO)
    -- Notify nvim-tree of file write
    if package.loaded["nvim-tree"] then
      local ok_t, t_api = pcall(require, "nvim-tree.api")
      if ok_t and t_api.tree and pcall(t_api.tree.is_visible) and t_api.tree.is_visible() then
        pcall(t_api.tree.reload)
      end
    end
  else
    vim.notify("Save failed: " .. tostring(err), vim.log.levels.ERROR)
  end

  pcall(vim.cmd, "startinsert")
end

-- Automatically create parent directories on save if they don't exist, and auto-format
vim.api.nvim_create_autocmd("BufWritePre", {
  callback = function(args)
    if args.file and args.file ~= "" and not args.file:match("^%a+://") then
      local dir = vim.fn.fnamemodify(args.file, ":p:h")
      if dir and dir ~= "" and vim.fn.isdirectory(dir) == 0 then
        pcall(vim.fn.mkdir, dir, "p")
      end
    end
    if args.buf and vim.api.nvim_buf_is_valid(args.buf) and vim.bo[args.buf].buftype == "" and vim.bo[args.buf].modifiable then
      local p = _G.minimal_prefs or {}
      if not vim.b[args.buf].just_formatted then
        if p.formatOnSave ~= false then
          pcall(_G.format_buffer, {
            bufnr = args.buf,
            silent = true,
            timeout_ms = 1500,
            skip_auto_imports = (p.autoImportsOnSave == false),
          })
        elseif p.autoImportsOnSave ~= false and _G.organize_lsp_imports then
          pcall(_G.organize_lsp_imports, args.buf)
        end
        if p.trimTrailingWhitespaceOnSave == true then
          local pre_folds = {}
          if _G.capture_closed_folds then
            for _, w in ipairs(vim.fn.win_findbuf(args.buf)) do
              pre_folds[w] = _G.capture_closed_folds(w)
            end
          end
          pcall(vim.api.nvim_buf_call, args.buf, function()
            local view = vim.fn.winsaveview()
            vim.cmd([[silent! keeppatterns %s/\s\+$//e]])
            vim.fn.winrestview(view)
          end)
          if _G.refresh_folds_preserving_closed then
            for w, closed in pairs(pre_folds) do
              _G.refresh_folds_preserving_closed(w, closed)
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
  _G.save_file()
end, { desc = "Auto-Import, Format & Save File" })

vim.api.nvim_create_user_command("Save", function() _G.save_file() end, { desc = "Save File" })
vim.api.nvim_create_user_command("SaveFile", function() _G.save_file() end, { desc = "Save File" })

-- Format Code (Alt+Shift+F & Ctrl+Shift+I)
map({ "i", "n", "v", "s" }, "<M-F>", _G.format_buffer, { desc = "Format Document" })
map({ "i", "n", "v", "s" }, "<M-S-f>", _G.format_buffer, { desc = "Format Document" })
map({ "i", "n", "v", "s" }, "<M-S-F>", _G.format_buffer, { desc = "Format Document" })
map({ "i", "n", "v", "s" }, "<A-F>", _G.format_buffer, { desc = "Format Document" })
map({ "i", "n", "v", "s" }, "<A-S-f>", _G.format_buffer, { desc = "Format Document" })
map({ "i", "n", "v", "s" }, "<A-S-F>", _G.format_buffer, { desc = "Format Document" })
map({ "i", "n", "v", "s" }, "<C-S-i>", _G.format_buffer, { desc = "Format Document" })
map({ "i", "n", "v", "s" }, "<C-S-I>", _G.format_buffer, { desc = "Format Document" })

vim.api.nvim_create_user_command("Format", function() _G.format_buffer() end, { desc = "Format Document" })
vim.api.nvim_create_user_command("FormatDocument", function() _G.format_buffer() end, { desc = "Format Document" })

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
  if vim.bo[buf].filetype == "NvimTree"
    or vim.bo[buf].buftype == "terminal"
    or vim.bo[buf].filetype == "minimal_home"
    or vim.b[buf].is_picker
    or not vim.bo[buf].modifiable
  then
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
      vim.api.nvim_win_set_cursor(0, { r1, #(sel_lines[1]) - #suffix })
      if suffix == "" then
        vim.cmd("startinsert!")
      else
        vim.cmd("startinsert")
      end
    else
      vim.cmd("normal gc")
      vim.cmd("startinsert")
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
    if suffix == "" then
      vim.cmd("startinsert!")
    else
      vim.cmd("startinsert")
    end
  else
    vim.cmd("normal gcc")
    vim.cmd("startinsert")
  end
end

map({ "i", "n", "v", "s" }, "<C-/>", toggle_comment, { desc = "Toggle Comment" })
map({ "i", "n", "v", "s" }, "<C-_>", toggle_comment, { desc = "Toggle Comment" })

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
  if line_count == 0 then return nil end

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

_G.toggle_block_comment = function()
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then return end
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
      vim.cmd("startinsert")
      return
    end

    local ok, text_lines = pcall(vim.api.nvim_buf_get_text, buf, s_row, s_col, e_row, e_col, {})
    if not ok or #text_lines == 0 then
      vim.cmd("startinsert")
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
    vim.cmd("startinsert")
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
    vim.cmd("startinsert")
  end
end

map({ "i", "n", "v", "s" }, "<M-A>", _G.toggle_block_comment, { desc = "Toggle Multiline Block Comment" })
map({ "i", "n", "v", "s" }, "<M-S-a>", _G.toggle_block_comment, { desc = "Toggle Multiline Block Comment" })
map({ "i", "n", "v", "s" }, "<M-S-A>", _G.toggle_block_comment, { desc = "Toggle Multiline Block Comment" })

-- Indent / Unindent Line or Selection (Ctrl+] adds a tab space, Ctrl+[ removes one tab space)
_G.indent_line_or_selection = function(delta)
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].filetype == "NvimTree"
    or vim.bo[buf].buftype == "terminal"
    or vim.bo[buf].filetype == "minimal_home"
    or vim.b[buf].is_picker
    or not vim.bo[buf].modifiable
  then
    return
  end

  local sw = vim.bo[buf].shiftwidth > 0 and vim.bo[buf].shiftwidth or vim.bo[buf].tabstop
  if not sw or sw <= 0 then sw = 2 end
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
      vim.cmd("startinsert")
    end
  end
end

map({ "i", "n", "v", "s" }, "<C-]>", function() _G.indent_line_or_selection(1) end, { desc = "Indent Line or Selection" })
map({ "i", "n", "v", "s" }, "<C-[>", function() _G.indent_line_or_selection(-1) end, { desc = "Unindent Line or Selection" })
map({ "i", "n", "v", "s" }, "<S-Tab>", function() _G.indent_line_or_selection(-1) end, { desc = "Unindent Line or Selection" })

-- New File (Ctrl+N)
map({ "i", "n", "v", "s" }, "<C-n>", function() _G.homescreen_new_file() end, { desc = "New File" })

-- Select All (Ctrl+A): Selects entire buffer safely in editable buffers only
map({ "i", "n", "v", "s" }, "<C-a>", function()
  local buf = vim.api.nvim_get_current_buf()
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[buf].is_picker or vim.b[buf].is_homescreen then
    return
  end
  local last_row = vim.api.nvim_buf_line_count(buf)
  local last_line = vim.api.nvim_buf_get_lines(buf, last_row - 1, last_row, false)[1] or ""
  if last_row == 1 and last_line == "" then return end
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>gg0vG$<C-g>", true, false, true), "n", false)
end, { desc = "Select All" })

-- Selection Deletion (Backspace & Delete in Select and Visual modes)
map("s", "<BS>", '<C-g>"_d<cmd>startinsert<cr>', { desc = "Delete Selection" })
map("s", "<Del>", '<C-g>"_d<cmd>startinsert<cr>', { desc = "Delete Selection" })
map("x", "<BS>", '"_d<cmd>startinsert<cr>', { desc = "Delete Selection" })
map("x", "<Del>", '"_d<cmd>startinsert<cr>', { desc = "Delete Selection" })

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
  if not ok_set then return false end

  local new_e_row = e_row + 1
  local cur_line = vim.api.nvim_buf_get_lines(buf, e_row, e_row + 1, false)[1] or ""
  local max_col = #cur_line
  local new_e_col = (s_row == e_row and (e_col + #open_ch + #close_ch) or (#lines[#lines]))
  return true, new_e_row, new_e_col, max_col
end

local function surround_selection(open_ch, close_ch)
  local buf = vim.api.nvim_get_current_buf()
  if not is_editable_buffer(buf) then return end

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
    vim.cmd("startinsert")
    return
  end

  if new_e_col >= max_col then
    vim.api.nvim_win_set_cursor(0, { new_e_row, math.max(0, max_col - 1) })
    vim.cmd("startinsert!")
  else
    vim.api.nvim_win_set_cursor(0, { new_e_row, new_e_col })
    vim.cmd("startinsert")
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
  if m ~= "s" and m ~= "S" and m ~= "\19" then return false end
  if vim.snippet and vim.snippet.active and vim.snippet.active() then
    return true
  end
  local ls = package.loaded["luasnip"]
  if not ls or not (ls.session and ls.session.current_nodes) then return false end
  local buf = vim.api.nvim_get_current_buf()
  local node = ls.session.current_nodes[buf]
  if not node or not node.mark or not node.mark.pos_begin_end then return false end
  local ok, b, e = pcall(function() return node.mark:pos_begin_end() end)
  if not ok or not b or not e then return false end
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
    if is_active_snippet_placeholder_selection() or (in_select and _G.minimal_prefs and _G.minimal_prefs.surroundSelection == false) then
      -- Replace active snippet placeholders (e.g. gopls `name string`) instead of wrapping them in quotes/brackets.
      -- Queue key BEFORE typeahead with remap ("mi") so autopairs runs, then prepend noremap delete-select ("ni").
      local replace_keys = vim.api.nvim_replace_termcodes('<C-g>"_c', true, false, true)
      vim.api.nvim_feedkeys(key, "mi", false)
      vim.api.nvim_feedkeys(replace_keys, "ni", false)
      return
    end
    if _G.minimal_prefs and _G.minimal_prefs.surroundSelection == false then
      local fallback = key
      vim.api.nvim_feedkeys(fallback, "ni", false)
      return
    end
    surround_selection(pair[1], pair[2])
  end, { desc = "Surround Selection with " .. pair[1] .. pair[2] })
end

-- Word Navigation (Ctrl+Left / Ctrl+Right)
map({ "i", "n" }, "<C-Right>", _G.move_word_right, { desc = "Jump Word Right" })
map({ "i", "n" }, "<C-Left>", _G.move_word_left, { desc = "Jump Word Left" })

-- Arrow Selection (Shift+Up / Down / Left / Right — expr mappings stay cleanly in Select mode without boundary errors)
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
  if m == "i" then
    return "<C-o>v" .. motion .. "<C-g>"
  elseif m == "s" or m == "S" then
    return "<C-g>" .. motion .. "<C-g>"
  elseif m == "n" then
    return "v" .. motion .. "<C-g>"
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
for _, nav in ipairs({ "<Up>", "<Down>", "<Left>", "<Right>", "<Home>", "<End>" }) do
  map("s", nav, function()
    local cur = vim.api.nvim_win_get_cursor(0)
    local line = vim.api.nvim_get_current_line()
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g><Esc>", true, false, true), "nx", false)
    if cur[2] >= #line then
      vim.cmd("startinsert!")
    else
      vim.cmd("startinsert")
    end
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(nav, true, false, true), "n", false)
  end, { desc = "Exit Selection and Move" })
end
map("s", "<C-Left>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  vim.cmd("startinsert")
  _G.move_word_left()
end, { desc = "Exit Selection and Jump Word Left" })
map("s", "<C-Right>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  vim.cmd("startinsert")
  _G.move_word_right()
end, { desc = "Exit Selection and Jump Word Right" })

-- Word Selection (Ctrl+Shift+Right / Ctrl+Shift+Left) -- VS Code style, expr-based so selection extends reliably
local function ctrl_shift_word_select_expr(dir)
  local m = vim.fn.mode()
  local motion = (dir == "right") and "w" or "b"
  if m == "i" then
    return "<C-o>v" .. motion .. "<C-g>"
  elseif m == "s" or m == "S" then
    return "<C-g>" .. motion .. "<C-g>"
  elseif m == "n" then
    return "v" .. motion .. "<C-g>"
  end
  return motion
end
for _, lhs in ipairs({ "<C-S-Right>", "<S-C-Right>" }) do
  map({ "i", "n", "s", "v", "x" }, lhs, function() return ctrl_shift_word_select_expr("right") end, { expr = true, replace_keycodes = true, desc = "Select Word Right" })
end
for _, lhs in ipairs({ "<C-S-Left>", "<S-C-Left>" }) do
  map({ "i", "n", "s", "v", "x" }, lhs, function() return ctrl_shift_word_select_expr("left") end, { expr = true, replace_keycodes = true, desc = "Select Word Left" })
end

-- Word Deletion (Ctrl+Backspace & Ctrl+Delete across all modes)
map({ "i", "n", "s" }, "<C-BS>", delete_word_backward, { desc = "Delete Word Backward" })
map({ "i", "n", "s" }, "<C-BackSpace>", delete_word_backward, { desc = "Delete Word Backward" })
map({ "i", "n", "s" }, "<M-BS>", delete_word_backward, { desc = "Delete Word Backward" })
map({ "i", "n", "s" }, "<M-BackSpace>", delete_word_backward, { desc = "Delete Word Backward" })

map({ "i", "n", "s" }, "<C-Del>", delete_word_forward, { desc = "Delete Word Forward" })
map({ "i", "n", "s" }, "<C-Delete>", delete_word_forward, { desc = "Delete Word Forward" })
map({ "i", "n", "s" }, "<M-Del>", delete_word_forward, { desc = "Delete Word Forward" })
map({ "i", "n", "s" }, "<M-Delete>", delete_word_forward, { desc = "Delete Word Forward" })

-- Line Deletion (Shift+Delete & Ctrl+Shift+Delete - keep Ctrl+Shift+K dedicated to Font Picker chord)
map({ "i", "n", "v", "s" }, "<S-Del>", _G.delete_line, { desc = "Delete Line or Selection" })
map({ "i", "n", "v", "s" }, "<S-Delete>", _G.delete_line, { desc = "Delete Line or Selection" })
map({ "i", "n", "v", "s" }, "<C-S-Del>", _G.delete_line, { desc = "Delete Line or Selection" })
map({ "i", "n", "v", "s" }, "<C-S-Delete>", _G.delete_line, { desc = "Delete Line or Selection" })
map({ "i", "n", "v", "s" }, "<S-kDel>", _G.delete_line, { desc = "Delete Line or Selection" })
map({ "i", "n", "v", "s" }, "<C-S-kDel>", _G.delete_line, { desc = "Delete Line or Selection" })

-- Shift + BackSpace
map({ "i", "n" }, "<S-BS>", "<BS>", { desc = "Backspace" })
map({ "i", "n" }, "<S-BackSpace>", "<BS>", { desc = "Backspace" })
map({ "v", "s" }, "<S-BS>", '<C-g>"_d<cmd>startinsert<cr>', { desc = "Delete Selection" })
map({ "v", "s" }, "<S-BackSpace>", '<C-g>"_d<cmd>startinsert<cr>', { desc = "Delete Selection" })

-- Universal Paste: Shift+Insert
map({ "i", "n", "v", "s" }, "<S-Insert>", '<cmd>startinsert<cr><C-r><C-o>+', { desc = "Paste from Clipboard" })
map({ "i", "n", "v", "s" }, "<S-kInsert>", '<cmd>startinsert<cr><C-r><C-o>+', { desc = "Paste from Clipboard" })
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
      _G.show_code_actions()
      return
    end
    local bad = ""
    if vim.wo.spell then
      local ok_sb, sb = pcall(vim.fn.spellbadword)
      if ok_sb and type(sb) == "table" then bad = sb[1] or "" end
    end
    if has_ca and bad == "" then
      _G.show_code_actions()
      return
    end
  end
  _G.open_quick_fix_spell()
end
map({ "i", "n", "v", "s" }, "<C-.>", smart_quick_fix, { desc = "Quick Fix / Auto Import / Spell" })
map({ "i", "n", "v", "s" }, "<C-Period>", smart_quick_fix, { desc = "Quick Fix / Auto Import / Spell" })

-- Home / End Navigation
map("i", "<Home>", "<C-o>0", { desc = "Line Start" })
map("i", "<End>", "<C-o>$", { desc = "Line End" })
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

  if at_edge then return "" end

  local motion = ({ home = "0", ["end"] = "$", doc_home = "gg0", doc_end = "G$" })[kind]
  if m == "i" then return "<C-o>v" .. motion .. "<C-g>" end
  if m == "s" or m == "S" then return "<C-g>" .. motion .. "<C-g>" end
  if m == "n" then return "v" .. motion .. "<C-g>" end
  return motion
end

map({ "i", "s", "n" }, "<S-Home>", function() return shift_home_end_expr("home") end, { expr = true, replace_keycodes = true, desc = "Select to Line Start" })
map({ "i", "s", "n" }, "<S-End>", function() return shift_home_end_expr("end") end, { expr = true, replace_keycodes = true, desc = "Select to Line End" })
map({ "i", "s", "n" }, "<C-S-Home>", function() return shift_home_end_expr("doc_home") end, { expr = true, replace_keycodes = true, desc = "Select to Document Start" })
map({ "i", "s", "n" }, "<C-S-End>", function() return shift_home_end_expr("doc_end") end, { expr = true, replace_keycodes = true, desc = "Select to Document End" })

-- Line Insertion (Ctrl+Enter & Ctrl+Shift+Enter)
map("i", "<C-CR>", function()
  if _G.is_editable_buffer(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-o>o", true, false, true), "n", false)
  end
end, { desc = "Insert Line Below" })
map("i", "<C-S-CR>", function()
  if _G.is_editable_buffer(0) then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-o>O", true, false, true), "n", false)
  end
end, { desc = "Insert Line Above" })

-- Live In-File Find & Replace (Ctrl+F / Ctrl+H)
map({ "i", "n", "v", "s" }, "<C-f>", function()
  local f = _G.fresh()
  if f and f.open_find_replace then f.open_find_replace(false) end
end, { desc = "Find in File" })
map({ "i", "n", "v", "s" }, "<C-h>", function()
  local f = _G.fresh()
  if f and f.open_find_replace then f.open_find_replace(true) end
end, { desc = "Find & Replace in File" })

-- Quick Open (Ctrl+P / Ctrl+O Exact Path), Command Palette (Ctrl+Shift+P), Document Symbols (Ctrl+Shift+O)
map({ "i", "n", "v", "s", "t" }, "<C-p>", function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end, { desc = "Keyboard Shortcuts" })
map({ "i", "s", "v", "t" }, "<C-o>", function() if _G.open_file_finder then _G.open_file_finder("", { title = " Open File or Exact Path " }) end end, { desc = "Open File or Exact Path" })
if not (_G.minimal_prefs and _G.minimal_prefs.modalVimMode) then
  map("n", "<C-o>", function() if _G.open_file_finder then _G.open_file_finder("", { title = " Open File or Exact Path " }) end end, { desc = "Open File or Exact Path" })
end
map({ "i", "n", "v", "s", "t" }, "<C-S-p>", function() if _G.open_file_finder then _G.open_file_finder(">") end end, { desc = "Command Palette" })
map({ "i", "n", "v", "s", "t" }, "<C-S-P>", function() if _G.open_file_finder then _G.open_file_finder(">") end end, { desc = "Command Palette" })
map({ "i", "n", "v", "s" }, "<C-S-o>", function() _G.open_file_finder("@") end, { desc = "Go to Symbol in File" })
map({ "i", "n", "v", "s" }, "<C-S-O>", function() _G.open_file_finder("@") end, { desc = "Go to Symbol in File" })

-- LSP Go to Definition (F12), Find References (Shift+F12), Jump Back (Alt+-)
map({ "i", "n", "v", "s" }, "<F12>", function()
  local f = _G.fresh()
  if f and f.goto_definition then f.goto_definition() end
end, { desc = "Go to Definition" })
map({ "i", "n", "v", "s" }, "<S-F12>", function()
  local f = _G.fresh()
  if f and f.find_references then f.find_references() end
end, { desc = "Find References" })
map({ "i", "n", "v", "s" }, "<M-->", function()
  local f = _G.fresh()
  if f and f.jump_back then f.jump_back() end
end, { desc = "Jump Back" })

-- Case Conversion (Alt+U Uppercase / Alt+L Lowercase) & Block Selection (Ctrl+Shift+B)
map({ "i", "n", "v", "s" }, "<M-u>", function()
  local f = _G.fresh()
  if f and f.convert_case then f.convert_case(true) end
end, { desc = "Transform to Uppercase" })
map({ "i", "n", "v", "s" }, "<M-l>", function()
  local f = _G.fresh()
  if f and f.convert_case then f.convert_case(false) end
end, { desc = "Transform to Lowercase" })
-- Simple fallback when WM intercepts Alt+U/Alt+L
map({ "i", "n", "v", "s" }, "<F7>", function()
  local f = _G.fresh()
  if f and f.convert_case then f.convert_case(true) end
end, { desc = "Transform to Uppercase" })
map({ "i", "n", "v", "s" }, "<F8>", function()
  local f = _G.fresh()
  if f and f.convert_case then f.convert_case(false) end
end, { desc = "Transform to Lowercase" })
map({ "i", "n", "v", "s" }, "<C-S-b>", function()
  local f = _G.fresh()
  if f and f.block_select then return f.block_select("down") end
  return ""
end, { expr = true, replace_keycodes = true, desc = "Column / Block Selection" })
map({ "i", "n", "v", "s" }, "<C-S-B>", function()
  local f = _G.fresh()
  if f and f.block_select then return f.block_select("down") end
  return ""
end, { expr = true, replace_keycodes = true, desc = "Column / Block Selection" })

-- Split Panes (Ctrl+\ Split Right, Ctrl+K Ctrl+\ Split Down)
map({ "i", "n", "v", "s" }, "<C-\\>", function()
  local f = _G.fresh()
  if f and f.split_editor then f.split_editor(true) end
end, { desc = "Split Editor Right" })
map({ "i", "n", "v", "s" }, "<C-k><C-\\>", function()
  local f = _G.fresh()
  if f and f.split_editor then f.split_editor(false) end
end, { desc = "Split Editor Down" })

-- User Commands for Fresh Features & Toggles
vim.api.nvim_create_user_command("QuickOpen", function() _G.open_file_finder("") end, {})
vim.api.nvim_create_user_command("OpenPath", function(opts)
  local arg = vim.trim(opts.args or "")
  if arg == "" then
    if _G.open_file_finder then
      _G.open_file_finder("", { title = " Open File or Exact Path " })
    end
    return
  end
  local resolved = _G.resolve_input_path and _G.resolve_input_path(arg) or vim.fn.fnamemodify(arg, ":p")
  if vim.fn.isdirectory(resolved) == 1 then
    if _G.open_workspace_folder then _G.open_workspace_folder(resolved) end
    return
  end
  local pdir = vim.fn.fnamemodify(resolved, ":h")
  if pdir and pdir ~= "" and vim.fn.isdirectory(pdir) == 0 then
    pcall(vim.fn.mkdir, pdir, "p")
  end
  pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(resolved))
  pcall(vim.cmd, "startinsert")
end, { nargs = "?", complete = "file" })
vim.api.nvim_create_user_command("CommandPalette", function() _G.open_file_finder(">") end, {})
vim.api.nvim_create_user_command("DocumentSymbols", function() _G.open_file_finder("@") end, {})
vim.api.nvim_create_user_command("FindReplace", function()
  local f = _G.fresh()
  if f and f.open_find_replace then f.open_find_replace(true) end
end, {})
vim.api.nvim_create_user_command("GoToDefinition", function()
  local f = _G.fresh()
  if f and f.goto_definition then f.goto_definition() end
end, {})
vim.api.nvim_create_user_command("FindReferences", function()
  local f = _G.fresh()
  if f and f.find_references then f.find_references() end
end, {})
vim.api.nvim_create_user_command("SpellToggle", function()
  local f = _G.fresh()
  if f and f.toggle_spell_check then f.toggle_spell_check() end
end, {})
vim.api.nvim_create_user_command("ToggleRelativeNumbers", function()
  local f = _G.fresh()
  if f and f.toggle_relative_numbers then f.toggle_relative_numbers() end
end, {})
vim.api.nvim_create_user_command("ToggleBreadcrumbs", function()
  local f = _G.fresh()
  if f and f.toggle_breadcrumbs then f.toggle_breadcrumbs() end
end, {})
vim.api.nvim_create_user_command("ToggleIndentGuides", function()
  local f = _G.fresh()
  if f and f.toggle_indent_guides then f.toggle_indent_guides() end
end, {})
vim.api.nvim_create_user_command("ToggleInlineDiagnostics", function()
  local f = _G.fresh()
  if f and f.toggle_inline_diagnostics then f.toggle_inline_diagnostics() end
end, {})
vim.api.nvim_create_user_command("CycleInlineDiagnosticStyle", function()
  local f = _G.fresh()
  if f and f.cycle_inline_diagnostic_style then f.cycle_inline_diagnostic_style() end
end, {})
vim.api.nvim_create_user_command("ToggleWordWrap", function()
  local f = _G.fresh()
  if f and f.toggle_word_wrap then f.toggle_word_wrap() end
end, {})
vim.api.nvim_create_user_command("DiffFile", function()
  local f = _G.fresh()
  if f and f.git_action then f.git_action("diff") end
end, {})

-- Project Search & Replace (Ctrl+Shift+F)
map({ "i", "n", "v", "s", "t" }, "<C-S-f>", function() _G.open_project_search() end, { desc = "Project Search & Replace" })
map({ "i", "n", "v", "s", "t" }, "<C-S-F>", function() _G.open_project_search() end, { desc = "Project Search & Replace" })
map({ "i", "n", "v", "s", "t" }, "<M-S-f>", function() _G.open_project_search() end, { desc = "Project Search & Replace" })
map({ "i", "n", "v", "s", "t" }, "<A-S-f>", function() _G.open_project_search() end, { desc = "Project Search & Replace" })

-- Recent Files Switcher (Ctrl+E / Alt+E)
map({ "i", "n", "v", "s", "t" }, "<C-e>", function() _G.open_recent_files_picker() end, { desc = "Recent Files Switcher" })
map({ "i", "n", "v", "s", "t" }, "<M-e>", function() _G.open_recent_files_picker() end, { desc = "Recent Files Switcher" })
map({ "i", "n", "v", "s", "t" }, "<A-e>", function() _G.open_recent_files_picker() end, { desc = "Recent Files Switcher" })

-- Hover Documentation Card (Alt+H / Ctrl+K Ctrl+I)
map({ "i", "n", "v", "s" }, "<M-h>", function() _G.show_hover_doc() end, { desc = "Hover Documentation Card" })
map({ "i", "n", "v", "s" }, "<A-h>", function() _G.show_hover_doc() end, { desc = "Hover Documentation Card" })
map({ "i", "n", "v", "s", "t" }, "<C-k><C-i>", function() _G.show_hover_doc() end, { desc = "Hover Documentation Card" })
map({ "i", "n", "v", "s", "t" }, "<C-k>i", function() _G.show_hover_doc() end, { desc = "Hover Documentation Card" })
map({ "i", "n", "v", "s", "t" }, "<C-k><C-I>", function() _G.show_hover_doc() end, { desc = "Hover Documentation Card" })
map({ "i", "n", "v", "s", "t" }, "<C-k>I", function() _G.show_hover_doc() end, { desc = "Hover Documentation Card" })

-- Quick-Fix & Code Actions (Alt+Enter)
map({ "i", "n", "v", "s" }, "<M-CR>", function() _G.show_code_actions() end, { desc = "Quick-Fix & Code Actions" })
map({ "i", "n", "v", "s" }, "<A-CR>", function() _G.show_code_actions() end, { desc = "Quick-Fix & Code Actions" })
map({ "i", "n", "v", "s" }, "<M-Enter>", function() _G.show_code_actions() end, { desc = "Quick-Fix & Code Actions" })
map({ "i", "n", "v", "s" }, "<A-Enter>", function() _G.show_code_actions() end, { desc = "Quick-Fix & Code Actions" })

-- Instant Symbol Rename (F2 / Ctrl+Shift+R)
map({ "i", "n", "v", "s", "t" }, "<F2>", function()
  local cur = vim.api.nvim_get_current_buf()
  if cur and vim.api.nvim_buf_is_valid(cur) and vim.bo[cur].buftype == "terminal" and _G.rename_terminal_tab then
    _G.rename_terminal_tab()
  else
    _G.rename_symbol()
  end
end, { desc = "Rename Symbol / Terminal Tab" })
map({ "i", "n", "v", "s" }, "<C-S-r>", function() _G.rename_symbol() end, { desc = "Rename Symbol" })
map({ "i", "n", "v", "s" }, "<C-S-R>", function() _G.rename_symbol() end, { desc = "Rename Symbol" })

-- Zen / Focus Mode (F11 / Ctrl+K Z)
map({ "i", "n", "v", "s", "t" }, "<F11>", function() _G.toggle_zen_mode() end, { desc = "Toggle Zen Mode" })
map({ "i", "n", "v", "s", "t" }, "<C-k><C-z>", function() _G.toggle_zen_mode() end, { desc = "Toggle Zen Mode" })
map({ "i", "n", "v", "s", "t" }, "<C-k>z", function() _G.toggle_zen_mode() end, { desc = "Toggle Zen Mode" })
map({ "i", "n", "v", "s", "t" }, "<C-k><C-Z>", function() _G.toggle_zen_mode() end, { desc = "Toggle Zen Mode" })
map({ "i", "n", "v", "s", "t" }, "<C-k>Z", function() _G.toggle_zen_mode() end, { desc = "Toggle Zen Mode" })

-- In-Editor Markdown Live Preview (Ctrl+K Ctrl+V / Alt+P)
map({ "i", "n", "v", "s", "t" }, "<C-k><C-v>", function() _G.toggle_markdown_preview() end, { desc = "Markdown Live Preview" })
map({ "i", "n", "v", "s", "t" }, "<C-k>v", function() _G.toggle_markdown_preview() end, { desc = "Markdown Live Preview" })
map({ "i", "n", "v", "s", "t" }, "<C-k><C-V>", function() _G.toggle_markdown_preview() end, { desc = "Markdown Live Preview" })
map({ "i", "n", "v", "s", "t" }, "<C-k>V", function() _G.toggle_markdown_preview() end, { desc = "Markdown Live Preview" })

-- Theme Picker (Ctrl+K Ctrl+T / Ctrl+K t) Like VS Code
map({ "i", "n", "v", "s", "t" }, "<C-k><C-t>", function() if _G.open_theme_picker then _G.open_theme_picker() end end, { desc = "Color Theme Picker" })
map({ "i", "n", "v", "s", "t" }, "<C-k>t", function() if _G.open_theme_picker then _G.open_theme_picker() end end, { desc = "Color Theme Picker" })
map({ "i", "n", "v", "s", "t" }, "<C-k><C-T>", function() if _G.open_theme_picker then _G.open_theme_picker() end end, { desc = "Color Theme Picker" })
map({ "i", "n", "v", "s", "t" }, "<C-k>T", function() if _G.open_theme_picker then _G.open_theme_picker() end end, { desc = "Color Theme Picker" })

-- Desktop Fonts Picker (Ctrl+Shift+K+T / Ctrl+Shift+K t / Ctrl+K Ctrl+Shift+T)
for _, pfx in ipairs({ "<C-S-k>", "<C-S-K>" }) do
  for _, sfx in ipairs({ "<C-S-t>", "<C-S-T>", "<C-t>", "<C-T>", "t", "T" }) do
    map({ "i", "n", "v", "s", "t" }, pfx .. sfx, _G.open_font_picker, { desc = "Desktop Font Picker" })
  end
  map({ "i", "n", "v", "s", "t" }, pfx, "<nop>", { desc = "Font Picker Chord Prefix" })
end
map({ "i", "n", "v", "s", "t" }, "<C-k><C-S-t>", _G.open_font_picker, { desc = "Desktop Font Picker" })
map({ "i", "n", "v", "s", "t" }, "<C-k><C-S-T>", _G.open_font_picker, { desc = "Desktop Font Picker" })

-- Open Folder (Ctrl+K Ctrl+O / Ctrl+K o) Like VS Code
map({ "i", "n", "v", "s", "t" }, "<C-k><C-o>", _G.open_folder_picker, { desc = "Open Folder" })
map({ "i", "n", "v", "s", "t" }, "<C-k>o", _G.open_folder_picker, { desc = "Open Folder" })
map({ "i", "n", "v", "s", "t" }, "<C-k><C-O>", _G.open_folder_picker, { desc = "Open Folder" })
map({ "i", "n", "v", "s", "t" }, "<C-k>O", _G.open_folder_picker, { desc = "Open Folder" })

-- Keyboard Shortcuts Panel (Ctrl+Shift+P is now Command Palette; shortcuts sheet available via :Keybindings or Command Palette)
vim.api.nvim_create_user_command("Keybindings", function() _G.open_keybindings_panel() end, {})
vim.api.nvim_create_user_command("ThemePicker", function() if _G.open_theme_picker then _G.open_theme_picker() end end, {})
vim.api.nvim_create_user_command("Themes", function() if _G.open_theme_picker then _G.open_theme_picker() end end, {})

-- Interactive Settings Menu (Ctrl+, / Alt+, / :Settings / :Preferences)
_G.open_settings_menu = function(category)
  local ok_s, mod = pcall(require, "minimal_settings")
  if ok_s and mod and mod.open then
    mod.open(category)
  else
    vim.notify("Settings module unavailable", vim.log.levels.ERROR)
  end
end
_G.reset_all_settings = function()
  local ok_s, mod = pcall(require, "minimal_settings")
  if ok_s and mod and mod.reset_all then
    mod.reset_all()
  elseif _G.reset_minimal_prefs then
    _G.reset_minimal_prefs()
  end
end

map({ "i", "n", "v", "s" }, "<C-,>", function() _G.open_settings_menu() end, { desc = "Open Settings Menu" })
map({ "i", "n", "v", "s" }, "<M-,>", function() _G.open_settings_menu() end, { desc = "Open Settings Menu" })
map("t", "<C-,>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "n", false)
  vim.schedule(function() _G.open_settings_menu() end)
end, { desc = "Open Settings Menu" })
map("t", "<M-,>", function()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "n", false)
  vim.schedule(function() _G.open_settings_menu() end)
end, { desc = "Open Settings Menu" })
vim.api.nvim_create_user_command("Settings", function(opts)
  _G.open_settings_menu(opts and opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })
vim.api.nvim_create_user_command("OpenSettings", function(opts)
  _G.open_settings_menu(opts and opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })
vim.api.nvim_create_user_command("Preferences", function(opts)
  _G.open_settings_menu(opts and opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })

-- Problems Panel (Ctrl+Shift+M / :Problems) & Quick Git Panel (Ctrl+Shift+G / :GitPanel)
_G.open_problems_panel = function(opts)
  require("minimal_panels").open_problems(opts)
end
_G.open_git_panel = function()
  require("minimal_panels").open_git_panel()
end
map({ "i", "n", "v", "s" }, "<C-S-m>", function() _G.open_problems_panel() end, { desc = "Open Problems Panel" })
map({ "i", "n", "v", "s" }, "<C-S-M>", function() _G.open_problems_panel() end, { desc = "Open Problems Panel" })
map({ "i", "n", "v", "s" }, "<C-S-g>", function() _G.open_git_panel() end, { desc = "Open Git Changes Panel" })
map({ "i", "n", "v", "s" }, "<C-S-t>", function() if _G.open_todo_panel then _G.open_todo_panel() end end, { desc = "Open Todo Panel" })
map({ "i", "n", "v", "s" }, "<C-S-G>", function() _G.open_git_panel() end, { desc = "Open Git Changes Panel" })
vim.api.nvim_create_user_command("Problems", function(opts)
  _G.open_problems_panel(opts and opts.args == "file" and { scope = "file" } or nil)
end, { nargs = "?" })
vim.api.nvim_create_user_command("GitPanel", function() _G.open_git_panel() end, {})
vim.api.nvim_create_user_command("GitStatus", function() _G.open_git_panel() end, {})

-- Sidebar Toggle (Ctrl+B) & Focus Toggle (Ctrl+Shift+E)
_G.toggle_sidebar_focus = function()
  if _G.ensure_ui_chrome then _G.ensure_ui_chrome() end
  local ok, t = pcall(require, "nvim-tree.api")
  if not ok then return end

  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  local cur_ft = vim.bo[cur_buf].filetype
  local buf_name = vim.api.nvim_buf_get_name(cur_buf)

  local is_tree = (cur_ft == "NvimTree" or buf_name:match("NvimTree") ~= nil)

  if is_tree then
    local ed_win = find_editor_win()
    if ed_win and vim.api.nvim_win_is_valid(ed_win) then
      vim.api.nvim_set_current_win(ed_win)
      vim.cmd("startinsert")
    end
  else
    if not t.tree.is_visible() then
      t.tree.open({ focus = true })
    else
      t.tree.focus()
    end
  end
end

_G.toggle_tree = function()
  if _G.ensure_ui_chrome then _G.ensure_ui_chrome() end
  local ok, t = pcall(require, "nvim-tree.api")
  if not ok then return end
  local was_in_tree = vim.bo.filetype == "NvimTree"
  vim.g.minimal_ignore_tree_stopinsert = true
  if t.tree.is_visible() then
    t.tree.close()
    if was_in_tree then
      local ed = find_editor_win()
      if ed and vim.api.nvim_win_is_valid(ed) then
        vim.api.nvim_set_current_win(ed)
      end
    end
  else
    t.tree.open({ focus = false })
    if _G.minimal_animate_win_dim and _G.minimal_animations_enabled and _G.minimal_animations_enabled() then
      local target_w = tonumber(_G.sidebar_width) or 24
      for _, w in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(w) and vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "NvimTree" then
          _G.minimal_animate_win_dim(w, "width", math.min(8, target_w), target_w)
          break
        end
      end
    end
  end
  vim.g.minimal_ignore_tree_stopinsert = false
  if vim.bo.buftype == "" and vim.bo.filetype ~= "NvimTree" then
    vim.cmd("startinsert")
  end
  if _G.enforce_buffer_mode then _G.enforce_buffer_mode() end
end

map({ "i", "n", "v", "s" }, "<C-b>", _G.toggle_tree, { desc = "Toggle Sidebar" })
map("t", "<C-b>", "<C-\\><C-n><cmd>lua _G.toggle_tree()<cr>", { desc = "Toggle Sidebar" })

map({ "i", "n", "v", "s" }, "<C-S-e>", _G.toggle_sidebar_focus, { desc = "Toggle Sidebar Focus" })
map("t", "<C-S-e>", "<C-\\><C-n><cmd>lua _G.toggle_sidebar_focus()<cr>", { desc = "Toggle Sidebar Focus" })
map({ "i", "n", "v", "s" }, "<C-S-E>", _G.toggle_sidebar_focus, { desc = "Toggle Sidebar Focus" })
map("t", "<C-S-E>", "<C-\\><C-n><cmd>lua _G.toggle_sidebar_focus()<cr>", { desc = "Toggle Sidebar Focus" })
map({ "i", "n", "v", "s" }, "<C-E>", _G.toggle_sidebar_focus, { desc = "Toggle Sidebar Focus" })
map("t", "<C-E>", "<C-\\><C-n><cmd>lua _G.toggle_sidebar_focus()<cr>", { desc = "Toggle Sidebar Focus" })

-- Built-in Terminal Drawer Toggle (Ctrl+` / Ctrl+~ / Ctrl+J) in ALL modes
map({ "i", "n", "v", "s" }, "<C-`>", _G.toggle_terminal, { desc = "Toggle Built-in Terminal" })
map("t", "<C-`>", "<C-\\><C-n><cmd>lua _G.toggle_terminal()<cr>", { desc = "Toggle Built-in Terminal" })
map({ "i", "n", "v", "s" }, "<C-~>", _G.toggle_terminal, { desc = "Toggle Built-in Terminal" })
map("t", "<C-~>", "<C-\\><C-n><cmd>lua _G.toggle_terminal()<cr>", { desc = "Toggle Built-in Terminal" })
map({ "i", "n", "v", "s" }, "<C-j>", _G.toggle_terminal, { desc = "Toggle Built-in Terminal" })
map("t", "<C-j>", "<C-\\><C-n><cmd>lua _G.toggle_terminal()<cr>", { desc = "Toggle Built-in Terminal" })

-- Duplicate line / selection (Ctrl+Shift+D)
_G.duplicate_line_or_selection = function()
  local mode = vim.fn.mode()
  if mode:match("[vV]") or mode == "\22" then
    local s = vim.fn.line("'<")
    local e = vim.fn.line("'>")
    if s <= 0 or e < s then s = vim.fn.line("."); e = s end
    local lines = vim.api.nvim_buf_get_lines(0, s - 1, e, false)
    vim.api.nvim_buf_set_lines(0, e, e, false, lines)
  else
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""
    vim.api.nvim_buf_set_lines(0, row, row, false, { line })
    pcall(vim.api.nvim_win_set_cursor, 0, { row + 1, col })
  end
end
map({ "i", "n", "v", "s" }, "<C-S-d>", _G.duplicate_line_or_selection, { desc = "Duplicate Line or Selection" })
map({ "i", "n", "v", "s" }, "<C-S-D>", _G.duplicate_line_or_selection, { desc = "Duplicate Line or Selection" })

-- Surround with... picker (Ctrl+K S)
_G.surround_with = function()
  local pairs = {
    { "(", ")" }, { "[", "]" }, { "{", "}" },
    { "<", ">" }, { '"', '"' }, { "'", "'" }, { "`", "`" },
  }
  local labels = { "() Parentheses", "[] Brackets", "{} Braces", "<> Angles", '"" Double quotes', "'' Single quotes", "`` Backticks" }
  vim.ui.select(labels, { prompt = "Surround with..." }, function(choice, idx)
    if not choice then return end
    local open, close = pairs[idx][1], pairs[idx][2]
    local mode = vim.fn.mode()
    if mode:match("[vV]") or mode == "\22" then
      local startpos = vim.fn.getpos("'<")
      local endpos = vim.fn.getpos("'>")
      local sr, sc = startpos[2] - 1, math.max(0, startpos[3] - 1)
      local er, ec = endpos[2] - 1, endpos[3] - 1
      if sr < 0 or er < 0 then return end
      if er < sr or (er == sr and ec < sc) then sr, er, sc, ec = er, sr, ec, sc end
      local line = vim.api.nvim_buf_get_lines(0, er, er + 1, false)[1] or ""
      local after = math.min(ec + 1, #line)
      if #line == 0 then after = 0 end
      vim.api.nvim_buf_set_text(0, er, after, er, after, { close })
      vim.api.nvim_buf_set_text(0, sr, sc, sr, sc, { open })
      vim.cmd("startinsert")
    else
      local row = vim.api.nvim_win_get_cursor(0)[1]
      local col = vim.api.nvim_win_get_cursor(0)[2]
      local line = vim.api.nvim_get_current_line()
      local left = line:sub(1, col)
      local s, e = left:find("[%w_]+$"), col
      local right = line:sub(col + 1)
      local _, re = right:find("^[%w_]+")
      if s then
        local ws = s - 1
        local we = col + (re or 0)
        local word = line:sub(s, we)
        vim.api.nvim_buf_set_text(0, row - 1, ws, row - 1, we, { open .. word .. close })
        pcall(vim.api.nvim_win_set_cursor, 0, { row, we + #open })
      end
      vim.cmd("startinsert")
    end
  end)
end
map({ "i", "n", "v", "s" }, "<C-k>s", _G.surround_with, { desc = "Surround With..." })
map({ "i", "n", "v", "s" }, "<C-k>S", _G.surround_with, { desc = "Surround With..." })

-- Bookmarks (Ctrl+Shift+B / Ctrl+K B)
map({ "i", "n", "v", "s" }, "<C-S-b>", function() _G.toggle_bookmark() end, { desc = "Toggle Bookmark" })
map({ "i", "n", "v", "s" }, "<C-k>b", function() _G.open_bookmarks_picker() end, { desc = "Open Bookmarks" })
map({ "i", "n", "v", "s" }, "<C-k>B", function() _G.open_bookmarks_picker() end, { desc = "Open Bookmarks" })

-- Multiple Terminal Instances: Alt+N T creates a new terminal instance
map({ "i", "n", "v", "s", "t" }, "<M-n>t", _G.new_terminal, { desc = "New Terminal Instance" })
map({ "i", "n", "v", "s", "t" }, "<M-n><M-t>", _G.new_terminal, { desc = "New Terminal Instance" })

-- Kill Active Terminal Instance: Shift+Alt+K kills active/focused terminal instance
map({ "i", "n", "v", "s", "t" }, "<M-K>", _G.kill_active_terminal, { desc = "Kill Active Terminal Instance" })
map({ "i", "n", "v", "s", "t" }, "<M-S-k>", _G.kill_active_terminal, { desc = "Kill Active Terminal Instance" })
map({ "i", "n", "v", "s", "t" }, "<M-S-K>", _G.kill_active_terminal, { desc = "Kill Active Terminal Instance" })

-- Smart PageDown and PageUp Navigation (VS Code behavior)
map({ "i", "n", "v", "s" }, "<PageDown>", _G.smart_page_down, { desc = "Smart Page Down" })
map({ "i", "n", "v", "s" }, "<PgDn>", _G.smart_page_down, { desc = "Smart Page Down" })
map({ "i", "n", "v", "s" }, "<PageUp>", _G.smart_page_up, { desc = "Smart Page Up" })
map({ "i", "n", "v", "s" }, "<PgUp>", _G.smart_page_up, { desc = "Smart Page Up" })

-- Resize Sidebar / Terminal: Alt+Left / Alt+Right (and Alt+Up / Alt+Down)
map({ "n", "i", "s", "t", "v" }, "<M-Left>", _G.handle_alt_left, { desc = "Shrink Sidebar Width" })
map({ "n", "i", "s", "t", "v" }, "<A-Left>", _G.handle_alt_left, { desc = "Shrink Sidebar Width" })
map({ "n", "i", "s", "t", "v" }, "<M-Right>", _G.handle_alt_right, { desc = "Grow Sidebar Width" })
map({ "n", "i", "s", "t", "v" }, "<A-Right>", _G.handle_alt_right, { desc = "Grow Sidebar Width" })

vim.api.nvim_create_user_command("SidebarGrow", function() _G.resize_sidebar(2) end, { desc = "Grow Sidebar Width" })
vim.api.nvim_create_user_command("SidebarShrink", function() _G.resize_sidebar(-2) end, { desc = "Shrink Sidebar Width" })

-- Move Line Above / Below: Alt+Up / Alt+Down (and Resize Terminal in terminal pane)
map({ "n", "i", "s", "t", "v" }, "<M-Up>", _G.handle_alt_up, { desc = "Move Line Up (or Resize Terminal Up)" })
map({ "n", "i", "s", "t", "v" }, "<A-Up>", _G.handle_alt_up, { desc = "Move Line Up (or Resize Terminal Up)" })
map({ "n", "i", "s", "t", "v" }, "<M-Down>", _G.handle_alt_down, { desc = "Move Line Down (or Resize Terminal Down)" })
map({ "n", "i", "s", "t", "v" }, "<A-Down>", _G.handle_alt_down, { desc = "Move Line Down (or Resize Terminal Down)" })

-- Copy Line Below / Above (Shift+Alt+Down / Shift+Alt+Up)
map({ "n", "i", "s", "v" }, "<M-S-Down>", _G.copy_line_down, { desc = "Copy Line Below (Duplicate Down)" })
map({ "n", "i", "s", "v" }, "<A-S-Down>", _G.copy_line_down, { desc = "Copy Line Below (Duplicate Down)" })
map({ "n", "i", "s", "v" }, "<M-S-Up>", _G.copy_line_up, { desc = "Copy Line Above (Duplicate Up)" })
map({ "n", "i", "s", "v" }, "<A-S-Up>", _G.copy_line_up, { desc = "Copy Line Above (Duplicate Up)" })

-- Multi-Cursor & Multi-Select & Multi-Edit (VS Code Parity)
map({ "n", "i", "s", "v" }, "<C-M-Down>", "<cmd>MultipleCursorsAddDown<cr>", { desc = "Add Cursor Below" })
map({ "n", "i", "s", "v" }, "<C-A-Down>", "<cmd>MultipleCursorsAddDown<cr>", { desc = "Add Cursor Below" })
map({ "n", "i", "s", "v" }, "<C-M-Up>", "<cmd>MultipleCursorsAddUp<cr>", { desc = "Add Cursor Above" })
map({ "n", "i", "s", "v" }, "<C-A-Up>", "<cmd>MultipleCursorsAddUp<cr>", { desc = "Add Cursor Above" })

map({ "n", "i", "s", "v" }, "<C-d>", _G.multicursor_add_next, { desc = "Add Selection to Next Match (Multi-Select)" })
map({ "n", "i", "s", "v" }, "<C-S-l>", _G.multicursor_select_all, { desc = "Select All Occurrences (Multi-Edit)" })
map({ "n", "i", "s", "v" }, "<C-S-L>", _G.multicursor_select_all, { desc = "Select All Occurrences (Multi-Edit)" })
map({ "n", "i", "s", "v" }, "<C-k><C-d>", "<cmd>MultipleCursorsJumpNextMatch<cr>", { desc = "Skip Match and Jump to Next" })

-- Alt+Click / Ctrl+Click: Add or remove cursor at mouse position (VS Code parity)
-- Uses the multiple-cursors plugin API directly for reliability.
_G.mc_mouse_add_cursor = function()
  ensure_multicursor()
  local mp = vim.fn.getmousepos()
  if not mp or mp.winid <= 0 or not vim.api.nvim_win_is_valid(mp.winid) then return end
  local target_buf = vim.api.nvim_win_get_buf(mp.winid)
  local target_bt = vim.bo[target_buf].buftype
  local target_ft = vim.bo[target_buf].filetype
  if target_bt == "terminal" then return end
  if target_ft == "NvimTree" then
    pcall(vim.api.nvim_set_current_win, mp.winid)
    return
  end
  pcall(vim.api.nvim_set_current_win, mp.winid)
  if mp.line > 0 then
    local col = math.max(0, (mp.column or 1) - 1)
    pcall(vim.api.nvim_win_set_cursor, mp.winid, { mp.line, col })
  end
  -- Toggle cursor at this position using multiple-cursors
  local ok, mcp = pcall(require, "multiple-cursors")
  if ok then
    pcall(vim.cmd, "MultipleCursorsMouseAddDelete")
  else
    -- Fallback: just place cursor
    vim.cmd("startinsert")
  end
end

local function ctrl_click_goto_definition()
  local ok_m, mp = pcall(vim.fn.getmousepos)
  if not ok_m or not mp or not mp.winid or mp.winid <= 0 or not vim.api.nvim_win_is_valid(mp.winid) then
    return
  end
  local tbuf = vim.api.nvim_win_get_buf(mp.winid)
  if not tbuf or not vim.api.nvim_buf_is_valid(tbuf) then return end
  local bt = vim.bo[tbuf].buftype
  local ft = vim.bo[tbuf].filetype
  local bname = vim.api.nvim_buf_get_name(tbuf)
  if (bt ~= "" and not bname:match("^jdt://")) or ft == "NvimTree" or ft == "minimal_home" or vim.b[tbuf].is_picker or vim.b[tbuf].is_homescreen then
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
  local f = _G.fresh()
  if f and f.goto_definition then
    f.goto_definition()
  end
end

map({ "n", "i", "s", "v" }, "<M-LeftMouse>", _G.mc_mouse_add_cursor, { desc = "Alt+Click: Add/Remove Cursor" })
map({ "n", "i", "s", "v" }, "<A-LeftMouse>", _G.mc_mouse_add_cursor, { desc = "Alt+Click: Add/Remove Cursor" })
map({ "n", "i", "s", "v" }, "<C-LeftMouse>", ctrl_click_goto_definition, { desc = "Ctrl+Click: Go to Definition" })

map({ "n", "v", "s", "x" }, "<M-S-i>", "<cmd>MultipleCursorsAddVisualArea<cr>", { desc = "Add Cursors to Ends of Selected Lines" })
map({ "n", "v", "s", "x" }, "<M-S-I>", "<cmd>MultipleCursorsAddVisualArea<cr>", { desc = "Add Cursors to Ends of Selected Lines" })

-- Vim Relative Line Jumping (Alt+k / Alt+j) & Go to Line (Ctrl+G / Alt+G)
map({ "i", "n", "v", "s" }, "<M-k>", function() _G.relative_jump("up") end, { desc = "Jump Relative Lines Up" })
map({ "i", "n", "v", "s" }, "<M-j>", function() _G.relative_jump("down") end, { desc = "Jump Relative Lines Down" })
map({ "i", "n", "v", "s" }, "<C-g>", _G.goto_line, { desc = "Go to Line or Relative Jump" })
map({ "i", "n", "v", "s" }, "<M-g>", _G.goto_line, { desc = "Go to Line or Relative Jump" })

-- Tab Navigation: Ctrl+PageDown & Ctrl+PageUp
-- When inside integrated terminal, toggles terminal instances; when inside editor, toggles editor file tabs!
map({ "i", "n", "v", "s", "t" }, "<C-PageDown>", function()
  local tw = _G.get_term_win and _G.get_term_win()
  if vim.bo.buftype == "terminal" or (tw and vim.api.nvim_get_current_win() == tw) then
    _G.term_next()
  else
    _G.tab_next()
  end
end, { desc = "Next Tab (Editor or Terminal)" })

map({ "i", "n", "v", "s", "t" }, "<C-PgDn>", function()
  local tw = _G.get_term_win and _G.get_term_win()
  if vim.bo.buftype == "terminal" or (tw and vim.api.nvim_get_current_win() == tw) then
    _G.term_next()
  else
    _G.tab_next()
  end
end, { desc = "Next Tab (Editor or Terminal)" })

map({ "i", "n", "v", "s", "t" }, "<C-PageUp>", function()
  local tw = _G.get_term_win and _G.get_term_win()
  if vim.bo.buftype == "terminal" or (tw and vim.api.nvim_get_current_win() == tw) then
    _G.term_prev()
  else
    _G.tab_prev()
  end
end, { desc = "Previous Tab (Editor or Terminal)" })

map({ "i", "n", "v", "s", "t" }, "<C-PgUp>", function()
  local tw = _G.get_term_win and _G.get_term_win()
  if vim.bo.buftype == "terminal" or (tw and vim.api.nvim_get_current_win() == tw) then
    _G.term_prev()
  else
    _G.tab_prev()
  end
end, { desc = "Previous Tab (Editor or Terminal)" })

map({ "i", "n", "v", "s", "t" }, "<C-Tab>", function() _G.tab_next() end, { desc = "Next Tab" })
map({ "i", "n", "v", "s", "t" }, "<C-S-Tab>", function() _G.tab_prev() end, { desc = "Previous Tab" })

-- Tab Position Reordering (VS Code style: Ctrl+Shift+PageUp/Down, Alt+Shift+Left/Right)
map({ "i", "n", "v", "s", "t" }, "<C-S-PageUp>", function() _G.move_tab_left() end, { desc = "Move Tab Left" })
map({ "i", "n", "v", "s", "t" }, "<C-S-PgUp>", function() _G.move_tab_left() end, { desc = "Move Tab Left" })
map({ "i", "n", "v", "s", "t" }, "<M-S-Left>", function() _G.move_tab_left() end, { desc = "Move Tab Left" })
map({ "i", "n", "v", "s", "t" }, "<A-S-Left>", function() _G.move_tab_left() end, { desc = "Move Tab Left" })

map({ "i", "n", "v", "s", "t" }, "<C-S-PageDown>", function() _G.move_tab_right() end, { desc = "Move Tab Right" })
map({ "i", "n", "v", "s", "t" }, "<C-S-PgDn>", function() _G.move_tab_right() end, { desc = "Move Tab Right" })
map({ "i", "n", "v", "s", "t" }, "<M-S-Right>", function() _G.move_tab_right() end, { desc = "Move Tab Right" })
map({ "i", "n", "v", "s", "t" }, "<A-S-Right>", function() _G.move_tab_right() end, { desc = "Move Tab Right" })

-- Terminal paste in terminal mode
map("t", "<C-v>", '<C-\\><C-n>"+pi', { desc = "Paste into Terminal" })

-- Jump to Visual Tab 1-9 (Alt+1 through Alt+9)
for i = 1, 9 do
  local function go_tab_i()
    local ok, bl = pcall(require, "bufferline")
    if ok and bl.go_to then
      bl.go_to(i)
      if vim.bo.buftype == "" and vim.bo.filetype ~= "NvimTree" then
        pcall(vim.cmd, "startinsert")
      end
      return
    end
    local bufs = _G.get_listed_editor_bufs and _G.get_listed_editor_bufs() or {}
    if bufs[i] and vim.api.nvim_buf_is_valid(bufs[i]) then
      local ed = _G.find_editor_win and _G.find_editor_win()
      if ed then vim.api.nvim_set_current_win(ed) end
      pcall(vim.api.nvim_set_current_buf, bufs[i])
      pcall(vim.cmd, "startinsert")
    end
  end
  map({ "i", "n", "v", "s", "t" }, "<M-" .. i .. ">", go_tab_i, { desc = "Go to Tab " .. i })
  map({ "i", "n", "v", "s", "t" }, "<A-" .. i .. ">", go_tab_i, { desc = "Go to Tab " .. i })
end

-- Safe Quit (Ctrl+Q): Autosave named files, guard unsaved untitled files, and stop terminal jobs cleanly
_G.quit_minimal = function(force)
  if vim.g.minimal_mc_active and _G.handle_escape then
    pcall(_G.handle_escape)
  end
  _G.autosave_all_modified()
  if not force then
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if _G.is_unnamed_unsaved(b) then
        if _G.minimal_confirm then
          _G.minimal_confirm({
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
              if _G.save_file_as then _G.save_file_as(b) end
            elseif idx == 2 then
              _G.quit_minimal(true)
            end
          end)
        else
          vim.notify("Untitled buffer has unsaved changes. Save with Ctrl+S or close with Ctrl+W first.", vim.log.levels.WARN)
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

-- Close File (Ctrl+W) & Quit (Ctrl+Q)
map({ "i", "n", "v", "s" }, "<C-w>", function() _G.close_buffer() end, { desc = "Close Active File" })
map({ "i", "n", "v", "s", "t" }, "<C-q>", _G.quit_minimal, { desc = "Quit Notepad" })

local function collect_dismissible_floats()
  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_is_valid(cur_win) and vim.api.nvim_win_get_buf(cur_win) or nil
  local cur_is_modal = cur_buf and vim.api.nvim_buf_is_valid(cur_buf) and (vim.b[cur_buf].is_picker or vim.b[cur_buf].is_renaming)
  if cur_is_modal or _G.active_menu_close_fn ~= nil then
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

_G.dismiss_active_popups = function()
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

_G.handle_escape = function()
  local dismissed = _G.dismiss_active_popups()
  clear_multicursor_state()
  local m = vim.fn.mode()
  if m:match("[vVsS\x16\x13]") then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
  end
  if not dismissed then
    vim.cmd("nohlsearch")
  end
  if not vim.fn.mode():match("^i") then
    vim.cmd("startinsert")
  end
end

-- Smart Escape:
--   - When Modal Vim Mode is OFF: clears popups/multi-cursors/selection and stays in Insert Mode.
--   - When Modal Vim Mode is ON:
--       1. Dismisses open completion/popups/multi-cursors/selection first (keeping current mode).
--       2. Otherwise toggles between Insert mode <-> Normal mode.
_G.smart_escape = function()
  if not (_G.minimal_prefs and _G.minimal_prefs.modalVimMode) then
    _G.handle_escape()
    return
  end

  local cur_buf = vim.api.nvim_get_current_buf()
  local cur_ft = vim.bo[cur_buf].filetype
  if vim.bo[cur_buf].buftype ~= ""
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

  if _G.dismiss_active_popups() then
    return
  end

  if vim.g.minimal_mc_active then
    _G.handle_escape()
    return
  end

  local m = vim.fn.mode()
  if m:match("[vVsS\x16\x13]") then
    if _G.vim_mode_active and m:match("[vV\x16]") then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
    else
      _G.handle_escape()
    end
    return
  end

  if m:match("^i") then
    if _G.set_vim_mode then
      _G.set_vim_mode(true)
    else
      pcall(vim.cmd, "stopinsert")
    end
    return
  end

  -- Already in Normal mode with nothing open: clear search highlight and return to Insert mode.
  pcall(vim.cmd, "nohlsearch")
  if _G.set_vim_mode then
    _G.set_vim_mode(false)
  else
    pcall(vim.cmd, "startinsert")
  end
end

map({ "i", "s", "x", "n" }, "<Esc>", _G.smart_escape, { desc = "Smart Escape (Dismiss Popups / Enter Normal Mode)" })

-- Single LeftMouse click in Normal mode enters Insert mode immediately (keep native drag/select intact)
map("n", "<LeftMouse>", function()
  local cur_bt = vim.bo.buftype
  local mp = vim.fn.getmousepos()
  local target_win = (mp and mp.winid and mp.winid > 0 and vim.api.nvim_win_is_valid(mp.winid)) and mp.winid or nil
  local target_buf = target_win and vim.api.nvim_win_get_buf(target_win) or nil
  if cur_bt == "terminal" or (target_buf and vim.bo[target_buf].buftype == "terminal") then
    return "<LeftMouse>"
  end
  if target_buf and not _G.vim_mode_active then
    local target_ft = vim.bo[target_buf].filetype
    if vim.bo[target_buf].buftype == "" and target_ft ~= "NvimTree" and target_ft ~= "minimal_home" and not vim.b[target_buf].is_homescreen then
      vim.schedule(function()
        if _G.vim_mode_active then return end
        local m = vim.fn.mode()
        if m:match("[vVsS\22\19]") then return end
        local cb = vim.api.nvim_get_current_buf()
        local cft = vim.api.nvim_buf_is_valid(cb) and vim.bo[cb].filetype or ""
        if vim.bo[cb].buftype == "" and vim.bo[cb].modifiable and not vim.bo[cb].readonly and cft ~= "NvimTree" and cft ~= "minimal_home" and not vim.b[cb].is_homescreen then
          pcall(vim.cmd, "startinsert")
        end
      end)
    end
  end
  return "<LeftMouse>"
end, { expr = true, replace_keycodes = true, desc = "Click and Start Typing" })

-- Live Font Size Scaler Keymaps (registered before block_if_unmapped so lazy FontEngine works)
map({ "n", "i", "v", "s" }, "<C-=>", function() _G.FontEngine.adjust_size(1) end, { desc = "Zoom In Font Size" })
map({ "n", "i", "v", "s" }, "<C-+>", function() _G.FontEngine.adjust_size(1) end, { desc = "Zoom In Font Size" })
map({ "n", "i", "v", "s" }, "<C-->", function() _G.FontEngine.adjust_size(-1) end, { desc = "Zoom Out Font Size" })
map({ "n", "i", "v", "s" }, "<C-_>", function() _G.FontEngine.adjust_size(-1) end, { desc = "Zoom Out Font Size" })
map({ "n", "i", "v", "s" }, "<C-0>", function() _G.FontEngine.adjust_size(0) end, { desc = "Reset Font Size" })

-- Disable colon command line access (unless Modal Vim Mode is enabled)
if not (_G.minimal_prefs and _G.minimal_prefs.modalVimMode) then
  map("n", ":", "<cmd>startinsert<cr>")
end

-- Toggle Vim Normal mode (only active when Modal Vim Mode is enabled in Settings)
map({ "i", "n", "v", "s" }, "<M-;>", function() if _G.toggle_vim_mode then _G.toggle_vim_mode() end end, { desc = "Toggle Vim Mode" })
map({ "i", "n", "v", "s" }, "<A-;>", function() if _G.toggle_vim_mode then _G.toggle_vim_mode() end end, { desc = "Toggle Vim Mode" })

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
  if _G.minimal_prefs and _G.minimal_prefs.modalVimMode then
    -- In modal Vim mode, don't block keys; let Neovim/Vim handle them.
    all_edit_modes = {}
  end

  -- 1. Block unassigned Ctrl keys so they never output digraphs, registers, or control characters
  --    (Never touch <C-h>=BS/Replace, <C-i>=Tab, <C-m>=CR, <C-[>=Esc/Unindent, <C-p>=QuickOpen, <C-\>=Split)
  local unassigned_ctrl = {
    "<C-l>", "<C-r>", "<C-t>",
    "<C-^>", "<C-@>",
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
  map({ "i", "n", "v", "s" }, "<Insert>", "<cmd>startinsert<cr>", { desc = "Prevent Replace Mode" })
  map({ "i", "n", "v", "s" }, "<S-Insert>", '<cmd>startinsert<cr><C-r><C-o>+', { desc = "Paste from Clipboard" })

  -- 3. Block unassigned F1-F60 function keys (preserves F2 Rename & F11 Zen Mode automatically)
  for i = 1, 60 do
    block_if_unmapped(all_edit_modes, "<F" .. i .. ">")
    if i <= 12 then
      block_if_unmapped(all_edit_modes, "<S-F" .. i .. ">")
      block_if_unmapped(all_edit_modes, "<C-F" .. i .. ">")
      block_if_unmapped(all_edit_modes, "<M-F" .. i .. ">")
      block_if_unmapped(all_edit_modes, "<C-S-F" .. i .. ">")
      block_if_unmapped(all_edit_modes, "<M-S-F" .. i .. ">")
    end
  end

  -- 4. Block ALL unassigned Ctrl+Shift, Alt, Alt+Shift, Ctrl+Alt, and Super letter/digit combinations
  for c = 97, 122 do -- a-z
    local ch = string.char(c)
    local up = ch:upper()
    block_if_unmapped(all_edit_modes, "<C-S-" .. ch .. ">")
    block_if_unmapped(all_edit_modes, "<C-S-" .. up .. ">")
    block_if_unmapped(all_edit_modes, "<M-" .. ch .. ">")
    block_if_unmapped(all_edit_modes, "<M-" .. up .. ">")
    block_if_unmapped(all_edit_modes, "<M-S-" .. ch .. ">")
    block_if_unmapped(all_edit_modes, "<M-S-" .. up .. ">")
    block_if_unmapped(all_edit_modes, "<C-M-" .. ch .. ">")
    block_if_unmapped(all_edit_modes, "<C-M-" .. up .. ">")
    block_if_unmapped(all_edit_modes, "<C-M-S-" .. ch .. ">")
    block_if_unmapped(all_edit_modes, "<C-M-S-" .. up .. ">")
    block_if_unmapped(all_edit_modes, "<D-" .. ch .. ">")
    block_if_unmapped(all_edit_modes, "<D-" .. up .. ">")
  end
  for d = 0, 9 do
    local ds = tostring(d)
    block_if_unmapped(all_edit_modes, "<C-" .. ds .. ">")
    block_if_unmapped(all_edit_modes, "<C-S-" .. ds .. ">")
    block_if_unmapped(all_edit_modes, "<M-" .. ds .. ">")
    block_if_unmapped(all_edit_modes, "<M-S-" .. ds .. ">")
    block_if_unmapped(all_edit_modes, "<C-M-" .. ds .. ">")
    block_if_unmapped(all_edit_modes, "<D-" .. ds .. ">")
  end

  -- Block unassigned modifier + punctuation/symbol combinations
  local mod_symbols = {
    "!", "@", "#", "$", "%", "^", "&", "*", "(", ")",
    "-", "_", "=", "+", "[", "]", "{", "}", ";", ":",
    "'", '"', ",", "<", ".", ">", "/", "?", "\\", "|",
    "`", "~", "<Space>",
  }
  for _, sym in ipairs(mod_symbols) do
    block_if_unmapped(all_edit_modes, "<M-" .. sym .. ">")
    block_if_unmapped(all_edit_modes, "<M-S-" .. sym .. ">")
    if sym ~= "[" and sym ~= "<Space>" then
      block_if_unmapped(all_edit_modes, "<C-" .. sym .. ">")
    end
    block_if_unmapped(all_edit_modes, "<C-S-" .. sym .. ">")
    block_if_unmapped(all_edit_modes, "<C-M-" .. sym .. ">")
    block_if_unmapped(all_edit_modes, "<D-" .. sym .. ">")
  end

  -- 5. Standardize 15.6" Laptop Numpad keys (Both NumLock ON and NumLock OFF)
  local numpad_keys = {
    ["<k0>"] = "0", ["<k1>"] = "1", ["<k2>"] = "2", ["<k3>"] = "3", ["<k4>"] = "4",
    ["<k5>"] = "5", ["<k6>"] = "6", ["<k7>"] = "7", ["<k8>"] = "8", ["<k9>"] = "9",
    ["<kPlus>"] = "+", ["<kMinus>"] = "-", ["<kMultiply>"] = "*", ["<kDivide>"] = "/",
    ["<kPoint>"] = ".", ["<kEnter>"] = "<CR>",
  }
  for k, v in pairs(numpad_keys) do
    map({ "i", "c", "s" }, k, v)
    map("n", k, function()
      vim.cmd("startinsert")
      vim.api.nvim_feedkeys(v, "m", false)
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
  map({ "i", "n", "v", "s" }, "<kInsert>", "<cmd>startinsert<cr>")
  map({ "i", "n", "s" }, "<kDel>", "<Del>")
  map({ "i", "n", "v", "s" }, "<kOrigin>", "<nop>")

  -- 6. Neutralize stray hardware and laptop media keys
  local stray_hardware_keys = { "<ScrollLock>", "<Pause>", "<Print>", "<Help>", "<Undo>" }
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


-- Keyboard Shortcuts command aliases (use the curated Shortcuts Panel from minimal_pickers.lua)
vim.api.nvim_create_user_command("Keybindings", function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end, {})
vim.api.nvim_create_user_command("MinimalKeybinds", function() if _G.open_keybindings_panel then _G.open_keybindings_panel() end end, {})

-- Apply fallback auto-pairs if nvim-autopairs is unavailable
pcall(_fallback_autopairs_setup)


-- =============================================================================
-- KEYBINDINGS EDITOR (view + rebind + persist + conflicts + reset)
-- =============================================================================
local overrides_file = vim.fn.stdpath("state") .. "/keybind_overrides.json"
_G.keybind_overrides = _G.keybind_overrides or {}

local function load_keybind_overrides()
  local f = io.open(overrides_file, "r")
  if not f then _G.keybind_overrides = {} return end
  local content = f:read("*a")
  f:close()
  local ok, data = pcall(vim.fn.json_decode, content)
  if ok and type(data) == "table" then
    _G.keybind_overrides = data
  else
    _G.keybind_overrides = {}
  end
end

local function save_keybind_overrides()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(overrides_file, ":p:h"), "p")
  local f = io.open(overrides_file, "w")
  if f then
    f:write(vim.fn.json_encode(_G.keybind_overrides))
    f:close()
  end
end

_G.apply_keybind_overrides = function()
  for _, o in ipairs(_G.keybind_overrides or {}) do
    if o.mode and o.new_lhs and o.rhs then
      pcall(vim.keymap.del, o.mode, o.old_lhs)
      pcall(vim.keymap.set, o.mode, o.new_lhs, o.rhs, { desc = o.desc or "User Override", silent = true })
    end
  end
end

_G.open_keybindings_editor = function()
  load_keybind_overrides()
  local modes = { "n", "i", "v", "x", "s", "o", "t", "c" }
  local entries = {}
  local seen = {}
  for _, m in ipairs(modes) do
    for _, km in ipairs(vim.api.nvim_get_keymap(m)) do
      local desc = km.desc or ""
      local lhs = km.lhs or ""
      local rhs = km.rhs or ""
      if desc ~= "" and lhs ~= "" then
        local key = m .. "\0" .. lhs
        if not seen[key] then
          seen[key] = true
          table.insert(entries, { mode = m, lhs = lhs, rhs = rhs, desc = desc })
        end
      end
    end
  end
  table.sort(entries, function(a, b)
    if a.desc ~= b.desc then return a.desc:lower() < b.desc:lower() end
    if a.mode ~= b.mode then return a.mode < b.mode end
    return a.lhs < b.lhs
  end)

  -- build all_items for the shortcuts-style search
  local all_items = {}
  for _, e in ipairs(entries) do
    local overridden = false
    for _, ov in ipairs(_G.keybind_overrides or {}) do
      if ov.mode == e.mode and ov.new_lhs == e.lhs then overridden = true break end
    end
    table.insert(all_items, { key = e.lhs, desc = e.desc, cat = (overridden and "EDITED" or e.mode:upper()), entry = e, overridden = overridden })
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(96, math.max(72, ui.width - 6))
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
  if _G.style_minimal_float_win then _G.style_minimal_float_win(win) else pcall(function() vim.wo[win].winblend = 6 end) end
  local sel_bg = (vim.o.background == "light") and "#7aaee8" or "#3e4451"
  pcall(vim.api.nvim_set_hl, 0, "KeybindRowSel", { bg = sel_bg })

  local index_map = {}
  local active_idx = 1
  local last_matches = {}
  local function close_panel()
    pcall(vim.api.nvim_win_close, win, true)
    local ed = nil
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) and w ~= win then ed = w break end
    end
    if ed then vim.api.nvim_set_current_win(ed) end
    vim.cmd("startinsert")
    _G.clear_active_menu(close_panel)
  end
  _G.register_active_menu(close_panel, win)

  local sb
  local function render()
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local query = sb and sb.get_text() or ""
    local ql = query:lower()
    local lines = {}
    local hl_ops = {}

    local search_line = sb and sb.get_display_line(" ❯ ", "Filter keybindings...") or " ❯ ▏"
    table.insert(lines, search_line)
    table.insert(lines, "")
    table.insert(hl_ops, { group = "FolderPickerSearch", line = 0, s = 0, e = 5 })

    local matches = {}
    for _, it in ipairs(all_items) do
      if ql == "" or it.key:lower():find(ql, 1, true) or it.desc:lower():find(ql, 1, true) or (it.cat and it.cat:lower():find(ql, 1, true)) then
        table.insert(matches, it)
      end
    end

    if active_idx == nil or active_idx < 1 then active_idx = 1 end
    last_matches = matches
    if active_idx > #matches and #matches > 0 then active_idx = #matches end
    local active_entry = (#matches > 0) and matches[active_idx] or nil
    if #matches == 0 then
      table.insert(lines, "   No matching keybindings")
    else
      local inner_w = width - 6
      local key_col_w = 24
      for _, it in ipairs(matches) do
        local key_str = it.key
        if #key_str > key_col_w - 1 then key_str = key_str:sub(1, key_col_w - 1) end
        local cat_str = (it.cat or "")
        if #cat_str > 12 then cat_str = cat_str:sub(1, 12) end
        local desc_max = math.max(12, inner_w - key_col_w - #cat_str - 2)
        local desc_str = it.desc
        if #desc_str > desc_max then desc_str = desc_str:sub(1, desc_max - 2) .. ".." end
        local prefix = (it == active_entry) and "▎ " or "  "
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

    for _, op in ipairs(hl_ops) do
      pcall(vim.api.nvim_buf_add_highlight, buf, -1, op.group, op.line, op.s, op.e)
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

  if _G.make_searchbar then
    sb = _G.make_searchbar("", function() active_idx = 1; render() end)
  end
  if sb and _G.bind_searchbar_keys then
    _G.bind_searchbar_keys(buf, sb)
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
    vim.o.guicursor = (_G.get_default_guicursor and _G.get_default_guicursor()) or prev_guicursor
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
        if choice ~= 1 then render(); return end
      end
      table.insert(_G.keybind_overrides, { mode = e.mode, old_lhs = e.lhs, new_lhs = text, rhs = e.rhs, desc = e.desc })
      save_keybind_overrides()
      pcall(vim.keymap.del, e.mode, e.lhs)
      pcall(vim.keymap.set, e.mode, text, e.rhs, { desc = e.desc, silent = true })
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
      vim.cmd("startinsert")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<Home>", function()
      vim.cmd("stopinsert")
      vim.api.nvim_win_set_cursor(float_win, { 1, 0 })
      vim.cmd("startinsert")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<Right>", function()
      vim.cmd("stopinsert")
      local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
      vim.api.nvim_win_set_cursor(float_win, { 1, #line })
      vim.cmd("startinsert!")
    end, { buffer = buf, nowait = true })
    vim.keymap.set("s", "<End>", function()
      vim.cmd("stopinsert")
      local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
      vim.api.nvim_win_set_cursor(float_win, { 1, #line })
      vim.cmd("startinsert!")
    end, { buffer = buf, nowait = true })

    -- Close on window/buffer leave (like sidebar rename)
    vim.api.nvim_create_autocmd({ "BufLeave", "WinLeave" }, {
      buffer = buf,
      once = true,
      callback = function()
        vim.o.guicursor = prev_guicursor
        pcall(vim.api.nvim_win_close, float_win, true)
      end,
    })

    -- Auto-select existing keybind in Select mode so typing immediately replaces it
    vim.cmd("startinsert")
    vim.cmd("normal! 0v$" .. vim.api.nvim_replace_termcodes("<C-g>", true, false, true))
  end

  local function reset_current()
    local it = get_entry()
    if not it then return end
    local e = it.entry
    if not it.overridden then
      vim.notify("This keybind is already default.", vim.log.levels.INFO)
      return
    end
    local new_overrides = {}
    for _, ov in ipairs(_G.keybind_overrides or {}) do
      if ov.mode == e.mode and ov.new_lhs == e.lhs then
        pcall(vim.keymap.del, e.mode, ov.new_lhs)
        if ov.old_lhs and ov.old_lhs ~= "" then
          pcall(vim.keymap.set, ov.mode, ov.old_lhs, ov.rhs, { desc = ov.desc or e.desc, silent = true })
        end
      else
        table.insert(new_overrides, ov)
      end
    end
    _G.keybind_overrides = new_overrides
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
  _G._kb_rebind = rebind_current
  _G._kb_reset = reset_current

vim.api.nvim_create_user_command("ImportKeybindings", function() _G.import_keybindings() end, {})
  -- Navigation (theme-selector style)
  local function move_active(delta)
    if #last_matches == 0 then return end
    active_idx = active_idx + delta
    if active_idx < 1 then active_idx = #last_matches end
    if active_idx > #last_matches then active_idx = 1 end
    render()
  end
  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", function() move_active(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", function() move_active(1) end, { buffer = buf, nowait = true })

  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function() if _G._kb_rebind then _G._kb_rebind() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", function() if _G._kb_rebind then _G._kb_rebind() end end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<2-LeftMouse>", "<Cmd>lua _G._kb_rebind()<CR>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-r>", "<Cmd>lua _G._kb_reset()<CR>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-S-r>", function()
    _G.keybind_overrides = {}
    save_keybind_overrides()
    vim.notify("All keybind overrides cleared. Restart to restore defaults.", vim.log.levels.INFO)
    render()
  end, { buffer = buf, nowait = true, silent = true })

  render()
end
vim.api.nvim_create_user_command("MinimalKeybindsEditor", function() _G.open_keybindings_editor() end, {})
vim.api.nvim_create_user_command("KeybindingsEditor", function() _G.open_keybindings_editor() end, {})



-- =============================================================================
-- GIT HUNK ACTIONS (via gitsigns) - preview/stage/reset/diff/blame
-- =============================================================================
local function gs() local ok, m = pcall(require, "gitsigns"); return ok and m or nil end

_G.git_preview_hunk = function() local m = gs(); if m then pcall(m.preview_hunk) end end
_G.git_stage_hunk = function() local m = gs(); if m then pcall(m.stage_hunk) end end
_G.git_reset_hunk = function() local m = gs(); if m then pcall(m.reset_hunk) end end
_G.git_diff_this = function() local m = gs(); if m then pcall(m.diffthis) end end
_G.git_blame_line = function() local m = gs(); if m then pcall(m.blame_line, { full = true }) end end
_G.git_next_hunk = function() local m = gs(); if m then pcall(m.next_hunk) end end
_G.git_prev_hunk = function() local m = gs(); if m then pcall(m.prev_hunk) end end

for _, cmd in ipairs({ {"GitPreviewHunk", _G.git_preview_hunk}, {"GitStageHunk", _G.git_stage_hunk}, {"GitResetHunk", _G.git_reset_hunk}, {"GitDiffThis", _G.git_diff_this}, {"GitBlameLine", _G.git_blame_line}, {"GitNextHunk", _G.git_next_hunk}, {"GitPrevHunk", _G.git_prev_hunk} }) do
  vim.api.nvim_create_user_command(cmd[1], function() cmd[2]() end, {})
end

-- Keybinds (VS Code-like-ish)
map("n", "]h", function() _G.git_next_hunk() end, { desc = "Next Git Hunk" })
map("n", "[h", function() _G.git_prev_hunk() end, { desc = "Prev Git Hunk" })
map("n", "gp", function() _G.git_preview_hunk() end, { desc = "Preview Git Hunk" })
map("n", "gs", function() _G.git_stage_hunk() end, { desc = "Stage Git Hunk" })
map("n", "gr", function() _G.git_reset_hunk() end, { desc = "Reset Git Hunk" })



-- TEST RUNNER (run nearest test in terminal)
_G.run_nearest_test = function()
  if _G.minimal_prefs and _G.minimal_prefs.testRunner == false then
    vim.notify("Test runner disabled in Settings", vim.log.levels.WARN)
    return
  end
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then vim.notify("No file", vim.log.levels.WARN) return end
  local ft = vim.bo.filetype
  local cmd = nil
  local name = vim.fn.expand("<cword>")
  if ft == "python" then
    cmd = "pytest " .. vim.fn.shellescape(file) .. " -k " .. vim.fn.shellescape(name) .. " -q"
  elseif ft == "javascript" or ft == "typescript" or ft == "javascriptreact" or ft == "typescriptreact" then
    cmd = "npx jest " .. vim.fn.shellescape(file) .. " -t " .. vim.fn.shellescape(name)
  elseif ft == "go" then
    cmd = "go test -run " .. vim.fn.shellescape(name) .. " -v ./..."
  else
    vim.notify("No test runner for filetype: " .. ft, vim.log.levels.WARN)
    return
  end
  vim.cmd("botright 12split | terminal " .. cmd)
end
vim.api.nvim_create_user_command("RunNearestTest", function() _G.run_nearest_test() end, {})
map("n", "<leader>tn", function() _G.run_nearest_test() end, { desc = "Run Nearest Test" })

-- Inline test runner: runs synchronously and shows results in a float
_G.run_nearest_test_inline = function()
  if _G.minimal_prefs and _G.minimal_prefs.testRunner == false then
    vim.notify("Test runner disabled in Settings", vim.log.levels.WARN)
    return
  end
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then vim.notify("No file", vim.log.levels.WARN) return end
  local ft = vim.bo.filetype
  local cmd = nil
  local name = vim.fn.expand("<cword>")
  if ft == "python" then
    cmd = "pytest " .. vim.fn.shellescape(file) .. " -k " .. vim.fn.shellescape(name) .. " -q 2>&1"
  elseif ft == "javascript" or ft == "typescript" or ft == "javascriptreact" or ft == "typescriptreact" then
    cmd = "npx jest " .. vim.fn.shellescape(file) .. " -t " .. vim.fn.shellescape(name) .. " 2>&1"
  elseif ft == "go" then
    cmd = "go test -run " .. vim.fn.shellescape(name) .. " -v ./... 2>&1"
  else
    vim.notify("No test runner for filetype: " .. ft, vim.log.levels.WARN)
    return
  end
  vim.notify("Running tests...", vim.log.levels.INFO)
  local output = vim.fn.system(cmd)
  local lines = vim.split(output, "\n")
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
    title = " Test Results ",
    title_pos = "center",
  })
  -- color pass/fail
  for i, l in ipairs(lines) do
    if l:match("PASSED") or l:match("passed") or l:match("ok$") or l:match("✓") then
      vim.api.nvim_buf_add_highlight(buf, -1, "DiagnosticOk", i-1, 0, -1)
    elseif l:match("FAILED") or l:match("failed") or l:match("FAIL") then
      vim.api.nvim_buf_add_highlight(buf, -1, "DiagnosticError", i-1, 0, -1)
    end
  end
  vim.keymap.set("n", "q", function() vim.api.nvim_win_close(win, true) end, { buffer = buf, nowait = true })
  vim.keymap.set("n", "<Esc>", function() vim.api.nvim_win_close(win, true) end, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("RunNearestTestInline", function() _G.run_nearest_test_inline() end, {})
map("n", "<leader>tN", function() _G.run_nearest_test_inline() end, { desc = "Run Nearest Test (inline)" })

-- New feature keybinds
map("n", "<leader>kk", function() if _G.open_keybindings_editor then _G.open_keybindings_editor() end end, { desc = "Keybindings Editor" })
map("n", "<leader>sn", function() if _G.snippet_new then _G.snippet_new() end end, { desc = "Snippet: New" })
map("n", "<leader>sp", function() if _G.snippet_picker then _G.snippet_picker() end end, { desc = "Snippet: Picker" })
map("n", "<leader>se", function() if _G.snippet_edit then _G.snippet_edit() end end, { desc = "Snippet: Edit" })
map("n", "<leader>on", function() if _G.minimal_onboard then _G.minimal_onboard() end end, { desc = "Onboarding" })
map("n", "<leader>wa", function() if _G.workspace_add then _G.workspace_add() end end, { desc = "Workspace: Add Folder" })
map("n", "<leader>ws", function() if _G.workspace_switch then _G.workspace_switch() end end, { desc = "Workspace: Switch" })
map("n", "<leader>wl", function() if _G.workspace_list then _G.workspace_list() end end, { desc = "Workspace: List" })
map("n", "<leader>ek", function() if _G.export_keybindings then _G.export_keybindings() end end, { desc = "Export Keybindings" })
map("n", "<leader>ik", function() if _G.import_keybindings then _G.import_keybindings() end end, { desc = "Import Keybindings" })
map("n", "<leader>gd", function() if _G.git_diff_this then _G.git_diff_this() end end, { desc = "Git: Diff This (split)" })



-- DAP (Debug Adapter Protocol) - lazy keybinds (dap loaded in chrome deferred)
local function _dap() if not _G.dap_available and _G.ensure_dap then pcall(_G.ensure_dap) end return _G.dap end
map("n", "<F5>", function() local d=_dap(); if d then d.continue() else vim.notify("DAP not ready",vim.log.levels.WARN) end end, { desc = "DAP Continue" })
map("n", "<F10>", function() local d=_dap(); if d then d.step_over() end end, { desc = "DAP Step Over" })
map("n", "<leader>di", function() local d=_dap(); if d then d.step_into() end end, { desc = "DAP Step Into" })
map("n", "<S-F11>", function() local d=_dap(); if d then d.step_out() end end, { desc = "DAP Step Out" })
map("n", "<leader>db", function() local d=_dap(); if d then d.toggle_breakpoint() end end, { desc = "DAP Toggle Breakpoint" })
map("n", "<leader>dB", function() if _G.dap_conditional_breakpoint then _G.dap_conditional_breakpoint() end end, { desc = "DAP Conditional Breakpoint" })
map("n", "<leader>dL", function() if _G.dap_logpoint then _G.dap_logpoint() end end, { desc = "DAP Logpoint" })
map("n", "<leader>dr", function() local d=_dap(); if d then d.run_last() end end, { desc = "DAP Run Last" })
map("n", "<leader>du", function() if _G.dapui then _G.dapui.toggle() end end, { desc = "DAP UI Toggle" })

vim.api.nvim_create_user_command("DapStatus", function()
  if _G.dap_available then
    vim.notify("nvim-dap is available", vim.log.levels.INFO)
  else
    vim.notify("nvim-dap not installed. Install nvim-dap + nvim-dap-ui for debugging.", vim.log.levels.WARN)
  end
end, {})


-- Export / Import keybind overrides (VS Code parity)
_G.export_keybindings = function()
  local path = vim.fn.input("Export path: ", vim.fn.getcwd() .. "/keybindings.json", "file")
  if path == "" then return end
  local ok = pcall(function()
    local f = io.open(path, "w")
    f:write(vim.fn.json_encode(_G.keybind_overrides or {}))
    f:close()
  end)
  if ok then vim.notify("Exported keybindings to " .. path, vim.log.levels.INFO)
  else vim.notify("Export failed", vim.log.levels.ERROR) end
end

_G.import_keybindings = function()
  local path = vim.fn.input("Import path: ", vim.fn.getcwd() .. "/keybindings.json", "file")
  if path == "" or vim.fn.filereadable(path) ~= 1 then vim.notify("File not found", vim.log.levels.WARN) return end
  local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(path), "\n"))
  if not ok or type(data) ~= "table" then vim.notify("Invalid JSON", vim.log.levels.ERROR) return end
  _G.keybind_overrides = data
  save_keybind_overrides()
  if _G.apply_keybind_overrides then pcall(_G.apply_keybind_overrides) end
  vim.notify("Imported " .. #data .. " keybinding overrides", vim.log.levels.INFO)
end
vim.api.nvim_create_user_command("ExportKeybindings", function() _G.export_keybindings() end, {})

-- Snippet Manager (VS Code-style snippets)
local snippets_dir = vim.fn.stdpath("config") .. "/snippets"
vim.fn.mkdir(snippets_dir, "p")

_G.snippet_file_for_ft = function(ft)
  ft = ft or vim.bo.filetype
  if ft == "" then ft = "global" end
  return snippets_dir .. "/" .. ft .. ".json"
end

_G.snippets_list = function()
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

_G.snippet_new = function()
  local prefix = vim.fn.input("Snippet prefix (trigger): ")
  if prefix == "" then return end
  local body = vim.fn.input("Snippet body (use $1, $2 for tab stops): ")
  if body == "" then return end
  local desc = vim.fn.input("Description (optional): ")
  local f = _G.snippet_file_for_ft()
  local data = {}
  if vim.fn.filereadable(f) == 1 then
    local ok, d = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(f), "\n"))
    if ok and type(d) == "table" then data = d end
  end
  data[prefix] = { prefix = prefix, body = { body }, description = desc }
  local okw = pcall(function()
    local fh = io.open(f, "w")
    fh:write(vim.fn.json_encode(data))
    fh:close()
  end)
  if okw then vim.notify("Snippet '" .. prefix .. "' saved", vim.log.levels.INFO)
  else vim.notify("Failed to save snippet", vim.log.levels.ERROR) end
end

_G.snippet_edit = function()
  local f = _G.snippet_file_for_ft()
  if vim.fn.filereadable(f) ~= 1 then
    vim.fn.writefile({ "{}" }, f)
  end
  vim.cmd("edit " .. vim.fn.fnameescape(f))
end

_G.snippet_picker = function()
  local items = _G.snippets_list()
  if #items == 0 then vim.notify("No snippets", vim.log.levels.INFO) return end
  vim.ui.select(items, {
    prompt = "Snippets:",
    format_item = function(it) return it.prefix .. "  (" .. it.name .. ")" end,
  }, function(choice)
    if not choice then return end
    -- insert snippet body
    local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(choice.file), "\n"))
    if not ok or type(data) ~= "table" then return end
    local info = data[choice.name]
    if not info then return end
    local body = info.body
    if type(body) == "table" then body = table.concat(body, "\n") end
    -- Expand with tab stops via Neovim built-in snippet engine (VS Code format)
    local ok_snip = pcall(vim.snippet.expand, body)
    if not ok_snip then
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      local lines = vim.split(body, "\n")
      vim.api.nvim_put(lines, "c", true, true)
    end
  end)
end

vim.api.nvim_create_user_command("SnippetNew", function() _G.snippet_new() end, {})
vim.api.nvim_create_user_command("SnippetEdit", function() _G.snippet_edit() end, {})
vim.api.nvim_create_user_command("Snippets", function() _G.snippet_picker() end, {})

-- Onboarding wizard (first-run / auto-detect tooling)
_G.minimal_onboard = function()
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
    if w > content_width then content_width = w end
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
    relative = "editor", width = width, height = height,
    col = math.floor((vim.o.columns - width) / 2), row = math.floor((vim.o.lines - height) / 2),
    style = "minimal", border = "rounded", title = " Onboarding ", title_pos = "center",
  })
  vim.keymap.set("n", "q", function() vim.api.nvim_win_close(win, true) end, { buffer = buf, nowait = true })
  vim.keymap.set("n", "<Esc>", function() vim.api.nvim_win_close(win, true) end, { buffer = buf, nowait = true })
end
vim.api.nvim_create_user_command("MinimalOnboard", function() _G.minimal_onboard() end, {})
vim.api.nvim_create_user_command("Onboard", function() _G.minimal_onboard() end, {})

-- Multi-root workspaces (VS Code parity)
local workspace_state_file = vim.fn.stdpath("state") .. "/minimal_workspaces.json"
_G.workspace_folders = _G.workspace_folders or {}
local function load_workspaces()
  local f = io.open(workspace_state_file, "r")
  if not f then return end
  local data = f:read("*a"); f:close()
  local ok, decoded = pcall(vim.fn.json_decode, data)
  if ok and type(decoded) == "table" then _G.workspace_folders = decoded end
end
local function save_workspaces()
  local f = io.open(workspace_state_file, "w")
  if f then f:write(vim.fn.json_encode(_G.workspace_folders)); f:close() end
end
load_workspaces()

_G.workspace_add = function(path)
  path = path or vim.fn.input("Add folder: ", vim.fn.getcwd(), "dir")
  if path == "" then return end
  path = _G.normalize_dir_path and _G.normalize_dir_path(path) or vim.fn.fnamemodify(path, ":p"):gsub("/+$", "")
  for _, f in ipairs(_G.workspace_folders) do if f == path then vim.notify("Already in workspace", vim.log.levels.INFO) return end end
  table.insert(_G.workspace_folders, path)
  save_workspaces()
  vim.notify("Added workspace folder: " .. path, vim.log.levels.INFO)
end
_G.workspace_remove = function()
  if #_G.workspace_folders == 0 then vim.notify("No workspace folders", vim.log.levels.INFO) return end
  vim.ui.select(_G.workspace_folders, { prompt = "Remove folder:" }, function(choice)
    if not choice then return end
    local new = {}
    for _, f in ipairs(_G.workspace_folders) do if f ~= choice then table.insert(new, f) end end
    _G.workspace_folders = new
    save_workspaces()
    vim.notify("Removed: " .. choice, vim.log.levels.INFO)
  end)
end
_G.workspace_list = function()
  if #_G.workspace_folders == 0 then
    vim.notify("Workspace folders: (none) — using cwd: " .. vim.fn.getcwd(), vim.log.levels.INFO)
    return
  end
  local lines = { "Workspace folders:" }
  for i, f in ipairs(_G.workspace_folders) do table.insert(lines, "  " .. i .. ". " .. f) end
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
end
_G.workspace_switch = function()
  if #_G.workspace_folders == 0 then _G.workspace_add() return end
  vim.ui.select(_G.workspace_folders, { prompt = "Switch root:" }, function(choice)
    if not choice then return end
    vim.cmd("cd " .. vim.fn.fnameescape(choice))
    vim.notify("cwd: " .. choice, vim.log.levels.INFO)
  end)
end
vim.api.nvim_create_user_command("WorkspaceAdd", function(opts) _G.workspace_add(opts.args ~= "" and opts.args or nil) end, { nargs = "?" })
vim.api.nvim_create_user_command("WorkspaceRemove", function() _G.workspace_remove() end, {})
vim.api.nvim_create_user_command("WorkspaceList", function() _G.workspace_list() end, {})
vim.api.nvim_create_user_command("WorkspaceSwitch", function() _G.workspace_switch() end, {})

-- List Alt-based shortcuts (useful when disabling Alt keybinds)
_G.list_alt_shortcuts = function()
  local items = {
    { "Alt+Up/Down", "Move line up/down", "Alt+Up/Down (no direct fallback; use :MoveLine or Leader)" },
    { "Shift+Alt+Up/Down", "Duplicate line", "Ctrl+Shift+D / :DuplicateLine" },
    { "Alt+Left/Right", "Resize sidebar/terminal", "Ctrl+K Ctrl+O / settings" },
    { "Alt+Click", "Add/remove cursor", "Ctrl+Click" },
    { "Alt+-", "Jump back", "Ctrl+O" },
    { "Alt+1..9", "Jump to tab", "Ctrl+Tab / :BufferLineGoToBuffer" },
    { "Alt+Shift+Left/Right", "Reorder tab", "Ctrl+Shift+PageUp/Down" },
    { "Alt+M", "Markdown outline", "Ctrl+Shift+O" },
    { "Alt+P", "Markdown preview", "Ctrl+K Ctrl+V" },
    { "Alt+X", "Toggle checkbox", ":MdToggleCheckbox" },
    { "Alt+B/I", "Bold/Italic", ":MdBold / :MdItalic" },
    { "Alt+E/L", "Wrap as code/link", ":MdCode / :MdLink" },
    { "Alt+O / gx", "Open link", "gx" },
    { "Alt+N T", "New terminal tab", ":TerminalNew" },
    { "Shift+Alt+K", "Kill terminal tab", ":TerminalKill" },
    { "Alt+Arrows", "Resize terminal drawer", "Alt+Arrows disabled; use mouse" },
    { "Alt+Enter", "Quick fix", "Ctrl+." },
    { "Alt+;", "Toggle modal Vim", ":ModalVimToggle" },
    { "Alt+C / Ctrl+Shift+C", "Color picker", "Ctrl+Shift+C" },
  }
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "Alt-based shortcuts (sacrificed when disabled):", "================================================", "" } )
  for _, it in ipairs(items) do
    vim.api.nvim_buf_set_lines(buf, -1, -1, false, { string.format("  %-22s %-26s -> %s", it[1], it[2], it[3]) })
  end
  vim.api.nvim_buf_set_lines(buf, -1, -1, false, { "", "Fallbacks: Ctrl+Shift+P (command palette), Ctrl+P (shortcuts), Leader+* keys." })
  vim.bo[buf].modifiable = false
  local width = 92
  local height = math.min(#items + 6, vim.o.lines - 4)
  local win = vim.api.nvim_open_win(buf, true, { relative="editor", width=width, height=height,
    col=math.floor((vim.o.columns-width)/2), row=math.floor((vim.o.lines-height)/2),
    style="minimal", border="rounded", title=" Alt Shortcuts ", title_pos="center", zindex=100 })
  vim.keymap.set("n", "q", function() vim.api.nvim_win_close(win, true) end, { buffer=buf, nowait=true })
  vim.keymap.set("n", "<Esc>", function() vim.api.nvim_win_close(win, true) end, { buffer=buf, nowait=true })
end
vim.api.nvim_create_user_command("AltShortcuts", function() _G.list_alt_shortcuts() end, {})
vim.api.nvim_create_user_command("OpenSettingsJson", function() if _G.open_settings_json then _G.open_settings_json() end end, {})

return M
