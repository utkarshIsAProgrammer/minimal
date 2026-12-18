-- =============================================================================
-- MINIMAL STATUSLINE MODULE - Statusline, Statuscolumn
-- Port of installed-main core statusline (1909-2017): uses
-- vim.g.statusline_winid, StatusLine* groups, and
-- installs the global statusline opt (backup's old 69-line impl used
-- current buffer + undefined MinimalStatus* groups and never installed
-- itself, so Neovim's default statusline showed).
-- =============================================================================
local M = {}

local _sl_mode_map = { n = "NORMAL", i = "INSERT", v = "VISUAL", V = "V-LINE", ["\22"] = "V-BLOCK", c = "COMMAND", t = "TERMINAL", R = "REPLACE", s = "SELECT" }
local _ui_state_cache = nil
local function _ui_state()
  if _ui_state_cache ~= nil then return _ui_state_cache end
  local ok_vs, vs = pcall(require, "minimal_ui_state")
  _ui_state_cache = ok_vs and vs or false
  return _ui_state_cache
end

-- The statusline is evaluated on every redraw for every window (so on every
-- keystroke). Cache the expensive lookups (diagnostic totals, gradient
-- highlight existence) and only refresh them when diagnostics or the
-- colorscheme actually change.
local _diag_total_cache = {}
local _grad_hl_ok = nil
if _G.safe_autocmd then
  _G.safe_autocmd({ "DiagnosticChanged", "BufDelete", "BufWipeout" }, {
    callback = function(args)
      if args and args.buf then
        _diag_total_cache[args.buf] = nil
      else
        _diag_total_cache = {}
      end
    end,
  })
  _G.safe_autocmd("ColorScheme", {
    callback = function()
      _grad_hl_ok = nil
    end,
  })
end
local function _diag_total(buf)
  local c = _diag_total_cache[buf]
  if c ~= nil then
    return c
  end
  local ok, dc = pcall(vim.diagnostic.count, buf)
  local total = 0
  if ok and type(dc) == "table" then
    for _, n in pairs(dc) do
      total = total + (tonumber(n) or 0)
    end
  end
  _diag_total_cache[buf] = total
  return total
end
local function _grad_hl_available()
  if _grad_hl_ok == nil then
    _grad_hl_ok = (vim.fn.hlexists("StatusLineGrad1") ~= 0)
  end
  return _grad_hl_ok
end
_G.get_minimal_statusline = function()
  local p = _G.minimal_prefs or _G.minimal_default_prefs or {}
  local win = (vim.g.statusline_winid and vim.g.statusline_winid ~= 0) and vim.g.statusline_winid or vim.api.nvim_get_current_win()
  if not win or not vim.api.nvim_win_is_valid(win) then return "%#WinSeparator#%=" end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return "%#WinSeparator#%=" end
  local tw = _G.get_term_win and _G.get_term_win()
  local focus_on = (_G._minimal_focus and _G._minimal_focus.active == true)
  local sw = _G._minimal_stopwatch
  local sw_running = (type(sw) == "table" and sw.running == true)
  local _sb_style = p.statusBarItems or "all"
  local minimal_items = (_sb_style == "minimal" or _sb_style == "focus")
  local sw_elapsed = 0
  if type(sw) == "table" then
    if type(sw.elapsed) == "function" then
      local ok_e, e = pcall(sw.elapsed)
      if ok_e then sw_elapsed = tonumber(e) or 0 end
    else
      sw_elapsed = tonumber(sw.accumulated) or 0
    end
  end
  if vim.o.laststatus == 0 and not focus_on and not sw_running then
    return "%#WinSeparator#%="
  end
  if tw and vim.api.nvim_win_is_valid(tw) then
    return "%#WinSeparator#%="
  end
  local bo = vim.bo[buf]
  local ft = bo.filetype
  local bt = bo.buftype
  -- Never show terminal buffer text or the word TERMINAL in the bar.
  if bt == "terminal" then
    return "%#WinSeparator#%="
  end
  if not focus_on and (ft == "NvimTree" or ft == "minimal_home" or bt == "nofile") then
    -- Keep side panes clean. Stopwatch shows in the editor window only.
    if sw_running and (win == vim.api.nvim_get_current_win()) and _G.minimal_stopwatch_status_segment then
      local ok_sw, sw_seg = pcall(_G.minimal_stopwatch_status_segment)
      if ok_sw and type(sw_seg) == "string" and sw_seg ~= "" then
        return "%#StatusLine#  " .. sw_seg .. " "
      end
    end
    return "%#StatusLine#  %="
  end

  -- Split identity: active split shows mode word + dot.
  -- Inactive split shows file name only, muted. Cheap window count.
  local is_active_win = (win == vim.api.nvim_get_current_win())
  local multi_win = vim.fn.winnr("$") > 1
  local active_dot = (multi_win and is_active_win) and ("%#StatusLineAccent# " .. "\u{25CF}" .. " ") or ""
  local fname_hl = (multi_win and not is_active_win) and "StatusLineNC" or "StatusLine"

  local sep = " %#StatusLineSep#│%#StatusLine# "
  -- Mode word follows the Modal Vim Mode setting, not the raw editor
  -- mode: modeless use always reads Insert Mode; Vim mode reads
  -- Normal Mode while active (and follows the editor in visual etc.).
  local mode = vim.api.nvim_get_mode().mode
  local mode_str
  local vim_now = false
  do
    local vs = _ui_state()
    if vs and vs.vim_mode_activeNow then
      local okNow, v = pcall(vs.vim_mode_activeNow)
      vim_now = okNow and v == true
    elseif vs then
      vim_now = vs._vim_mode_was_active == true or vs.vim_mode_active == true
    end
    vim_now = vim_now or _G.vim_mode_active == true
  end
  if p.modalVimMode ~= true then
    mode_str = "INSERT"
  elseif vim_now then
    mode_str = _sl_mode_map[mode] or mode:upper()
    if mode_str == "INSERT" or mode_str == "TERMINAL" then mode_str = "NORMAL" end
  else
    mode_str = "INSERT"
  end
  if mode_str == "TERMINAL" then mode_str = "" end

  -- File name only.
  local fname = vim.api.nvim_buf_get_name(buf)
  fname = (fname ~= "" and vim.fn.fnamemodify(fname, ":t")) or "[No Name]"
  fname = fname:gsub("%%", "%%%%")
  local modified = bo.modified and "%#StatusLineModified# ●" or ""

  local sw_seg = ""
  -- Stopwatch: current editor window only. With laststatus=2 every
  -- window draws a bar, so showing it everywhere duplicates it.
  local sw_should_show = (win == vim.api.nvim_get_current_win())
    and (not minimal_items or sw_running or sw_elapsed > 0)
  if sw_should_show and _G.minimal_stopwatch_status_segment then
    local ok_sw, s2 = pcall(_G.minimal_stopwatch_status_segment)
    if ok_sw and type(s2) == "string" and s2 ~= "" then sw_seg = s2 end
  end

  -- Status style presets (Settings > Status Bar Items).
  -- focus style: mode + stopwatch only, even outside Focus Mode.
  -- compact: mode + file + (stopwatch) + Ln/Col.
  -- dev: compact plus file type, Git branch, problem count.
  -- All preset changes read p.statusBarItems fresh each draw.
  if not focus_on and _sb_style == "focus" then
    local mode_hl_f = (mode_str == "INSERT") and "StatusLineModeInsert" or "StatusLineModeNormal"
    local out_f = "%#" .. mode_hl_f .. "# " .. mode_str .. " "
    if sw_seg ~= "" then out_f = out_f .. sep .. "%#StatusLine# " .. sw_seg end
    return out_f .. " "
  end
  if not focus_on and (_sb_style == "compact" or _sb_style == "dev") then
    local mode_hl_c = (mode_str == "INSERT") and "StatusLineModeInsert" or "StatusLineModeNormal"
    local out_c = active_dot .. "%#" .. mode_hl_c .. "# " .. mode_str .. " " .. sep .. "%#StatusLineFileName# " .. fname .. "%#StatusLine#" .. modified
    if _sb_style == "dev" then
      if ft ~= "" and ft ~= "NvimTree" then
        local pretty_c = ft:gsub("^%l", string.upper)
        out_c = out_c .. sep .. "%#StatusLineLang# " .. pretty_c:gsub("%%", "%%%%")
      end
      local gs = package.loaded["gitsigns"]
      local branch = nil
      if gs and gs.status_dict and gs.status_dict.head and gs.status_dict.head ~= "" then branch = gs.status_dict.head end
      if branch then out_c = out_c .. sep .. "%#StatusLineMuted# " .. tostring(branch):gsub("%%", "%%%%") end
      local tot_c = _diag_total(buf)
      if tot_c > 0 then out_c = out_c .. sep .. "%#StatusLineMuted# \u{26a0} " .. tot_c end
    end
    if sw_seg ~= "" then out_c = out_c .. sep .. "%#StatusLine# " .. sw_seg end
    local cur_c = vim.api.nvim_win_get_cursor(win)
    if cur_c and cur_c[1] then
      out_c = out_c .. "%=%#StatusLineMuted# Ln " .. cur_c[1] .. ", Col " .. (cur_c[2] + 1) .. " "
    end
    return out_c
  end

  if focus_on then
    -- Focus mode: mode + FOCUS/task/pomodoro + stopwatch. Nothing else.
    local focus_seg = ""
    if _G.minimal_focus_status_segment then
      local ok_f, seg = pcall(_G.minimal_focus_status_segment)
      if ok_f and type(seg) == "string" and seg ~= "" then focus_seg = seg end
    end
    local out
    if minimal_items then
      out = "%#StatusLineFocus# " .. focus_seg
    else
      local mode_hl = (mode_str == "INSERT") and "StatusLineModeInsert" or "StatusLineModeNormal"
      out = "%#" .. mode_hl .. "# " .. mode_str .. " " .. sep .. "%#StatusLineFocus#" .. focus_seg
    end
    if sw_seg ~= "" then out = out .. sep .. "%#StatusLine# " .. sw_seg end
    return out .. " "
  end

  -- Normal bar, All: mode | file name | file type | problems | stopwatch,
  -- with Ln/Col at the right end.
  -- Normal bar, Minimal: file name only; stopwatch only when it runs
  -- or has a time. No wide empty gap before the stopwatch.
  -- Mode badge formatted as a compact 3-stop theme-gradient capsule (stops 1..3 for Normal, 4..6 for Insert).
  local function format_mode_capsule(mstr)
    if not _grad_hl_available() then
      local fallback_hl = (mstr == "INSERT") and "StatusLineModeInsert" or "StatusLineModeNormal"
      return "%#" .. fallback_hl .. "# " .. mstr .. " "
    end
    local n = #mstr
    local mid = math.max(1, math.floor(n / 2))
    local base = (mstr == "INSERT") and 4 or 1
    local p1 = mstr:sub(1, mid)
    local p2 = mstr:sub(mid + 1)
    return "%#StatusLineGrad" .. base .. "# " .. p1 .. "%#StatusLineGrad" .. math.min(6, base + 1) .. "#" .. p2 .. "%#StatusLineGrad" .. math.min(6, base + 2) .. "# "
  end

  local rec_reg = vim.fn.reg_recording()
  local rec_seg = (rec_reg ~= "") and (sep .. "%#StatusLineRec#● REC @" .. rec_reg) or ""

  local left
  if minimal_items then
    left = active_dot .. "%#" .. fname_hl .. "# " .. fname .. modified
  elseif multi_win and not is_active_win then
    left = "%#" .. fname_hl .. "# " .. fname .. modified
  else
    left = active_dot .. format_mode_capsule(mode_str) .. sep .. "%#StatusLineFileName# " .. fname .. "%#StatusLine#" .. modified
  end
  if minimal_items then
    -- Minimal preset: only mode word + stopwatch. No file name, no language.
    local m_left = format_mode_capsule(mode_str)
    if sw_seg ~= "" then
      return m_left .. sep .. "%#StatusLine# " .. sw_seg .. rec_seg .. " "
    end
    return m_left .. rec_seg .. " "
  end
  -- All only: file type and problem count (only when problems exist),
  -- then stopwatch. Line/column sits at the right end.
  local ft_label = ""
  if ft ~= "" and ft ~= "NvimTree" then
    local pretty = ft:gsub("^%l", string.upper)
    ft_label = sep .. "%#StatusLineLang# " .. pretty:gsub("%%", "%%%%")
  end
  local diag_seg = ""
  local total = _diag_total(buf)
  if total > 0 then
    diag_seg = sep .. "%#StatusLineMuted# \u{26a0} " .. total
  end
  local pos_seg = ""
  local cur = vim.api.nvim_win_get_cursor(win)
  if cur and cur[1] then
    pos_seg = "%#StatusLineMuted# Ln " .. cur[1] .. ", Col " .. (cur[2] + 1) .. " "
  end
  local out = left .. ft_label .. diag_seg .. rec_seg
  if sw_seg ~= "" then out = out .. sep .. "%#StatusLine# " .. sw_seg end
  if pos_seg ~= "" then out = out .. "%=" .. pos_seg else out = out .. " " end
  return out
end

vim.opt_global.statusline = "%!v:lua._G.get_minimal_statusline()"
vim.opt.statusline = "%!v:lua._G.get_minimal_statusline()"

-- Refresh statusline on mode / buffer / resize changes only (main parity).
-- No WinEnter redraw: each window bar is evaluated per window, and the
-- active-split dot moves with focus by itself. A global redrawstatus on
-- every split switch caused visible lag with 2+ splits.
if _G.safe_autocmd then
  _G.safe_autocmd({ "BufEnter", "BufWritePost", "ModeChanged", "VimResized" }, {
    callback = function()
      pcall(vim.cmd, "redrawstatus")
    end,
  })
end

M.get_minimal_statusline = _G.get_minimal_statusline

return M
