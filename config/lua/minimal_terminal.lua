-- =============================================================================
-- MINIMAL CODE EDITOR - INTEGRATED TERMINAL DRAWER & LINE MOVERS
-- =============================================================================
local M = {}

-- Forward declaration: close_terminal_by_index / kill_active_terminal run
-- before the definition below and must resolve to this same local, not to a
-- nil global (that was the "attempt to call global 'update_terminal_title'"
-- keybind error when killing a terminal).
local update_terminal_title
if _G._minimal_terminal_loaded then
  return M
end
_G._minimal_terminal_loaded = true
local _minimal_terminal_loaded = true

local ui_state = require("minimal_ui_state")
local prefs = require("minimal_prefs")
local themes = require("minimal_themes")
local folding = require("minimal_folding")
local core_utils = require("minimal_core_utils")
local statusline = require("minimal_statusline")

local find_editor_win = core_utils.find_editor_win
local safe_autocmd = core_utils.safe_autocmd
local safe_getcwd = core_utils.safe_getcwd
local is_editable_buffer = core_utils.is_editable_buffer

-- Lazy require to avoid circular dependency (chrome -> terminal -> chrome)
local function get_chrome()
  return require("minimal_chrome")
end

-- 17. Built-in VS Code-style Bottom Terminal Drawer (bash with Git Profile & Multiple Tabs)
M.term_instances = {}
M.active_term_idx = 1
local term_win = nil
local term_height = 24
local _setting_height = nil
M.get_term_win = function()
  return term_win
end
M.set_term_height = function(h)
  local nh = math.max(4, tonumber(h) or 24)
  _setting_height = nh
  term_height = nh
  M.term_height = nh
end
_G.set_term_height = M.set_term_height
_G.minimal_set_term_height = M.set_term_height
M.term_height = 24
local function _load_term_height_from_settings()
  local ok, themes = pcall(require, "minimal_themes")
  if not ok or not themes or not themes.FontEngine or not themes.FontEngine.get_config then
    return nil
  end
  local ok2, cfg = pcall(themes.FontEngine.get_config)
  if not ok2 or type(cfg) ~= "table" or type(cfg.terminal) ~= "table" then
    return nil
  end
  local h = tonumber(cfg.terminal.height)
  if h and h >= 4 and h <= 80 then
    return h
  end
  return nil
end
local function _apply_height()
  local h = _load_term_height_from_settings() or _setting_height or term_height
  -- Clamp to screen: leave room for the editor above the drawer.
  local maxh = math.max(6, (vim.o.lines or 40) - 6)
  if h > maxh then
    h = maxh
  end
  term_height = h
  M.term_height = h
  return h
end
M.sidebar_width = M.sidebar_width or 24

local function is_valid_win(w)
  return w and vim.api.nvim_win_is_valid(w)
end
local function is_valid_buf(b)
  return b and vim.api.nvim_buf_is_valid(b)
end

-- Tag the drawer window so find_editor_win() never mistakes it for an
-- editor split (find_editor_win excludes vim.w.minimal_terminal_drawer).
local function tag_term_win()
  if is_valid_win(term_win) then
    vim.w[term_win].minimal_terminal_drawer = true
  end
end

-- Safety net: a non-terminal buffer must never be displayed in the drawer
-- window. Paths like :edit / bufferline goto / tree open while the drawer
-- had focus would otherwise leave the opened file living in the terminal
-- split ("editor split instead of a terminal"). Move the buffer back to
-- the editor window and restore the terminal buffer in the drawer.
local drawer_redirecting = false
safe_autocmd("BufEnter", {
  callback = function(args)
    if drawer_redirecting then
      return
    end
    if not is_valid_win(term_win) then
      return
    end
    local buf = args.buf
    if not buf or not is_valid_buf(buf) then
      return
    end
    if vim.api.nvim_win_get_buf(term_win) ~= buf then
      return
    end
    -- Only real file buffers belong in the editor. Scratch/nofile buffers
    -- (e.g. the not-yet-started terminal buffer during drawer creation)
    -- must not be redirected.
    if vim.bo[buf].buftype ~= "" then
      return
    end
    if vim.api.nvim_win_get_config(term_win).relative ~= "" then
      return
    end
    drawer_redirecting = true
    local term_buf = nil
    local inst = M.term_instances[M.active_term_idx] or M.term_instances[1]
    if inst and is_valid_buf(inst.buf) and vim.bo[inst.buf].buftype == "terminal" then
      term_buf = inst.buf
    end
    if not term_buf then
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if is_valid_buf(b) and vim.bo[b].buftype == "terminal" then
          term_buf = b
          break
        end
      end
    end
    if term_buf then
      pcall(vim.api.nvim_win_set_buf, term_win, term_buf)
    end
    local ed = find_editor_win()
    if ed and is_valid_win(ed) and ed ~= term_win then
      pcall(vim.api.nvim_win_set_buf, ed, buf)
    elseif term_buf then
      pcall(vim.api.nvim_set_current_win, term_win)
      vim.cmd("aboveleft split")
      local nw = vim.api.nvim_get_current_win()
      pcall(vim.api.nvim_win_set_buf, nw, buf)
    end
    drawer_redirecting = false
  end,
})

local function sync_statusline_with_terminal()
  local p = prefs.prefs or {}
  -- Clean rule in all modes: when the terminal drawer is open, hide the
  -- status bar. The line above the terminal is then a clean separator.
  -- The Focus timer and the stopwatch pause in the editor. They do not show
  -- over or in the terminal. The editor bar returns when the drawer closes.
  if is_valid_win(term_win) then
    vim.o.laststatus = 0
    vim.opt_global.laststatus = 0
    for _, w in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(w) and w ~= term_win and vim.api.nvim_win_get_config(w).relative == "" then
        if vim.wo[w].statusline ~= "%!v:lua._G.get_minimal_statusline()" then
          pcall(function()
            vim.wo[w].statusline = "%!v:lua._G.get_minimal_statusline()"
          end)
        end
        pcall(function()
          vim.wo[w].laststatus = 0
        end)
      end
    end
    pcall(function()
      vim.wo[term_win].laststatus = 0
    end)
    pcall(function()
      vim.wo[term_win].statusline = ""
    end)
    pcall(function()
      vim.wo[term_win].winhighlight =
        "WinSeparator:WinSeparator,StatusLine:Normal,StatusLineNC:Normal,WinBar:MinimalTermFill,WinBarNC:MinimalTermFill"
    end)
  else
    local focus_on = ((_G._minimal_focus and _G._minimal_focus.active == true) or p.focusMode == true)
    local sw_running = (_G._minimal_stopwatch and _G._minimal_stopwatch.running == true)
    local base = (focus_on or sw_running) and 2 or ((p.showStatusBar == false) and 0 or 2)
    vim.o.laststatus = base
    vim.opt_global.laststatus = base
    if get_chrome().update_window_winbar then
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_is_valid(win) then
          pcall(get_chrome().update_window_winbar, win)
        end
      end
    end
  end
end

local function persist_terminal_height(h)
  -- Only a real terminal-drawer height may be saved. At boot/reload the
  -- window is briefly tiny (or a non-terminal buffer fills it); saving
  -- those moments was wiping the stored height after every reload.
  if not is_valid_win(term_win) then
    return
  end
  if not h or h < 4 or h > 80 then
    return
  end
  local okbuf, tb = pcall(vim.api.nvim_win_get_buf, term_win)
  if not okbuf or not tb or not is_valid_buf(tb) then
    return
  end
  if vim.bo[tb].buftype ~= "terminal" then
    return
  end
  term_height = h
  M.term_height = h
  _setting_height = h
  if themes.FontEngine and themes.FontEngine.get_config and themes.FontEngine.save_config then
    local ok, cfg = pcall(themes.FontEngine.get_config)
    if ok and cfg then
      cfg.terminal = cfg.terminal or {}
      if cfg.terminal.height ~= h then
        cfg.terminal.height = h
        pcall(themes.FontEngine.save_config, cfg)
      end
    end
  else
    local state_file = vim.fn.stdpath("state") .. "/font_config.json"
    pcall(function()
      local content = vim.fn.readfile(state_file)
      local data = vim.fn.json_decode(table.concat(content, "\n")) or {}
      data.terminal = data.terminal or {}
      if data.terminal.height ~= h then
        data.terminal.height = h
        vim.fn.writefile({ vim.fn.json_encode(data) }, state_file)
      end
    end)
  end
