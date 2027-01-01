-- =============================================================================
-- MINIMAL POLISH MODULE
--   1. Active Scope Glow      (subtle theme-matched tint on enclosing header line)
--   2. Right-Edge Scrollbar   (borderless 1-col thumb + diagnostic/search ticks)
--   3. Save Pulse             (subtle statusline filename pulse on save)
-- All highlights derive dynamically from the active theme's Normal.bg & accent.
-- Zero hardcoded dark backgrounds, zero italics, zero text shifting.
-- =============================================================================
local M = {}

local _scope_ns = vim.api.nvim_create_namespace("MinimalScopeHeaderGlow")
local _scroll_ns = vim.api.nvim_create_namespace("MinimalEdgeScrollbar")

local _scope_buf = nil
local _scroll_win = nil
local _scroll_buf = nil
local _scroll_owner_win = nil
local _scroll_timer = nil

local _save_pulse_active = false
local _save_pulse_timer = nil

local function _blend_hex(bg_int, fg_int, alpha)
  local br = math.floor(bg_int / 65536) % 256
  local bg = math.floor(bg_int / 256) % 256
  local bb = bg_int % 256
  local fr = math.floor(fg_int / 65536) % 256
  local fg = math.floor(fg_int / 256) % 256
  local fb = fg_int % 256
  local r = math.floor(br + (fr - br) * alpha + 0.5)
  local g = math.floor(bg + (fg - bg) * alpha + 0.5)
  local b = math.floor(bb + (fb - bb) * alpha + 0.5)
  return string.format("#%02x%02x%02x", r, g, b)
end

local function _theme_colors()
  local is_light = (vim.o.background == "light")
  local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
  local bg = norm.bg or (is_light and 0xf6f4ef or 0x16181d)
  local fg = norm.fg or (is_light and 0x24292e or 0xc8ccd4)
  local accent = nil
  for _, name in ipairs({ "Title", "MoreMsg", "Function", "Keyword", "Special" }) do
    local h = vim.api.nvim_get_hl(0, { name = name, link = false })
    if h and h.fg and h.fg ~= bg then
      accent = h.fg
      break
    end
  end
  accent = accent or fg
  local ok_hl = vim.api.nvim_get_hl(0, { name = "DiagnosticOk", link = false }) or {}
  local ok_fg = ok_hl.fg or accent
  local err_hl = vim.api.nvim_get_hl(0, { name = "DiagnosticError", link = false }) or {}
  local warn_hl = vim.api.nvim_get_hl(0, { name = "DiagnosticWarn", link = false }) or {}
  return {
    is_light = is_light,
    bg = bg,
    fg = fg,
    accent = accent,
    ok = ok_fg,
    err = err_hl.fg or 0xe06c75,
    warn = warn_hl.fg or 0xe5c07b,
  }
end

local function _is_editor_win(win)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return false
  end
  local cfg = vim.api.nvim_win_get_config(win)
  if cfg and (cfg.relative or "") ~= "" then
    return false
  end
  local buf = vim.api.nvim_win_get_buf(win)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return false
  end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  if
    bt ~= ""
    or ft == "NvimTree"
    or ft == "minimal_home"
    or ft == "color-picker"
    or vim.b[buf].is_homescreen
    or vim.b[buf].is_picker
    or vim.b[buf].is_renaming
  then
    return false
  end
  return true, buf
end

local function _prefs()
  return _G.minimal_prefs or {}
end

