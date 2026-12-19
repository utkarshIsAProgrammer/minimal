-- =============================================================================
-- MINIMAL FOLDING MODULE - Fold Expressions, Fold View Save/Restore
-- =============================================================================
local M = {}

local minimal_prefs = require("minimal_prefs")
local core_utils = require("minimal_core_utils")
local safe_autocmd = core_utils.safe_autocmd

local folds_state_file = vim.fn.stdpath("state") .. "/minimal_folds.json"
local saved_folds_map = {}
local folds_dirty = false
local folds_flush_timer = (vim.uv or vim.loop).new_timer()

local function flush_saved_folds(sync)
  if not folds_dirty then
    return
  end
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(folds_state_file, ":p:h"), "p")
  local f = io.open(folds_state_file, "w")
  if f then
    f:write(vim.fn.json_encode(saved_folds_map))
    f:close()
    folds_dirty = false
  end
end

local folds_flush_cb = vim.schedule_wrap(function()
  flush_saved_folds(false)
end)
local function schedule_flush()
  if folds_flush_timer then
    pcall(folds_flush_timer.stop, folds_flush_timer)
    pcall(folds_flush_timer.start, folds_flush_timer, 5000, 0, folds_flush_cb)
  end
end

-- Timer is one-shot and only starts when folds become dirty.