end
M.persist_terminal_height = persist_terminal_height

M.resize_sidebar = function(delta)
  local ok_t, api = pcall(require, "nvim-tree.api")
  if not ok_t or not api.tree or not pcall(api.tree.is_visible) or not api.tree.is_visible() then
    return
  end
  local tw = api.tree.winid()
  if not tw or not vim.api.nvim_win_is_valid(tw) then
    local ok_v, view = pcall(require, "nvim-tree.view")
    if ok_v and view.get_winnr then
      tw = view.get_winnr()
    end
  end
  if not tw or not vim.api.nvim_win_is_valid(tw) then
    return
  end
  local cur_w = vim.api.nvim_win_get_width(tw)
  local new_w = math.max(16, math.min(90, cur_w + delta))
  M.sidebar_width = new_w
  vim.g._minimal_saved_sidebar_width = new_w
  local ok_c, ch = pcall(get_chrome)
  if ok_c and ch then
    ch.sidebar_width = new_w
  end
  pcall(function()
    vim.wo[tw].winfixwidth = true
  end)

  local ok_v, view = pcall(require, "nvim-tree.view")
  if ok_v and view.resize then
    pcall(view.resize, new_w)
  else
    pcall(vim.api.nvim_win_set_width, tw, new_w)
  end

  if themes.FontEngine and themes.FontEngine.save_config then
    local cfg = themes.FontEngine.get_config()
    if cfg and cfg.sidebar then
      cfg.sidebar.width = new_w
      pcall(themes.FontEngine.save_config, cfg)
    end
  end
end

M.resize_terminal = function(delta)
  if not is_valid_win(term_win) then
    return
  end
  local cur_h = vim.api.nvim_win_get_height(term_win)
  local max_h = math.floor((vim.o.lines or 40) * 0.8)
  local new_h = math.max(4, math.min(max_h, cur_h + delta))
  pcall(vim.api.nvim_win_set_height, term_win, new_h)
  persist_terminal_height(new_h)
end

M.handle_alt_left = function()
  local ok_t, api = pcall(require, "nvim-tree.api")
  if ok_t and api.tree and pcall(api.tree.is_visible) and api.tree.is_visible() then
    M.resize_sidebar(-2)
    return
  end
  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if vim.bo[cur_buf].buftype == "terminal" or cur_win == term_win then
    M.resize_terminal(-2)
  end
end

M.handle_alt_right = function()
  local ok_t, api = pcall(require, "nvim-tree.api")
  if ok_t and api.tree and pcall(api.tree.is_visible) and api.tree.is_visible() then
    M.resize_sidebar(2)
    return
  end
  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if vim.bo[cur_buf].buftype == "terminal" or cur_win == term_win then
    M.resize_terminal(2)
  end
end