function M.refresh_highlights()
  local c = _theme_colors()
  local bg_hex = string.format("#%06x", c.bg)
  pcall(vim.api.nvim_set_hl, 0, "MinimalScopeHeaderGlow", {
    bg = _blend_hex(c.bg, c.accent, c.is_light and 0.06 or 0.08),
  })
  pcall(vim.api.nvim_set_hl, 0, "MinimalScrollBg", {
    bg = bg_hex,
    fg = bg_hex,
  })
  pcall(vim.api.nvim_set_hl, 0, "MinimalScrollThumb", {
    bg = bg_hex,
    fg = _blend_hex(c.bg, c.fg, c.is_light and 0.26 or 0.28),
  })
  pcall(vim.api.nvim_set_hl, 0, "MinimalScrollError", {
    bg = bg_hex,
    fg = string.format("#%06x", c.err),
  })
  pcall(vim.api.nvim_set_hl, 0, "MinimalScrollWarn", {
    bg = bg_hex,
    fg = string.format("#%06x", c.warn),
  })
  pcall(vim.api.nvim_set_hl, 0, "MinimalScrollSearch", {
    bg = bg_hex,
    fg = string.format("#%06x", c.accent),
  })
  pcall(vim.api.nvim_set_hl, 0, "MinimalSavePulse", {
    fg = string.format("#%06x", c.ok),
    bold = true,
  })
end

-- =============================================================================
-- 1. Active Scope Glow
-- =============================================================================
local _scope_node_types = {
  function_declaration = true,
  function_definition = true,
  function_item = true,
  method_declaration = true,
  method_definition = true,
  class_declaration = true,
  class_definition = true,
  interface_declaration = true,
  struct_item = true,
  impl_item = true,
  arrow_function = true,
  func_literal = true,
  function_statement = true,
  local_function = true,
}

local function _find_scope_header_row0(buf, row0)
  local ok_ts, node = pcall(vim.treesitter.get_node, { bufnr = buf, pos = { row0, 0 } })
  if ok_ts and node then
    local cur = node
    local depth = 0
    while cur and depth < 14 do
      depth = depth + 1
      local t = cur:type()
      if _scope_node_types[t] then
        local sr = cur:start()
        if sr ~= nil and sr < row0 then
          return sr
        end
      end
      cur = cur:parent()
    end
    return nil
  end
  local line = vim.api.nvim_buf_get_lines(buf, row0, row0 + 1, false)[1] or ""
  if line:match("^%s*$") then
    return nil
  end
  local cur_ind = #(line:match("^(%s*)") or "")
  if cur_ind == 0 then
    return nil
  end
  local lo = math.max(0, row0 - 80)
  for r = row0 - 1, lo, -1 do
    local ln = vim.api.nvim_buf_get_lines(buf, r, r + 1, false)[1] or ""
    if not ln:match("^%s*$") then
      local ind = #(ln:match("^(%s*)") or "")
      if ind < cur_ind and (
        ln:match("function%s")
        or ln:match("^%s*def%s")
        or ln:match("^%s*class%s")
        or ln:match("^%s*func%s")
        or ln:match("^%s*fn%s")
        or ln:match("^%s*export%s")
      ) then
        return r
      end
    end
  end
  return nil
end

function M.clear_scope_glow()
  if _scope_buf and vim.api.nvim_buf_is_valid(_scope_buf) then
    pcall(vim.api.nvim_buf_clear_namespace, _scope_buf, _scope_ns, 0, -1)
  end
  _scope_buf = nil
end

function M.update_scope_glow()
  if _prefs().activeScopeGlow == false or _G.active_menu_close_fn ~= nil then
    M.clear_scope_glow()
    return
  end
  local win = vim.api.nvim_get_current_win()
  local ok, buf = _is_editor_win(win)
  if not ok then
    M.clear_scope_glow()
    return
  end
  if vim.b[buf].minimal_large_file then
    M.clear_scope_glow()
    return
  end
  local row0 = vim.api.nvim_win_get_cursor(win)[1] - 1
  local header = _find_scope_header_row0(buf, row0)
  if _scope_buf and _scope_buf ~= buf and vim.api.nvim_buf_is_valid(_scope_buf) then
    pcall(vim.api.nvim_buf_clear_namespace, _scope_buf, _scope_ns, 0, -1)
  end
  pcall(vim.api.nvim_buf_clear_namespace, buf, _scope_ns, 0, -1)
  _scope_buf = buf
  if header ~= nil and header >= 0 and header < row0 then
    pcall(vim.api.nvim_buf_set_extmark, buf, _scope_ns, header, 0, {
      line_hl_group = "MinimalScopeHeaderGlow",
      priority = 40,
    })
  end
end