M.save_fold_view = function(bufnr, sync)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" then
    return
  end
  local wins = vim.fn.win_findbuf(bufnr)
  if #wins == 0 then
    return
  end
  local win = wins[1]
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  if not vim.wo[win].foldenable then
    return
  end
  local view
  local closed = {}
  local n = vim.api.nvim_buf_line_count(bufnr)
  vim.api.nvim_win_call(win, function()
    view = vim.fn.winsaveview()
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
  if view and (#closed > 0 or view.lnum ~= 1 or view.col ~= 0) then
    saved_folds_map[name] = { cursor = { view.lnum, view.col }, closed = closed }
    folds_dirty = true
    if sync then
      flush_saved_folds(true)
    else
      schedule_flush()
    end
  end
end

local function restore_fold_view(win, bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  local state = saved_folds_map[name]
  if not state then
    return
  end
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end
  if not vim.wo[win].foldenable then
    return
  end
  vim.defer_fn(function()
    if not vim.api.nvim_win_is_valid(win) then
      return
    end
    local closed = state.closed or {}
    vim.api.nvim_win_call(win, function()
      for i = #closed, 1, -1 do
        local cl = closed[i]
        if cl <= vim.api.nvim_buf_line_count(bufnr) and vim.fn.foldlevel(cl) > 0 and vim.fn.foldclosed(cl) == -1 then
          pcall(vim.cmd, string.format("silent! %dfoldclose", cl))
        end
      end
      if state.cursor then
        pcall(vim.fn.winrestview, { lnum = state.cursor[1], col = state.cursor[2] })
      end
    end)
  end, 30)
end

-- Fold expression (indent-based with expr fallback)
local _fold_expr_cache = {}
_G._minimal_fold_expr_cache = _fold_expr_cache
local _fold_edit_state = {}

local function compute_line_indent_cols(line, ts)
  local col = 0
  for i = 1, #line do
    local b = line:byte(i)
    if b == 32 then
      col = col + 1
    elseif b == 9 then
      col = col + (ts - (col % ts))
    else
      break
    end
  end
  return col
end

local function get_buf_fold_levels(buf, tick)
  local ent = _fold_expr_cache[buf]
  if ent and ent.tick == tick then
    return ent.levels
  end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local ts = vim.bo[buf].tabstop
  if ts <= 0 then
    ts = 8
  end
  local levels = {}
  -- Base sentinel indent=0 so top-level (unindented) lines have foldlevel 0.
  local stack = { { level = 0, indent = 0 } }
  for i, line in ipairs(lines) do
    if line == "" or line:match("^%s*$") then
      levels[i] = -1
    else
      local curr_indent = compute_line_indent_cols(line, ts)
      while #stack > 1 and stack[#stack].indent >= curr_indent do
        table.remove(stack)
      end
      local lvl = stack[#stack].level
      if curr_indent > stack[#stack].indent then
        lvl = lvl + 1
        table.insert(stack, { level = lvl, indent = curr_indent })
      end
      levels[i] = lvl
    end
  end
  -- Keep blank lines inside indented blocks at the surrounding block level.
  local next_lvl = {}
  local nxt = 0
  for i = #lines, 1, -1 do
    if levels[i] ~= -1 then
      nxt = levels[i]
    end
    next_lvl[i] = nxt
  end
  local prev = 0
  for i = 1, #lines do
    if levels[i] == -1 then
      levels[i] = math.min(prev, next_lvl[i] or 0)
    else
      prev = levels[i]
    end
  end
  _fold_expr_cache[buf] = { levels = levels, tick = tick }
  return levels
end

M.minimal_indent_foldexpr = function(lnum)
  local buf = vim.api.nvim_get_current_buf()
  local tick = vim.b[buf].changedtick or 0
  local levels = get_buf_fold_levels(buf, tick)
  return levels[lnum] or 0
end

-- Fold click handler: toggles fold at clicked line (or indented body under clicked header)
M.minimal_fold_click = function(minwid, _clicks, _button, _mods)
  local mp = vim.fn.getmousepos()
  local win = (mp and mp.winid and mp.winid > 0 and mp.winid) or vim.fn.win_getid(minwid)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  vim.api.nvim_win_call(win, function()
    if not vim.wo[win].foldenable then
      return
    end
    local lnum = (mp and mp.line and mp.line > 0) and mp.line or vim.fn.line(".")
    local max_l = vim.api.nvim_buf_line_count(buf)
    if lnum < 1 or lnum > max_l then
      return
    end
    if vim.fn.foldclosed(lnum) ~= -1 then
      pcall(vim.cmd, string.format("silent! %dfoldopen", lnum))
    elseif vim.fn.foldlevel(lnum) > 0 then
      pcall(vim.cmd, string.format("silent! %dfoldclose", lnum))
    elseif lnum < max_l and vim.fn.foldlevel(lnum + 1) > 0 then
      if vim.fn.foldclosed(lnum + 1) ~= -1 then
        pcall(vim.cmd, string.format("silent! %dfoldopen", lnum + 1))
      else
        pcall(vim.cmd, string.format("silent! %dfoldclose", lnum + 1))
      end
    end
  end)
end

-- Statuscolumn for editor windows
M.minimal_statuscolumn = function()
  local win = vim.g.statusline_winid or vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  if not vim.api.nvim_buf_is_valid(buf) then
    return ""
  end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[buf].is_homescreen then
    return ""
  end
  local numw = 0
  if vim.wo[win].number or vim.wo[win].relativenumber then
    numw = math.max(1, #tostring(vim.api.nvim_buf_line_count(buf)))
  end
  local signw = vim.fn.strdisplaywidth(vim.wo[win].signcolumn or "yes:1")
  local foldw = vim.wo[win].foldcolumn or "0"
  local foldw_num = tonumber(foldw:match("^(%d+)")) or 0
  local parts = {}
  local lnum = vim.v.lnum
  if numw > 0 then
    table.insert(parts, "%" .. numw .. "l")
  end
  if signw > 0 then
    table.insert(parts, "%s")
  end
  if foldw_num > 0 then
    local icon = " "
    if vim.wo[win].foldenable and lnum and lnum >= 1 then
      local line_count = vim.api.nvim_buf_line_count(buf)
      local fc = vim.fn.foldclosed(lnum)
      local fl = vim.fn.foldlevel(lnum)
      local prev_fl = (lnum > 1) and vim.fn.foldlevel(lnum - 1) or 0
      local next_fl = (lnum < line_count) and vim.fn.foldlevel(lnum + 1) or 0
      local fc_next = (lnum < line_count) and vim.fn.foldclosed(lnum + 1) or -1
      if fc == lnum or (fl == 0 and fc_next == lnum + 1) then
        icon = "▶"
      elseif (fl > prev_fl) or (fl == 0 and next_fl > 0) then
        icon = "▼"
      end
    end
    local pad = string.rep(" ", math.max(0, foldw_num - 1))
    table.insert(parts, "%@v:lua.minimal_fold_click@%#FoldColumn#" .. icon .. "%*" .. pad .. "%X")
  end
  return table.concat(parts, " ")
end

-- Homescreen statuscolumn (empty)
M.minimal_homescreen_statuscolumn = function()
  return ""
end

-- Sync window editor options
M.sync_window_editor_options = function(w, opts)
  if not w or not vim.api.nvim_win_is_valid(w) then
    return
  end
  local b = vim.api.nvim_win_get_buf(w)
  if not b or not vim.api.nvim_buf_is_valid(b) then
    return
  end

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

  local p = minimal_prefs.prefs or minimal_prefs.defaults or {}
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
    local expr = "v:lua.minimal_indent_foldexpr(v:lnum)"
    if vim.wo[w].foldexpr ~= expr then
      vim.wo[w].foldexpr = expr
    end
  end
  if vim.wo[w].foldmethod ~= target_fm then
    vim.wo[w].foldmethod = target_fm
  end
  -- Rebuild fold levels whenever the method is expr and folding is on, so
  -- zc/zo work without the user having to re-apply settings. Guard with the
  -- changedtick cache so we do not recompute on every sync.
  if target_fm == "expr" and vim.wo[w].foldenable then
    local bname = vim.api.nvim_buf_get_name(b)
    if bname ~= "" then
      local _buf_tick = vim.b[b].changedtick or 0
      local _cache = rawget(_G, "_minimal_fold_expr_cache")
      local _state = _cache and _cache[b] or nil
      local _needs = (not _state or _state.tick ~= _buf_tick)
      if _needs then
        local m = vim.api.nvim_get_mode().mode
        local busy = (m == "i" or m == "s" or m == "S" or m == "R" or m:match("^[vV\22]") or m == "\19") or (vim.fn.pumvisible() == 1)
        if busy then
          if not vim.b[b]._minimal_fold_rebuild_pending then
            vim.b[b]._minimal_fold_rebuild_pending = true
            vim.defer_fn(function()
              if vim.api.nvim_buf_is_valid(b) then
                vim.b[b]._minimal_fold_rebuild_pending = false
              end
              if vim.api.nvim_win_is_valid(w) and vim.api.nvim_buf_is_valid(b) and vim.wo[w].foldenable and vim.wo[w].foldmethod == "expr" then
                pcall(function()
                  vim.api.nvim_win_call(w, function()
                    pcall(vim.cmd, "silent! normal! zx")
                  end)
                end)
              end
            end, 80)
          end
        else
          pcall(function()
            vim.api.nvim_win_call(w, function()
              pcall(vim.cmd, "silent! normal! zx")
            end)
          end)
        end
      end
    end
  end
  if vim.wo[w].foldenable ~= target_fe then
    vim.wo[w].foldenable = target_fe
  end
  local fc_pref = tostring(p.foldColumn or "0")
  vim.wo[w].foldcolumn = fc_pref
  if target_fe and fc_pref ~= "0" then
    vim.wo[w].statuscolumn = "%!v:lua.minimal_statuscolumn()"
  else
    vim.wo[w].statuscolumn = ""
  end
  vim.wo[w].smoothscroll = (p.smoothScroll ~= false)

  if (opts and opts.apply_indent_open) or p.detectIndentation == false then
    vim.bo[b].tabstop = ts
    vim.bo[b].shiftwidth = ts
    vim.bo[b].softtabstop = ts
    vim.bo[b].expandtab = exp
  end
  vim.bo[b].fixeol = (p.insertFinalNewline ~= false)
  vim.bo[b].autoindent = (p.autoIndent ~= false)
  vim.bo[b].smartindent = (p.smartIndent ~= false)
end

-- Safe fold normal check
local function is_safe_for_fold_normal()
  local m = vim.api.nvim_get_mode().mode
  return m ~= "s" and m ~= "S" and m ~= "\19" and vim.fn.pumvisible() == 0
end

-- Fold refresh preserving closed folds
local _fold_pending_after_select = {}
M.refresh_folds_preserving_closed = function(win, explicit_closed)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end
  if not vim.wo[win].foldenable or vim.wo[win].foldmethod ~= "expr" then
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  if not is_safe_for_fold_normal() then
    _fold_pending_after_select[win] = true
    return
  end
  _fold_pending_after_select[win] = nil
  local closed = explicit_closed or M.capture_closed_folds(win)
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

-- Capture closed folds
M.capture_closed_folds = function(win)
  if not win or not vim.api.nvim_win_is_valid(win) or not vim.wo[win].foldenable then
    return {}
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return {}
  end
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

-- MC fold dirty tracking
local _fold_refresh_timers = {}
local _mc_fold_dirty = {}
M.flush_mc_fold_refresh = function(buf)
  local target = buf or vim.api.nvim_get_current_buf()
  if not _mc_fold_dirty[target] then
    return
  end
  _mc_fold_dirty[target] = nil
  if not vim.api.nvim_buf_is_valid(target) then
    return
  end
  for _, w in ipairs(vim.fn.win_findbuf(target)) do
    M.refresh_folds_preserving_closed(w)
  end
end

-- Apply fold highlights
local function apply_fold_highlights()
  pcall(vim.api.nvim_set_hl, 0, "Folded", { link = "Comment" })
  pcall(vim.api.nvim_set_hl, 0, "FoldColumn", { link = "Comment" })
end

safe_autocmd("ColorScheme", {
  pattern = "*",
  callback = apply_fold_highlights,
})
apply_fold_highlights()

-- Global aliases: options reference these via v:lua._G.*() strings
-- (foldexpr/statuscolumn). Without them every redraw/fold eval errors.
_G.minimal_statuscolumn = M.minimal_statuscolumn
_G.minimal_indent_foldexpr = M.minimal_indent_foldexpr
_G.minimal_fold_click = M.minimal_fold_click

return M