M.move_line_down = function()
  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if vim.bo[cur_buf].buftype == "terminal" or cur_win == term_win then
    M.resize_terminal(-2)
    return
  end
  if not is_editable_buffer(cur_buf) then
    return
  end

  local m = vim.fn.mode()
  local total = vim.api.nvim_buf_line_count(cur_buf)
  if m:match("[vV\22sS\19]") then
    if m:match("[sS\19]") then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    local vstart = vim.fn.getpos("v")[2]
    local vcur = vim.fn.getcurpos()[2]
    local r1 = math.min(vstart, vcur)
    local r2 = math.max(vstart, vcur)
    if r2 < total then
      local block = vim.api.nvim_buf_get_lines(cur_buf, r1 - 1, r2, false)
      local target = vim.api.nvim_buf_get_lines(cur_buf, r2, r2 + 1, false)[1]
      local new_lines = { target }
      for _, l in ipairs(block) do
        table.insert(new_lines, l)
      end
      pcall(vim.api.nvim_buf_set_lines, cur_buf, r1 - 1, r2 + 1, false, new_lines)
      vim.cmd("normal! \27")
      pcall(vim.api.nvim_win_set_cursor, cur_win, { r1 + 1, 0 })
      vim.cmd("normal! V")
      pcall(vim.api.nvim_win_set_cursor, cur_win, { r2 + 1, 0 })
    end
  else
    local cur = vim.api.nvim_win_get_cursor(cur_win)
    local row, col = cur[1], cur[2]
    if row < total then
      local lines = vim.api.nvim_buf_get_lines(cur_buf, row - 1, row + 1, false)
      pcall(vim.api.nvim_buf_set_lines, cur_buf, row - 1, row + 1, false, { lines[2], lines[1] })
      pcall(vim.api.nvim_win_set_cursor, cur_win, { row + 1, math.min(col, #(lines[1] or "")) })
    end
  end
end

M.move_line_up = function()
  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if vim.bo[cur_buf].buftype == "terminal" or cur_win == term_win then
    M.resize_terminal(2)
    return
  end
  if not core_utils.is_editable_buffer(cur_buf) then
    return
  end

  local m = vim.fn.mode()
  if m:match("[vV\22sS\19]") then
    if m:match("[sS\19]") then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    local vstart = vim.fn.getpos("v")[2]
    local vcur = vim.fn.getcurpos()[2]
    local r1 = math.min(vstart, vcur)
    local r2 = math.max(vstart, vcur)
    if r1 > 1 then
      local target = vim.api.nvim_buf_get_lines(cur_buf, r1 - 2, r1 - 1, false)[1]
      local block = vim.api.nvim_buf_get_lines(cur_buf, r1 - 1, r2, false)
      local new_lines = {}
      for _, l in ipairs(block) do
        table.insert(new_lines, l)
      end
      table.insert(new_lines, target)
      pcall(vim.api.nvim_buf_set_lines, cur_buf, r1 - 2, r2, false, new_lines)
      vim.cmd("normal! \27")
      pcall(vim.api.nvim_win_set_cursor, cur_win, { r1 - 1, 0 })
      vim.cmd("normal! V")
      pcall(vim.api.nvim_win_set_cursor, cur_win, { r2 - 1, 0 })
    end
  else
    local cur = vim.api.nvim_win_get_cursor(cur_win)
    local row, col = cur[1], cur[2]
    if row > 1 then
      local lines = vim.api.nvim_buf_get_lines(cur_buf, row - 2, row, false)
      pcall(vim.api.nvim_buf_set_lines, cur_buf, row - 2, row, false, { lines[2], lines[1] })
      pcall(vim.api.nvim_win_set_cursor, cur_win, { row - 1, math.min(col, #(lines[2] or "")) })
    end
  end
end

M.copy_line_down = function()
  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if not core_utils.is_editable_buffer(cur_buf) then
    return
  end

  local m = vim.fn.mode()
  if m:match("[vV\22sS\19]") then
    if m:match("[sS\19]") then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    local vstart = vim.fn.getpos("v")[2]
    local vcur = vim.fn.getcurpos()[2]
    local r1 = math.min(vstart, vcur)
    local r2 = math.max(vstart, vcur)
    local block = vim.api.nvim_buf_get_lines(cur_buf, r1 - 1, r2, false)
    local count = #block
    pcall(vim.api.nvim_buf_set_lines, cur_buf, r2, r2, false, block)
    vim.cmd("normal! \27")
    pcall(vim.api.nvim_win_set_cursor, cur_win, { r2 + 1, 0 })
    vim.cmd("normal! V")
    pcall(vim.api.nvim_win_set_cursor, cur_win, { r2 + count, 0 })
  else
    local cur = vim.api.nvim_win_get_cursor(cur_win)
    local row, col = cur[1], cur[2]
    local line = vim.api.nvim_buf_get_lines(cur_buf, row - 1, row, false)[1] or ""
    pcall(vim.api.nvim_buf_set_lines, cur_buf, row, row, false, { line })
    pcall(vim.api.nvim_win_set_cursor, cur_win, { row + 1, col })
  end
end

M.copy_line_up = function()
  local cur_win = vim.api.nvim_get_current_win()
  local cur_buf = vim.api.nvim_win_get_buf(cur_win)
  if not core_utils.is_editable_buffer(cur_buf) then
    return
  end

  local m = vim.fn.mode()
  if m:match("[vV\22sS\19]") then
    if m:match("[sS\19]") then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
    end
    local vstart = vim.fn.getpos("v")[2]
    local vcur = vim.fn.getcurpos()[2]
    local r1 = math.min(vstart, vcur)
    local r2 = math.max(vstart, vcur)
    local block = vim.api.nvim_buf_get_lines(cur_buf, r1 - 1, r2, false)
    local count = #block
    pcall(vim.api.nvim_buf_set_lines, cur_buf, r1 - 1, r1 - 1, false, block)
    vim.cmd("normal! \27")
    pcall(vim.api.nvim_win_set_cursor, cur_win, { r1 + count, 0 })
    vim.cmd("normal! V")
    pcall(vim.api.nvim_win_set_cursor, cur_win, { r2 + count, 0 })
  else
    local cur = vim.api.nvim_win_get_cursor(cur_win)
    local row, col = cur[1], cur[2]
    local line = vim.api.nvim_buf_get_lines(cur_buf, row - 1, row, false)[1] or ""
    pcall(vim.api.nvim_buf_set_lines, cur_buf, row - 1, row - 1, false, { line })
    pcall(vim.api.nvim_win_set_cursor, cur_win, { row, col })
  end
end

M.handle_alt_up = function()
  M.move_line_up()
end

M.handle_alt_down = function()
  M.move_line_down()
end

local function clean_terminal_instances()
  local valid = {}
  for _, inst in ipairs(M.term_instances) do
    if is_valid_buf(inst.buf) then
      table.insert(valid, inst)
    end
  end
  M.term_instances = valid
  if M.active_term_idx > #M.term_instances then
    M.active_term_idx = math.max(1, #M.term_instances)
  end
end

M.close_terminal_by_index = function(idx)
  clean_terminal_instances()
  idx = tonumber(idx)
  if not idx or idx < 1 or idx > #M.term_instances then
    return
  end

  local target_inst = M.term_instances[idx]
  if not target_inst then
    return
  end

  local dead_buf = target_inst.buf
  table.remove(M.term_instances, idx)

  if #M.term_instances == 0 then
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    if is_valid_win(term_win) then
      pcall(vim.api.nvim_win_close, term_win, true)
      term_win = nil
    end
    sync_statusline_with_terminal()
    M.active_term_idx = 1
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.cmd, "startinsert")
    end
  else
    if M.active_term_idx >= idx then
      M.active_term_idx = math.max(1, M.active_term_idx - 1)
    end
    local next_inst = M.term_instances[M.active_term_idx]
    if next_inst and is_valid_buf(next_inst.buf) and is_valid_win(term_win) then
      vim.api.nvim_win_set_buf(term_win, next_inst.buf)
      pcall(vim.cmd, "startinsert")
    end
  end

  if is_valid_buf(dead_buf) then
    pcall(vim.cmd, "silent! bdelete! " .. dead_buf)
  end

  update_terminal_title()
end

M.kill_active_terminal = function()
  clean_terminal_instances()
  if #M.term_instances == 0 then
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      vim.api.nvim_set_current_win(ed)
    end
    if is_valid_win(term_win) then
      pcall(vim.api.nvim_win_close, term_win, true)
      term_win = nil
    end
    sync_statusline_with_terminal()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.cmd, "startinsert")
    end
    return
  end
  M.close_terminal_by_index(M.active_term_idx)
end

M.click_close_terminal = function(minwid, clicks, button, mods)
  vim.schedule(function()
    M.close_terminal_by_index(minwid)
  end)
end

M.click_select_terminal = function(minwid, clicks, button, mods)
  vim.schedule(function()
    minwid = tonumber(minwid)
    if minwid and minwid >= 1 and minwid <= #M.term_instances then
      M.active_term_idx = minwid
      local inst = M.term_instances[minwid]
      if inst and is_valid_buf(inst.buf) and is_valid_win(term_win) then
        vim.api.nvim_win_set_buf(term_win, inst.buf)
        update_terminal_title()
        pcall(vim.cmd, "startinsert")
      end
    end
  end)
end

local _term_hl_sig = nil
local _term_winbar_cache_key = nil
local _term_winbar_cache_str = ""

local function apply_terminal_tab_highlights()
  local is_light = (vim.o.background == "light")
  local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local comm = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  local fn_h = vim.api.nvim_get_hl(0, { name = "Function", link = false })
  local border_h = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false })
  local tg = core_utils.get_theme_gradient and core_utils.get_theme_gradient(4) or nil

  local hex = function(h, key, fallback)
    return (h and h[key]) and string.format("#%06x", h[key]) or fallback
  end

  local is_trans = (vim.g.minimal_transparent == true) or not (norm and norm.bg)
  local norm_fg = hex(norm, "fg", is_light and "#16191f" or "#d4d9e8")
  local active_fg = is_light and norm_fg or "#ffffff"
  local muted_fg = hex(comm, "fg", is_light and "#525b68" or "#6c7086")
  local accent_fg = (tg and tg.stops and string.format("#%06x", tg.stops[1]))
    or hex(fn_h, "fg", is_light and "#0052cc" or "#61afef")
  local sep_fg = hex(border_h, "fg", is_light and "#c8d0dc" or "#2c3246")
  local close_active_fg = is_light and "#464e5c" or "#9aa3b8"

  local active_bg, bar_bg
  if is_trans then
    active_bg = "NONE"
    bar_bg = "NONE"
  else
    active_bg = string.format("#%06x", norm.bg)
    if core_utils.blend_rgb then
      local shade = is_light and 0xe6ebf4 or 0x05070c
      bar_bg = string.format("#%06x", core_utils.blend_rgb(norm.bg, shade, is_light and 0.42 or 0.30))
    else
      bar_bg = is_light and "#e9edf5" or "#0c0f18"
    end
  end

  vim.api.nvim_set_hl(0, "MinimalTermFill", { fg = muted_fg, bg = bar_bg })
  vim.api.nvim_set_hl(0, "MinimalTermSep", { fg = sep_fg, bg = bar_bg })
  vim.api.nvim_set_hl(0, "MinimalTermAccentActive", { fg = accent_fg, bg = active_bg, bold = true })
  vim.api.nvim_set_hl(0, "MinimalTermIconActive", { fg = accent_fg, bg = active_bg })
  vim.api.nvim_set_hl(0, "MinimalTermTabActive", { fg = active_fg, bg = active_bg, bold = true })
  vim.api.nvim_set_hl(0, "MinimalTermCloseActive", { fg = close_active_fg, bg = active_bg })
  vim.api.nvim_set_hl(0, "MinimalTermIconInactive", { fg = muted_fg, bg = bar_bg })
  vim.api.nvim_set_hl(0, "MinimalTermTabInactive", { fg = muted_fg, bg = bar_bg })
  vim.api.nvim_set_hl(0, "MinimalTermCloseInactive", { fg = sep_fg, bg = bar_bg })

  _term_hl_sig = table.concat({
    tostring(vim.g.colors_name or ""),
    tostring(vim.o.background or ""),
    tostring(vim.g.minimal_transparent),
  }, "|")
  _term_winbar_cache_key = nil
end
M.apply_terminal_theme_highlights = apply_terminal_tab_highlights

safe_autocmd("ColorScheme", {
  callback = function()
    vim.schedule(function()
      apply_terminal_tab_highlights()
      if is_valid_win(term_win) then
        pcall(vim.cmd, "redraw")
      end
    end)
  end,
})

M.terminal_winbar = function()
  local cur_hl_sig = table.concat({
    tostring(vim.g.colors_name or ""),
    tostring(vim.o.background or ""),
    tostring(vim.g.minimal_transparent),
  }, "|")
  if cur_hl_sig ~= _term_hl_sig then
    apply_terminal_tab_highlights()
  end

  local sig_parts = { tostring(M.active_term_idx), cur_hl_sig }
  for _, inst in ipairs(M.term_instances) do
    sig_parts[#sig_parts + 1] = tostring(inst.buf) .. ":" .. (inst.name or "")
  end
  local sig = table.concat(sig_parts, "|")
  if sig == _term_winbar_cache_key then
    return _term_winbar_cache_str
  end
  clean_terminal_instances()
  if #M.term_instances == 0 then
    _term_winbar_cache_key = sig
    _term_winbar_cache_str = ""
    return ""
  end

  local parts = {}

  for i, inst in ipairs(M.term_instances) do
    local is_active = (i == M.active_term_idx)
    local safe_name = tostring(inst.name or "Terminal"):gsub("%%", "%%%%")
    if is_active then
      table.insert(
        parts,
        string.format(
          "%%%d@v:lua._G.click_select_terminal@%%#MinimalTermTabActive#  %s %%X%%#MinimalTermCloseActive#%%%d@v:lua._G.click_close_terminal@× %%X",
          i,
          safe_name,
          i
        )
      )
    else
      if i > 1 and (i - 1) ~= M.active_term_idx then
        table.insert(parts, "%#MinimalTermSep# · ")
      end
      table.insert(
        parts,
        string.format(
          "%%%d@v:lua._G.click_select_terminal@%%#MinimalTermTabInactive#  %s  %%X",
          i,
          safe_name
        )
      )
    end
  end

  table.insert(parts, "%#MinimalTermFill#%=")

  local out = table.concat(parts, "")
  local sig2_parts = { tostring(M.active_term_idx), cur_hl_sig }
  for _, inst in ipairs(M.term_instances) do
    sig2_parts[#sig2_parts + 1] = tostring(inst.buf) .. ":" .. (inst.name or "")
  end
  _term_winbar_cache_key = table.concat(sig2_parts, "|")
  _term_winbar_cache_str = out
  return out
end

function update_terminal_title()
  apply_terminal_tab_highlights()
  if is_valid_win(term_win) then
    pcall(function()
      vim.wo[term_win].winbar = "%!v:lua._G.terminal_winbar()"
      vim.wo[term_win].statusline = " "
      vim.wo[term_win].foldenable = false
      vim.wo[term_win].foldcolumn = "0"
      vim.wo[term_win].list = false
      vim.wo[term_win].winhighlight =
        "WinSeparator:WinSeparator,StatusLine:Normal,StatusLineNC:Normal,WinBar:MinimalTermFill,WinBarNC:MinimalTermFill"
    end)
  end
end

-- Rename the terminal tab (integrated terminal instance) of the terminal buffer
-- that currently has focus. Bound to F2 while focused in an active terminal.
M.rename_terminal_tab = function()
  local cur_buf = vim.api.nvim_get_current_buf()
  if not (cur_buf and vim.api.nvim_buf_is_valid(cur_buf)) then
    return false
  end
  if vim.bo[cur_buf].buftype ~= "terminal" then
    return false
  end
  local inst, inst_idx
  if M.term_instances then
    for i, t in ipairs(M.term_instances) do
      if t.buf == cur_buf then
        inst = t
        inst_idx = i
        break
      end
    end
  end
  if not inst then
    return false
  end
  local cur_name = inst.name or "Git Bash"
  local origin_win = vim.api.nvim_get_current_win()

  -- Fallback to the standard floating prompt if the terminal window is unavailable.
  if not (term_win and vim.api.nvim_win_is_valid(term_win)) then
    vim.ui.input({ prompt = "Rename terminal tab: ", default = cur_name }, function(new_name)
      if new_name and new_name ~= "" and new_name ~= cur_name then
        inst.name = new_name
        if vim.api.nvim_buf_is_valid(cur_buf) and vim.api.nvim_buf_get_name(cur_buf) == "" then
          pcall(vim.api.nvim_buf_set_name, cur_buf, new_name)
        end
      end
      vim.schedule(function()
        local target = (origin_win and vim.api.nvim_win_is_valid(origin_win)) and origin_win or term_win
        if target and vim.api.nvim_win_is_valid(target) then
          pcall(vim.api.nvim_set_current_win, target)
          local b = vim.api.nvim_win_get_buf(target)
          if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "terminal" then
            pcall(vim.cmd, "startinsert")
          end
        end
        if term_win and vim.api.nvim_win_is_valid(term_win) then
          update_terminal_title()
        end
      end)
    end)
    return true
  end

  -- Compute the display column of the active terminal tab inside the winbar.
  local prefix_width = 0
  for i = 1, (inst_idx or 1) - 1 do
    local t = M.term_instances[i]
    local nm = (t and t.name) or "Terminal"
    local sep = (i > 1 and (i - 1) ~= M.active_term_idx) and 1 or 0
    local tab_text = "  " .. nm .. " × "
    prefix_width = prefix_width + sep + vim.fn.strdisplaywidth(tab_text)
  end

  local wpos = vim.api.nvim_win_get_position(term_win)
  local float_row = math.max(0, wpos[1] - 1)
  local float_col = wpos[2] + prefix_width

  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_renaming = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { cur_name })

  local width = math.max(16, #cur_name + 6)
  local height = 1
  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  if float_col + width > ui.width then
    float_col = math.max(0, ui.width - width - 2)
  end

  local closed = false
  local win
  local function close_float()
    if closed then
      return
    end
    closed = true
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
  end

  local function restore_terminal_focus()
    vim.schedule(function()
      local target = (origin_win and vim.api.nvim_win_is_valid(origin_win)) and origin_win or term_win
      if target and vim.api.nvim_win_is_valid(target) then
        pcall(vim.api.nvim_set_current_win, target)
        local b = vim.api.nvim_win_get_buf(target)
        if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "terminal" then
          pcall(vim.cmd, "startinsert")
        end
      end
      if term_win and vim.api.nvim_win_is_valid(term_win) then
        update_terminal_title()
      end
    end)
  end

  win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = float_row,
    col = float_col,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = " Rename ",
    title_pos = "center",
    zindex = 65,
  })
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  vim.wo[win].sidescrolloff = 0
  vim.wo[win].wrap = false
  if prefs.get_default_guicursor then
    vim.opt.guicursor = prefs.get_default_guicursor()
  end
  pcall(vim.api.nvim_win_set_cursor, win, { 1, #cur_name })

  local function commit()
    local text = vim.trim(vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or "")
    close_float()
    if text ~= "" and text ~= cur_name then
      inst.name = text
      if vim.api.nvim_buf_is_valid(cur_buf) and vim.api.nvim_buf_get_name(cur_buf) == "" then
        pcall(vim.api.nvim_buf_set_name, cur_buf, text)
      end
    end
    restore_terminal_focus()
  end

  local function cancel()
    close_float()
    restore_terminal_focus()
  end

  vim.keymap.set({ "n", "i", "s" }, "<CR>", commit, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s" }, "<Esc>", cancel, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s" }, "<C-c>", cancel, { buffer = buf, nowait = true })

  -- Allow Left/Right/Home/End navigation out of Select mode into Insert mode
  vim.keymap.set("s", "<Left>", function()
    vim.cmd("stopinsert")
    vim.api.nvim_win_set_cursor(win, { 1, 0 })
    pcall(vim.cmd, "startinsert")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<Home>", function()
    vim.cmd("stopinsert")
    vim.api.nvim_win_set_cursor(win, { 1, 0 })
    pcall(vim.cmd, "startinsert")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<Right>", function()
    vim.cmd("stopinsert")
    local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
    vim.api.nvim_win_set_cursor(win, { 1, #line })
    pcall(vim.cmd, "startinsert!")
  end, { buffer = buf, nowait = true })
  vim.keymap.set("s", "<End>", function()
    vim.cmd("stopinsert")
    local line = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or ""
    vim.api.nvim_win_set_cursor(win, { 1, #line })
    pcall(vim.cmd, "startinsert!")
  end, { buffer = buf, nowait = true })

  safe_autocmd({ "BufLeave", "WinLeave" }, {
    buffer = buf,
    once = true,
    callback = function()
      if not closed then
        cancel()
      end
    end,
  })

  -- Auto-select existing tab name in Select mode so typing immediately replaces it
  vim.cmd("stopinsert")
  vim.cmd("normal! 0v$" .. vim.api.nvim_replace_termcodes("<C-g>", true, false, true))
  return true
end

M.autosave_all_modified = function(force)
  if not force and prefs.prefs.autoSave == "off" then
    return
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.api.nvim_buf_is_valid(b)
      and vim.bo[b].modified
      and vim.bo[b].buftype == ""
      and vim.bo[b].modifiable
      and not vim.bo[b].readonly
      and not vim.b[b].is_picker
      -- Never autosave large files on the pause timer: a synchronous full
      -- buffer write of a huge file stalls typing/input.
      and not vim.b[b].minimal_large_file
      and vim.api.nvim_buf_line_count(b) <= 20000
    then
      local name = vim.api.nvim_buf_get_name(b)
      if
        name ~= "" and (vim.fn.filereadable(name) == 1 or vim.fn.filewritable(vim.fn.fnamemodify(name, ":h")) == 2)
      then
        pcall(vim.api.nvim_buf_call, b, function()
          pcall(vim.cmd, "silent! noautocmd write")
        end)
      end
    end
  end
end

safe_autocmd({ "TermOpen", "BufWinEnter", "WinEnter" }, {
  callback = function(args)
    if not is_valid_win(term_win) then
      return
    end
    if args.event ~= "TermOpen" then
      local buf_is_term = args.buf and vim.api.nvim_buf_is_valid(args.buf) and vim.bo[args.buf].buftype == "terminal"
      if vim.api.nvim_get_current_win() ~= term_win and not buf_is_term then
        return
      end
    end
    update_terminal_title()
    if vim.api.nvim_get_current_win() == term_win then
      sync_statusline_with_terminal()
    end
  end,
})

M.new_terminal = function()
  local _prefs = prefs.prefs or prefs.defaults or {}
  if _prefs.showTerminalBar == false then
    vim.notify("Terminal is off in Settings", vim.log.levels.WARN)
    return
  end
  if core_utils.ensure_valid_cwd then
    local ok_cwd, missing_dir, fallback_dir = core_utils.ensure_valid_cwd()
    if not ok_cwd and missing_dir and missing_dir ~= "" then
      vim.notify(
        "Workspace folder removed — opening terminal in " .. vim.fn.fnamemodify(fallback_dir, ":~"),
        vim.log.levels.INFO
      )
    end
  end
  if vim.g.minimal_mc_active then
    local k = require("minimal_keys")
    if k.handle_escape then
      pcall(k.handle_escape)
    end
  end
  M.autosave_all_modified()
  clean_terminal_instances()
  local ed = find_editor_win()
  local new_buf = vim.api.nvim_create_buf(false, true)

  vim.b[new_buf].is_picker = true
  local target_h = _apply_height()
  local newly_opened = not is_valid_win(term_win)
  if newly_opened then
    if ed then
      vim.api.nvim_set_current_win(ed)
    end
    vim.cmd("botright " .. target_h .. "split")
    term_win = vim.api.nvim_get_current_win()
    tag_term_win()
    vim.wo[term_win].winfixheight = true
  else
    vim.api.nvim_set_current_win(term_win)
  end

  vim.api.nvim_win_set_buf(term_win, new_buf)
  sync_statusline_with_terminal()
  -- Hiding the statusline frees 1 row that Neovim gives to the bottom split;
  -- re-apply target_h so opening never grows the saved height by +1.
  if is_valid_win(term_win) and vim.api.nvim_win_get_height(term_win) ~= target_h then
    pcall(vim.api.nvim_win_set_height, term_win, target_h)
  end

  local function read_shell_pref()
    local pref = "auto"
    local st_file = vim.fn.stdpath("state") .. "/font_config.json"
    if vim.fn.filereadable(st_file) == 1 then
      local ok_fc, fc_raw = pcall(vim.fn.readfile, st_file)
      if ok_fc and fc_raw and #fc_raw > 0 then
        local ok_jd, fc_data = pcall(vim.fn.json_decode, table.concat(fc_raw, "\n"))
        if ok_jd and type(fc_data) == "table" then
          if type(fc_data.terminal) == "table" and fc_data.terminal.shell then
            pref = fc_data.terminal.shell
          elseif fc_data.terminal_shell then
            pref = fc_data.terminal_shell
          end
        end
      end
    end
    return pref
  end

  local shell_pref = read_shell_pref()
  local cmd
  local term_opts = {}
  if vim.fn.has("win32") == 1 then
    if shell_pref == "bash" and vim.fn.executable("bash.exe") == 1 then
      cmd = { "bash.exe", "-l", "-i" }
    elseif
      shell_pref == "cmd"
      or (shell_pref == "auto" and vim.fn.executable("pwsh.exe") ~= 1 and vim.fn.executable("powershell.exe") ~= 1)
    then
      cmd = { "cmd.exe" }
    elseif (shell_pref == "pwsh" or shell_pref == "auto") and vim.fn.executable("pwsh.exe") == 1 then
      cmd = { "pwsh.exe", "-NoLogo" }
    elseif vim.fn.executable("powershell.exe") == 1 then
      cmd = { "powershell.exe", "-NoLogo" }
    else
      cmd = { "cmd.exe" }
    end
    term_opts.env = {
      TERM = "xterm-256color",
      COLORTERM = "truecolor",
      GIT_CONFIG_COUNT = "1",
      GIT_CONFIG_KEY_0 = "color.ui",
      GIT_CONFIG_VALUE_0 = "always",
    }
  else
    local mr = vim.env.MINIMAL_ROOT
    local rc_candidates = {}
    if mr and mr ~= "" then
      table.insert(rc_candidates, mr .. "/config/terminal_rc.sh")
    end
    table.insert(rc_candidates, vim.fn.stdpath("config") .. "/terminal_rc.sh")
    table.insert(rc_candidates, vim.fn.stdpath("data") .. "/repo/config/terminal_rc.sh")
    table.insert(rc_candidates, vim.fn.expand("~/.local/share/minimal/repo/config/terminal_rc.sh"))
    table.insert(rc_candidates, vim.fn.expand("~/.config/nvim/terminal_rc.sh"))
    local rc_file = rc_candidates[1]
    for _, cand in ipairs(rc_candidates) do
      if vim.fn.filereadable(cand) == 1 then
        rc_file = cand
        break
      end
    end
    local bash_hist = vim.fn.expand("~/.bash_history")
    local shell_pref2 = shell_pref
    if shell_pref2 == "auto" then
      local def = vim.env.SHELL or ""
      local base = def:match("([^/]+)$") or ""
      if base == "zsh" or base == "fish" or base == "sh" then
        shell_pref2 = base
      elseif base == "bash" then
        shell_pref2 = "bash"
      else
        shell_pref2 = "bash"
      end
    end
    cmd = {
      "/usr/bin/env",
      "-u",
      "KITTY_PID",
      "-u",
      "KITTY_WINDOW_ID",
      "-u",
      "KITTY_PUBLIC_KEY",
      "-u",
      "KITTY_INSTALLATION_DIR",
      "-u",
      "TERMINFO",
      "-u",
      "STARSHIP_SHELL",
      "-u",
      "NO_COLOR",
    }
    if
      not (shell_pref2 == "zsh" and vim.fn.executable("/usr/bin/zsh") == 1)
      and not (shell_pref2 == "sh" and vim.fn.executable("/bin/sh") == 1)
      and not (shell_pref2 == "fish" and vim.fn.executable("fish") == 1)
    then
      vim.list_extend(cmd, { "-u", "ZDOTDIR", "-u", "ZSH_AUTOSUGGEST_STRATEGY" })
    end
    vim.list_extend(cmd, {
      "TERM=xterm-256color",
      "COLORTERM=truecolor",
      "GIT_CONFIG_COUNT=1",
      "GIT_CONFIG_KEY_0=color.ui",
      "GIT_CONFIG_VALUE_0=always",
      "GIT_PAGER=less -FRX",
      "PAGER=less -FRX",
      "HYDE_ACTIVATED=1",
    })
    if shell_pref2 == "zsh" and vim.fn.executable("/usr/bin/zsh") == 1 then
      vim.list_extend(cmd, { "SHELL=/usr/bin/zsh", "/usr/bin/zsh", "-i" })
    elseif shell_pref2 == "sh" and vim.fn.executable("/bin/sh") == 1 then
      vim.list_extend(cmd, { "SHELL=/bin/sh", "/bin/sh", "-i" })
    elseif shell_pref2 == "fish" and vim.fn.executable("fish") == 1 then
      local fish_bin = vim.fn.exepath("fish")
      vim.list_extend(cmd, { "SHELL=" .. fish_bin, fish_bin, "-i" })
    else
      vim.list_extend(cmd, {
        "SHELL=/bin/bash",
        "HISTFILE=" .. bash_hist,
        "/bin/bash",
        "--rcfile",
        rc_file,
        "-i",
      })
    end
  end
  if _G.apply_terminal_ansi_colors then
    pcall(_G.apply_terminal_ansi_colors)
  end
  local term_cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  if term_cwd and term_cwd ~= "" and vim.fn.isdirectory(term_cwd) == 1 then
    term_opts.cwd = term_cwd
  end
  if next(term_opts) ~= nil then
    vim.fn.termopen(cmd, term_opts)
  else
    vim.fn.termopen(cmd)
  end
  vim.b[new_buf].is_picker = nil
  vim.bo[new_buf].modified = false
  pcall(vim.cmd, "startinsert")

  vim.wo[term_win].number = false
  vim.wo[term_win].relativenumber = false
  vim.wo[term_win].signcolumn = "no"
  vim.wo[term_win].statuscolumn = ""
  vim.wo[term_win].spell = false
  vim.wo[term_win].wrap = false
  vim.wo[term_win].linebreak = false
  vim.wo[term_win].showbreak = ""
  vim.wo[term_win].list = false
  vim.wo[term_win].foldenable = false
  vim.wo[term_win].fillchars = "eob: ,stl: ,stlnc: "
  pcall(function() vim.bo[new_buf].syntax = "" end)
  pcall(vim.treesitter.stop, new_buf)
  update_terminal_title()
  sync_statusline_with_terminal()

  -- Mouse selection support: allow click-drag, double-click, and triple-click to select text in Visual/Select mode.
  -- Only return to Terminal mode on a plain single click (when no selection was created).
  vim.keymap.set({ "n", "v", "s", "x" }, "<LeftMouse>", function()
    M._minimal_term_selecting = true
    M._minimal_term_dragging = false
    return "<LeftMouse>"
  end, { buffer = new_buf, expr = true, silent = true, desc = "Position or Anchor Selection in Terminal" })

  vim.keymap.set({ "n", "v", "s", "x" }, "<LeftDrag>", function()
    M._minimal_term_selecting = true
    M._minimal_term_dragging = true
    return "<LeftDrag>"
  end, { buffer = new_buf, expr = true, silent = true, desc = "Drag Select Text in Terminal" })

  vim.keymap.set({ "v", "s", "x" }, "<LeftRelease>", function()
    M._minimal_term_selecting = false
    M._minimal_term_dragging = false
    return "<LeftRelease>"
  end, { buffer = new_buf, expr = true, silent = true, desc = "Keep Terminal Selection Active" })

  vim.keymap.set("n", "<LeftRelease>", function()
    local was_drag = M._minimal_term_dragging
    M._minimal_term_selecting = false
    M._minimal_term_dragging = false
    if not was_drag then
      vim.schedule(function()
        if
          vim.api.nvim_buf_is_valid(new_buf)
          and vim.api.nvim_get_current_buf() == new_buf
          and vim.fn.mode() == "n"
        then
          pcall(vim.cmd, "startinsert")
        end
      end)
    end
    return "<LeftRelease>"
  end, { buffer = new_buf, expr = true, silent = true, desc = "Focus Terminal on Plain Click" })

  -- Terminal Copy / Paste: Ctrl+Shift+C (copy selection) and Ctrl+Shift+V (paste)
  for _, copy_lhs in ipairs({ "<C-S-c>", "<C-S-C>" }) do
    vim.keymap.set({ "s", "x", "v" }, copy_lhs, function()
      local m = vim.fn.mode()
      if m == "s" or m == "S" or m == "\19" then
        vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-g>", true, false, true), "nx", false)
      end
      pcall(vim.cmd, 'normal! "+y')
      pcall(vim.cmd, "startinsert")
    end, { buffer = new_buf, nowait = true, silent = true, desc = "Copy Terminal Selection" })
  end
  for _, paste_lhs in ipairs({ "<C-S-v>", "<C-S-V>" }) do
    vim.keymap.set(
      "t",
      paste_lhs,
      '<C-\\><C-n>"+pi',
      { buffer = new_buf, nowait = true, silent = true, desc = "Paste into Terminal" }
    )
  end

  -- Safety: Any key typed in Normal mode in terminal immediately enters Terminal mode and sends key (never modifiable is off error)
  for c = 32, 126 do
    local ch = string.char(c)
    vim.keymap.set("n", ch, function()
      pcall(vim.cmd, "startinsert")
      local chan = vim.bo[new_buf].channel
      if chan and chan > 0 then
        pcall(vim.api.nvim_chan_send, chan, ch)
      end
    end, { buffer = new_buf, nowait = true, silent = true })
  end
  for _, k in ipairs({ "<CR>", "<BS>", "<Tab>", "<Esc>", "<Space>" }) do
    vim.keymap.set("n", k, function()
      pcall(vim.cmd, "startinsert")
      local seq = (k == "<CR>" and "\r")
        or (k == "<BS>" and "\x7f")
        or (k == "<Tab>" and "\t")
        or (k == "<Esc>" and "\x1b")
        or " "
      local chan = vim.bo[new_buf].channel
      if chan and chan > 0 then
        pcall(vim.api.nvim_chan_send, chan, seq)
      end
    end, { buffer = new_buf, nowait = true, silent = true })
  end

  -- Pane resize keys in terminal buffer
  vim.keymap.set("t", "<M-Left>", M.handle_alt_left, { buffer = new_buf, silent = true })
  vim.keymap.set("t", "<A-Left>", M.handle_alt_left, { buffer = new_buf, silent = true })
  vim.keymap.set("t", "<M-Right>", M.handle_alt_right, { buffer = new_buf, silent = true })
  vim.keymap.set("t", "<A-Right>", M.handle_alt_right, { buffer = new_buf, silent = true })
  vim.keymap.set("t", "<M-Up>", M.handle_alt_up, { buffer = new_buf, silent = true })
  vim.keymap.set("t", "<A-Up>", M.handle_alt_up, { buffer = new_buf, silent = true })
  vim.keymap.set("t", "<M-Down>", M.handle_alt_down, { buffer = new_buf, silent = true })
  vim.keymap.set("t", "<A-Down>", M.handle_alt_down, { buffer = new_buf, silent = true })

  -- Smart word navigation and word deletion inside integrated Bash terminal
  local function send_term(seq)
    local chan = vim.bo[new_buf].channel
    if chan and chan > 0 then
      pcall(vim.api.nvim_chan_send, chan, seq)
    end
  end
  vim.keymap.set("t", "<C-Left>", function()
    send_term("\x1b[1;5D")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<C-Right>", function()
    send_term("\x1b[1;5C")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<C-BS>", function()
    send_term("\x1b\x7f")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<C-BackSpace>", function()
    send_term("\x1b\x7f")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<M-BS>", function()
    send_term("\x1b\x7f")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<M-BackSpace>", function()
    send_term("\x1b\x7f")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<C-Del>", function()
    send_term("\x1bd")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<C-Delete>", function()
    send_term("\x1bd")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<M-Del>", function()
    send_term("\x1bd")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<M-Delete>", function()
    send_term("\x1bd")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<C-Home>", function()
    send_term("\x01")
  end, { buffer = new_buf, nowait = true, silent = true })
  vim.keymap.set("t", "<C-End>", function()
    send_term("\x05")
  end, { buffer = new_buf, nowait = true, silent = true })

  local inst_idx = #M.term_instances + 1
  local term_name = "Terminal"
  do
    -- Reuse shell_pref already read from font_config.json above (was a 2nd read+decode).
    local pref = shell_pref or "auto"
    if pref == "auto" then
      if vim.fn.has("win32") == 1 then
        if vim.fn.executable("pwsh.exe") == 1 then
          pref = "pwsh"
        elseif vim.fn.executable("powershell.exe") == 1 then
          pref = "powershell"
        else
          pref = "cmd"
        end
      else
        local def2 = vim.env.SHELL or ""
        local base2 = def2:match("([^/]+)$") or ""
        if base2 == "zsh" or base2 == "fish" or base2 == "sh" or base2 == "bash" then
          pref = base2
        else
          pref = "bash"
        end
      end
    end
    local name_map = {
      bash = "Bash",
      zsh = "Zsh",
      sh = "Sh",
      fish = "Fish",
      pwsh = "PowerShell",
      powershell = "PowerShell",
      cmd = "Command Prompt",
      auto = "Terminal",
    }
    term_name = name_map[pref] or pref
  end
  table.insert(M.term_instances, { buf = new_buf, name = term_name })
  M.active_term_idx = inst_idx

  safe_autocmd("TermClose", {
    buffer = new_buf,
    callback = function()
      vim.schedule(function()
        pcall(vim.cmd, "silent! bdelete! " .. new_buf)
        clean_terminal_instances()
        if #M.term_instances == 0 then
          local ed = find_editor_win()
          if ed and vim.api.nvim_win_is_valid(ed) then
            vim.api.nvim_set_current_win(ed)
          end
          if is_valid_win(term_win) then
            pcall(vim.api.nvim_win_close, term_win, true)
            term_win = nil
          end
          M.active_term_idx = 1
          if ed and vim.api.nvim_win_is_valid(ed) then
            pcall(vim.cmd, "startinsert")
          end
        else
          if is_valid_win(term_win) then
            local active = M.term_instances[M.active_term_idx]
            if active and is_valid_buf(active.buf) then
              vim.api.nvim_win_set_buf(term_win, active.buf)
            end
            update_terminal_title()
          end
        end
      end)
    end,
  })

  update_terminal_title()
  pcall(vim.cmd, "startinsert")
end

-- Strictly disable spell/syntax/eob tildes in all terminal windows and instances, and ensure terminal mode
safe_autocmd({ "TermOpen", "TermEnter", "BufEnter" }, {
  callback = function(args)
    if args.buf and vim.api.nvim_buf_is_valid(args.buf) and vim.bo[args.buf].buftype == "terminal" then
      if args.event == "TermOpen" and _G.apply_terminal_ansi_colors then
        pcall(_G.apply_terminal_ansi_colors)
      end
      if ui_state.restore_sidebar_cursor then
        ui_state.restore_sidebar_cursor()
      end
      pcall(function() vim.bo[args.buf].syntax = "" end)
      pcall(vim.treesitter.stop, args.buf)
      for _, w in ipairs(vim.fn.win_findbuf(args.buf)) do
        if vim.api.nvim_win_is_valid(w) then
          pcall(function()
            vim.wo[w].spell = false
            vim.wo[w].list = false
            vim.wo[w].wrap = false
            vim.wo[w].linebreak = false
            vim.wo[w].showbreak = ""
            vim.wo[w].number = false
            vim.wo[w].relativenumber = false
            vim.wo[w].signcolumn = "no"
            vim.wo[w].statuscolumn = ""
            vim.wo[w].foldenable = false
            vim.wo[w].fillchars = "eob: ,stl: ,stlnc: "
          end)
        end
      end
      if vim.fn.mode() == "n" and not M._minimal_term_selecting then
        vim.schedule(function()
          local cur_win = vim.api.nvim_get_current_win()
          if vim.api.nvim_win_is_valid(cur_win) then
            local b = vim.api.nvim_win_get_buf(cur_win)
            if vim.bo[b].buftype == "terminal" and vim.fn.mode() == "n" and not M._minimal_term_selecting then
              pcall(vim.cmd, "startinsert")
            end
          end
        end)
      end
    end
  end,
})

M.term_next = function()
  if vim.g.minimal_mc_active then
    local k = require("minimal_keys")
    if k.handle_escape then
      pcall(k.handle_escape)
    end
  end
  clean_terminal_instances()
  if #M.term_instances <= 1 then
    return
  end
  M.active_term_idx = (M.active_term_idx % #M.term_instances) + 1
  local inst = M.term_instances[M.active_term_idx]
  if inst and is_valid_buf(inst.buf) and is_valid_win(term_win) then
    vim.api.nvim_win_set_buf(term_win, inst.buf)
    update_terminal_title()
    pcall(vim.cmd, "startinsert")
  end
end

M.term_prev = function()
  if vim.g.minimal_mc_active then
    local k = require("minimal_keys")
    if k.handle_escape then
      pcall(k.handle_escape)
    end
  end
  clean_terminal_instances()
  if #M.term_instances <= 1 then
    return
  end
  M.active_term_idx = M.active_term_idx - 1
  if M.active_term_idx < 1 then
    M.active_term_idx = #M.term_instances
  end
  local inst = M.term_instances[M.active_term_idx]
  if inst and is_valid_buf(inst.buf) and is_valid_win(term_win) then
    vim.api.nvim_win_set_buf(term_win, inst.buf)
    update_terminal_title()
    pcall(vim.cmd, "startinsert")
  end
end

local _term_resize_timer = (vim.uv or vim.loop).new_timer()
local _term_resize_cb = vim.schedule_wrap(function()
  if vim.g._minimal_reloading or vim.g._minimal_reload_animating then
    return
  end
  -- Reload/boot: skip until the app has painted. vlm_ready_time is set at
  -- boot; heights read before that are layout noise, not user intent.
  local ready_at = tonumber(vim.g.vlm_ready_time) or 0
  if ready_at > 0 and (vim.uv.now() - ready_at) < 1200 then
    return
  end
  if is_valid_win(term_win) then
    local h = vim.api.nvim_win_get_height(term_win)
    if h and h > 2 and h ~= term_height then
      persist_terminal_height(h)
    end
  end
end)
safe_autocmd("WinResized", {
  callback = function()
    if vim.g._minimal_reloading or vim.g._minimal_reload_animating then
      return
    end
    if is_valid_win(term_win) and _term_resize_timer then
      pcall(_term_resize_timer.stop, _term_resize_timer)
      pcall(_term_resize_timer.start, _term_resize_timer, 400, 0, _term_resize_cb)
    end
  end,
})

safe_autocmd("WinClosed", {
  callback = function()
    vim.schedule(sync_statusline_with_terminal)
  end,
})

safe_autocmd("VimLeavePre", {
  callback = function()
    if is_valid_win(term_win) then
      local h = vim.api.nvim_win_get_height(term_win)
      if h and h > 2 then
        persist_terminal_height(h)
      end
    end
  end,
})

M.close_terminal_drawer = function()
  clean_terminal_instances()
  if is_valid_win(term_win) then
    local h = vim.api.nvim_win_get_height(term_win)
    if h and h > 2 then
      persist_terminal_height(h)
    end
    local closed_win = term_win
    term_win = nil
    sync_statusline_with_terminal()
    local ed = find_editor_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
    if vim.api.nvim_win_is_valid(closed_win) then
      pcall(vim.api.nvim_win_hide, closed_win)
    end
  end
end

M.toggle_terminal = function()
  local _prefs = prefs.prefs or prefs.defaults or {}
  if _prefs.showTerminalBar == false then
    vim.notify("Terminal is off in Settings", vim.log.levels.WARN)
    return
  end
  if core_utils.ensure_valid_cwd then
    local ok_cwd, missing_dir, fallback_dir = core_utils.ensure_valid_cwd()
    if not ok_cwd and missing_dir and missing_dir ~= "" then
      vim.notify(
        "Workspace folder removed — opening terminal in " .. vim.fn.fnamemodify(fallback_dir, ":~"),
        vim.log.levels.INFO
      )
    end
  end
  if vim.g.minimal_mc_active then
    local k = require("minimal_keys")
    if k.handle_escape then
      pcall(k.handle_escape)
    end
  end
  M.autosave_all_modified()
  clean_terminal_instances()
  if is_valid_win(term_win) then
    local h = vim.api.nvim_win_get_height(term_win)
    if h and h > 2 then
      persist_terminal_height(h)
    end

    local cur_win = vim.api.nvim_get_current_win()
    if cur_win == term_win then
      local closed_win = term_win
      term_win = nil
      sync_statusline_with_terminal()
      local ed = find_editor_win()
      if ed and vim.api.nvim_win_is_valid(ed) then
        vim.api.nvim_set_current_win(ed)
        pcall(function() require("minimal_keys").cursor_landing_flare() end)
      end
      if vim.api.nvim_win_is_valid(closed_win) then
        pcall(vim.api.nvim_win_hide, closed_win)
      end
      -- Only re-enter insert when the focused buffer is actually editable;
      -- startinsert on NvimTree/homescreen raises E21 (main parity). Merged
      -- with upstream b550b04's modifiable/readonly guard on the editor buf.
      do
        local cb_now = vim.api.nvim_get_current_buf()
        if
          cb_now
          and vim.api.nvim_buf_is_valid(cb_now)
          and vim.bo[cb_now].buftype == ""
          and vim.bo[cb_now].modifiable
          and not vim.bo[cb_now].readonly
          and vim.bo[cb_now].filetype ~= "NvimTree"
          and vim.bo[cb_now].filetype ~= "minimal_home"
          and not vim.b[cb_now].is_homescreen
        then
          pcall(vim.cmd, "startinsert")
        end
      end
      vim.schedule(function()
        if _G.enforce_buffer_mode then
          pcall(_G.enforce_buffer_mode)
        end
      end)
    else
      vim.api.nvim_set_current_win(term_win)
      pcall(vim.cmd, "startinsert")
    end
    return
  end

  if #M.term_instances == 0 then
    M.new_terminal()
  else
    local inst = M.term_instances[M.active_term_idx] or M.term_instances[1]
    if not inst or not is_valid_buf(inst.buf) then
      M.new_terminal()
      return
    end

    local ed = find_editor_win()
    if ed then
      vim.api.nvim_set_current_win(ed)
    end

    local target_h = _apply_height()
    vim.cmd("botright " .. target_h .. "split")
    term_win = vim.api.nvim_get_current_win()
    tag_term_win()
    vim.api.nvim_win_set_buf(term_win, inst.buf)
    sync_statusline_with_terminal()
    if is_valid_win(term_win) and vim.api.nvim_win_get_height(term_win) ~= target_h then
      pcall(vim.api.nvim_win_set_height, term_win, target_h)
    end
    vim.wo[term_win].winfixheight = true
    vim.wo[term_win].number = false
    vim.wo[term_win].relativenumber = false
    vim.wo[term_win].signcolumn = "no"
    vim.wo[term_win].statuscolumn = ""
    vim.wo[term_win].spell = false
    vim.wo[term_win].wrap = false
    vim.wo[term_win].linebreak = false
    vim.wo[term_win].showbreak = ""
    vim.wo[term_win].list = false
    vim.wo[term_win].foldenable = false
    vim.wo[term_win].fillchars = "eob: ,stl: ,stlnc: "
    update_terminal_title()
    sync_statusline_with_terminal()
    pcall(vim.cmd, "startinsert")
  end
end

M.open_file_from_terminal = function(file_path)
  if not file_path or file_path == "" then
    return "ERR"
  end
  if core_utils.resolve_input_path then
    file_path = core_utils.resolve_input_path(file_path)
  end
  if not file_path or file_path == "" then
    return "ERR"
  end
  M.autosave_all_modified()
  vim.schedule(function()
    -- If target is a directory, switch full workspace cleanly
    if vim.fn.isdirectory(file_path) == 1 then
      local _pickers = require("minimal_pickers")
      if _pickers.open_workspace_folder then
        _pickers.open_workspace_folder(file_path)
      else
        pcall(vim.cmd.cd, file_path)
      end
      return
    end

    local ed = find_editor_win()
    if not ed or not is_valid_win(ed) then
      if is_valid_win(term_win) then
        vim.api.nvim_set_current_win(term_win)
        vim.cmd("aboveleft split")
      else
        vim.cmd("enew")
      end
      ed = vim.api.nvim_get_current_win()
    end

    -- If parent directories do not exist yet, create them automatically so compilers/builds/watchers find them
    local parent_dir = vim.fs.dirname(file_path)
    if parent_dir and parent_dir ~= "" and vim.fn.isdirectory(parent_dir) == 0 then
      pcall(vim.fn.mkdir, parent_dir, "p")
    end

    if ed and is_valid_win(ed) then
      vim.api.nvim_win_call(ed, function()
        local ok_edit = pcall(vim.cmd.edit, vim.fn.fnameescape(file_path))
        if not ok_edit then
          vim.cmd("enew")
          pcall(vim.cmd.edit, vim.fn.fnameescape(file_path))
        end
        local cur_buf = vim.api.nvim_get_current_buf()
        if (vim.uv or vim.loop).fs_stat(file_path) then
          vim.b[cur_buf].was_on_disk = true
        end
      end)
    end

    if package.loaded["nvim-tree"] then
      local ok_t, t_api = pcall(require, "nvim-tree.api")
      if ok_t and t_api.tree and pcall(t_api.tree.is_visible) and t_api.tree.is_visible() then
        pcall(t_api.tree.find_file, file_path)
      end
    end

    -- Keep terminal drawer focused in terminal mode so user can continue running commands without pause or stuck cursor
    if is_valid_win(term_win) then
      vim.api.nvim_set_current_win(term_win)
      pcall(vim.cmd, "startinsert")
    end
  end)
  return "OK"
end

M.focus_editor_from_terminal = function()
  vim.schedule(function()
    if vim.fn.mode() == "t" then
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-\\><C-n>", true, false, true), "nx", false)
    end
    local ed = find_editor_win()
    if ed and is_valid_win(ed) then
      vim.api.nvim_set_current_win(ed)
      pcall(function() require("minimal_keys").cursor_landing_flare() end)
      local eb = vim.api.nvim_win_get_buf(ed)
      if is_editable_buffer(eb) then
        pcall(vim.cmd, "startinsert")
      end
    end
  end)
  return "OK"
end

M.toggle = M.toggle_terminal

-- Export to _G for Vim click handlers (v:lua._G.xxx)
_G.click_select_terminal = M.click_select_terminal
_G.click_close_terminal = M.click_close_terminal
_G.terminal_winbar = M.terminal_winbar

_G.get_term_win = M.get_term_win

return M