-- =============================================================================
-- 2. Refined Right-Edge Scrollbar / Diagnostic & Search Ticks
-- =============================================================================
function M.close_scrollbar()
  if _scroll_win and vim.api.nvim_win_is_valid(_scroll_win) then
    pcall(vim.api.nvim_win_close, _scroll_win, true)
  end
  _scroll_win = nil
  _scroll_owner_win = nil
end

local function _ensure_scroll_buf()
  if _scroll_buf and vim.api.nvim_buf_is_valid(_scroll_buf) then
    return _scroll_buf
  end
  local b = vim.api.nvim_create_buf(false, true)
  vim.bo[b].buftype = "nofile"
  vim.bo[b].bufhidden = "hide"
  vim.bo[b].swapfile = false
  vim.bo[b].undolevels = -1
  vim.bo[b].modifiable = false
  vim.b[b].is_minimal_scrollbar = true
  _scroll_buf = b
  return b
end

function M.update_scrollbar()
  if _prefs().edgeScrollbar == false or _G.minimal_is_quitting or _G.active_menu_close_fn ~= nil then
    M.close_scrollbar()
    return
  end
  local uis = vim.api.nvim_list_uis()
  if not uis or #uis == 0 then
    M.close_scrollbar()
    return
  end
  local win = vim.api.nvim_get_current_win()
  local ok, buf = _is_editor_win(win)
  if not ok then
    M.close_scrollbar()
    return
  end
  local win_w = vim.api.nvim_win_get_width(win)
  local win_h = vim.api.nvim_win_get_height(win)
  if win_w < 28 or win_h < 6 then
    M.close_scrollbar()
    return
  end
  local total = math.max(1, vim.api.nvim_buf_line_count(buf))
  local diags = vim.diagnostic.get(buf)
  local has_search = (vim.v.hlsearch == 1) and ((vim.fn.getreg("/") or "") ~= "")
  if total <= win_h and #diags == 0 and not has_search then
    M.close_scrollbar()
    return
  end

  local row_map = {}
  local function set_mark(lnum1, kind)
    local slot = math.floor(((math.max(1, lnum1) - 1) / math.max(1, total)) * win_h) + 1
    if slot < 1 then slot = 1 end
    if slot > win_h then slot = win_h end
    local prio = (kind == "err" and 3) or (kind == "warn" and 2) or 1
    local cur = row_map[slot]
    if not cur or prio > cur.prio then
      row_map[slot] = { kind = kind, prio = prio }
    end
  end

  for _, d in ipairs(diags) do
    local s = d.severity or 4
    if s == vim.diagnostic.severity.ERROR then
      set_mark((d.lnum or 0) + 1, "err")
    elseif s == vim.diagnostic.severity.WARN then
      set_mark((d.lnum or 0) + 1, "warn")
    end
  end

  if has_search and total <= 4000 then
    local pat = vim.fn.getreg("/")
    local ok_l, lines = pcall(vim.api.nvim_buf_get_lines, buf, 0, -1, false)
    if ok_l and lines then
      local hits = 0
      for i = 1, #lines do
        local ok_m, idx = pcall(vim.fn.match, lines[i], pat)
        if ok_m and idx and idx >= 0 then
          set_mark(i, "search")
          hits = hits + 1
          if hits >= 80 then break end
        end
      end
    end
  end

  local top = vim.fn.line("w0", win)
  local bot = vim.fn.line("w$", win)
  local thumb_start = math.floor(((math.max(1, top) - 1) / total) * win_h) + 1
  local thumb_end = math.ceil((math.max(top, bot) / total) * win_h)
  if thumb_start < 1 then thumb_start = 1 end
  if thumb_end > win_h then thumb_end = win_h end
  if thumb_end < thumb_start then thumb_end = thumb_start end

  local out_lines = {}
  local hls = {}
  for r = 1, win_h do
    local mk = row_map[r]
    local in_thumb = (total > win_h and r >= thumb_start and r <= thumb_end)
    if mk then
      if mk.kind == "err" then
        out_lines[r] = "▪"
        hls[r] = "MinimalScrollError"
      elseif mk.kind == "warn" then
        out_lines[r] = "▪"
        hls[r] = "MinimalScrollWarn"
      else
        out_lines[r] = "·"
        hls[r] = "MinimalScrollSearch"
      end
    elseif in_thumb then
      out_lines[r] = "▐"
      hls[r] = "MinimalScrollThumb"
    else
      out_lines[r] = " "
      hls[r] = "MinimalScrollBg"
    end
  end

  local sb = _ensure_scroll_buf()
  vim.bo[sb].modifiable = true
  pcall(vim.api.nvim_buf_set_lines, sb, 0, -1, false, out_lines)
  vim.bo[sb].modifiable = false
  vim.api.nvim_buf_clear_namespace(sb, _scroll_ns, 0, -1)
  for r = 1, win_h do
    pcall(vim.api.nvim_buf_add_highlight, sb, _scroll_ns, hls[r], r - 1, 0, -1)
  end

  local cfg = {
    relative = "win",
    win = win,
    row = 0,
    col = math.max(0, win_w - 1),
    width = 1,
    height = win_h,
    style = "minimal",
    border = "none",
    focusable = false,
    zindex = 20,
    _no_open_anim = true,
  }
  if _scroll_win and vim.api.nvim_win_is_valid(_scroll_win) and _scroll_owner_win == win then
    pcall(vim.api.nvim_win_set_config, _scroll_win, cfg)
  else
    M.close_scrollbar()
    local ok_w, nw = pcall(vim.api.nvim_open_win, sb, false, cfg)
    if ok_w and nw and vim.api.nvim_win_is_valid(nw) then
      _scroll_win = nw
      _scroll_owner_win = win
      pcall(function()
        vim.wo[nw].winhighlight = "Normal:MinimalScrollBg"
        vim.wo[nw].winblend = 0
      end)
    end
  end
end

local function _schedule_scrollbar()
  if _scroll_timer then
    return
  end
  _scroll_timer = vim.defer_fn(function()
    _scroll_timer = nil
    pcall(M.update_scrollbar)
  end, 40)
end

-- =============================================================================
-- 3. Save Pulse (Statusline Highlight Hook)
-- =============================================================================
function M.is_save_pulse_active()
  return _save_pulse_active
end

function M.trigger_save_pulse()
  if _prefs().savePulse == false then
    _save_pulse_active = false
    return
  end
  _save_pulse_active = true
  pcall(vim.cmd, "redrawstatus")
  if _save_pulse_timer then
    pcall(function() _save_pulse_timer:stop(); _save_pulse_timer:close() end)
    _save_pulse_timer = nil
  end
  _save_pulse_timer = vim.defer_fn(function()
    _save_pulse_timer = nil
    _save_pulse_active = false
    pcall(vim.cmd, "redrawstatus")
  end, 380)
end

_G.minimal_trigger_save_pulse = M.trigger_save_pulse
_G.minimal_save_pulse_active = M.is_save_pulse_active
_G.minimal_polish = M

-- =============================================================================
-- Init (safe to call multiple times)
-- =============================================================================
function M.init()
  if M._initialized then
    M.refresh_highlights()
    return
  end
  M._initialized = true
  M.refresh_highlights()

  local grp = vim.api.nvim_create_augroup("MinimalPolish", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = grp,
    callback = function()
      vim.schedule(function()
        M.refresh_highlights()
        M.update_scope_glow()
        _schedule_scrollbar()
      end)
    end,
  })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufEnter", "WinEnter" }, {
    group = grp,
    callback = function()
      M.update_scope_glow()
      _schedule_scrollbar()
    end,
  })
  vim.api.nvim_create_autocmd({ "WinScrolled", "DiagnosticChanged", "TextChanged", "TextChangedI", "VimResized" }, {
    group = grp,
    callback = function()
      _schedule_scrollbar()
    end,
  })
  vim.api.nvim_create_autocmd("WinLeave", {
    group = grp,
    callback = function()
      M.clear_scope_glow()
    end,
  })
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = grp,
    callback = function()
      M.trigger_save_pulse()
    end,
  })
  vim.schedule(function()
    M.update_scope_glow()
    M.update_scrollbar()
  end)
end

return M
