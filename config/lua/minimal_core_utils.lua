-- =============================================================================
-- MINIMAL CORE UTILITIES - Safe Autocmd, Packadd, Editor Window Helpers
-- =============================================================================
local M = {}

-- Safe autocmd wrapper (handles invalid buffers gracefully)
-- Buffer/window lifecycle events are the only ones where a stale
-- args.buf/args.win must abort the callback (the buffer really is dying).
-- For global events (VimEnter/UIEnter/DirChanged/...), args.buf is just
-- whatever buffer was current when the event fired; an earlier handler
-- (e.g. session restore on VimEnter) may have wiped it by the time this
-- handler runs. Aborting then silently eats critical once-only boots
-- (runtime boot -> keys/chrome never load), so substitute the current
-- buffer/window and proceed instead of returning.
local lifecycle_events = {
  BufUnload = true,
  BufDelete = true,
  BufWipeout = true,
  BufWinLeave = true,
  BufLeave = true,
  WinClosed = true,
  WinLeave = true,
  WinUnload = true,
}
M.safe_autocmd = function(events, opts)
  local cb = opts.callback
  opts.callback = function(args)
    if args.buf and not vim.api.nvim_buf_is_valid(args.buf) then
      if lifecycle_events[args.event] then
        return
      end
      args.buf = vim.api.nvim_get_current_buf()
    end
    if args.win and not vim.api.nvim_win_is_valid(args.win) then
      if lifecycle_events[args.event] then
        return
      end
      args.win = vim.api.nvim_get_current_win()
    end
    pcall(cb, args)
  end
  return vim.api.nvim_create_autocmd(events, opts)
end
_G.safe_autocmd = M.safe_autocmd

-- Packadd safe (idempotent plugin loading)
local loaded_opt_plugins = {}
M.packadd_safe = function(name)
  if loaded_opt_plugins[name] then
    return
  end
  local ok = pcall(vim.cmd.packadd, name)
  if ok then
    loaded_opt_plugins[name] = true
  end
  return ok
end
_G.packadd_safe = M.packadd_safe

-- Check if buffer is editable (not a UI buffer)
M.is_editable_buffer = function(buf)
  buf = (buf and buf ~= 0) and buf or vim.api.nvim_get_current_buf()
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return false
  end
  local bt = vim.bo[buf].buftype
  local ft = vim.bo[buf].filetype
  local notes = vim.b[buf].minimal_notes_buf == true
  return (bt == "" or notes)
    and ft ~= "NvimTree"
    and ft ~= "minimal_home"
    and ft ~= "color-picker"
    and not vim.b[buf].is_picker
    and not vim.b[buf].is_homescreen
    and not vim.b[buf].is_renaming
    and vim.bo[buf].modifiable
    and not vim.bo[buf].readonly
end
_G.is_editable_buffer = M.is_editable_buffer

-- Find editor window (non-UI, non-floating)
M.find_editor_win = function()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(w) then
      local cfg = vim.api.nvim_win_get_config(w)
      if cfg.relative == "" then
        local b = vim.api.nvim_win_get_buf(w)
        local bt = vim.bo[b].buftype
        local ft = vim.bo[b].filetype
        local name = vim.api.nvim_buf_get_name(b)
        -- Main parity (core:2351): homescreen IS a valid editor win (files
        -- open into it). Exclude only tree/terminal/drawer.
        if
          ft ~= "NvimTree"
          and bt ~= "terminal"
          and not vim.w[w].minimal_terminal_drawer
          and not name:match("NvimTree")
        then
          return w
        end
      end
    end
  end
  return nil
end
_G.find_editor_win = M.find_editor_win

-- Get listed editor buffers
M.get_listed_editor_bufs = function()
  local out = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buflisted then
      local bt = vim.bo[b].buftype
      local ft = vim.bo[b].filetype
      if bt == "" and ft ~= "NvimTree" and ft ~= "minimal_home" and not vim.b[b].is_homescreen then
        -- The homescreen buffer is named "minimal" and has no file on
        -- disk. Exclude it even if its filetype is not set yet.
        local nm = vim.api.nvim_buf_get_name(b)
        if nm ~= "" and nm ~= "minimal" then
          table.insert(out, b)
        end
      end
    end
  end
  return out
end
_G.get_listed_editor_bufs = M.get_listed_editor_bufs

-- Fresh module lazy loader
local _fresh_mod = nil
M.fresh = function()
  if not _fresh_mod then
    local ok, mod = pcall(require, "minimal_fresh")
    if ok then
      _fresh_mod = mod
    end
  end
  return _fresh_mod
end
_G.fresh = M.fresh

-- Open file finder (delegates to fresh)
M.open_file_finder = function(prefix, opts)
  local f = M.fresh()
  if f and f.open_palette then
    f.open_palette(prefix, opts)
  end
end
_G.open_file_finder = M.open_file_finder

-- Save file as (delegates to fresh)
M.save_file_as = function(bufnr)
  local f = M.fresh()
  if f and f.prompt_save_as then
    f.prompt_save_as(bufnr)
  end
end
_G.save_file_as = M.save_file_as

-- Natural name comparator (serial: 01_main < 02_main < 010_main)
M.minimal_natural_name_less = function(a, b)
  if a == b then
    return false
  end
  local ia, ib = 1, 1
  local la, lb = #a, #b
  while ia <= la and ib <= lb do
    local ba, bb = a:byte(ia), b:byte(ib)
    local da, db = (ba >= 48 and ba <= 57), (bb >= 48 and bb <= 57)
    if da and db then
      local ja, jb = a:find("[^0-9]", ia), b:find("[^0-9]", ib)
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
      ia, ib = ea + 1, eb + 1
    elseif da ~= db then
      local non_digit = da and b:sub(ib, ib):lower() or a:sub(ia, ia):lower()
      local non_digit_before_digits = non_digit < "0"
      return da and not non_digit_before_digits or non_digit_before_digits
    else
      local ja, jb = a:find("[0-9]", ia), b:find("[0-9]", ib)
      local ea = ja and (ja - 1) or la
      local eb = jb and (jb - 1) or lb
      local len = math.min(ea - ia + 1, eb - ib + 1)
      local sa = a:sub(ia, ia + len - 1):lower()
      local sb = b:sub(ib, ib + len - 1):lower()
      if sa ~= sb then
        return sa < sb
      end
      ia, ib = ia + len, ib + len
    end
  end
  if ia <= la or ib <= lb then
    return ia > la
  end
  return a < b
end
_G.minimal_natural_name_less = M.minimal_natural_name_less

-- Tree sort config (folders first, natural serial)
M.minimal_tree_sort = {
  folders_first = true,
  sorter = function(a, b)
    -- nvim-tree may call the user sorter with a nil node during explore
    if not a or not b then
      return false
    end
    if a.type == "directory" and b.type ~= "directory" then
      return true
    end
    if a.type ~= "directory" and b.type == "directory" then
      return false
    end
    return M.minimal_natural_name_less(a.name or "", b.name or "")
  end,
}

_G.minimal_tree_sort = M.minimal_tree_sort

-- Compute the 0-indexed row inside `win` so a 1-line bordered float aligns
-- over the cursor line (main-bundle parity; chrome/keys probe this _G).
M.win_inline_float_row = function(win)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return 0
  end
  local screen_row_0 = vim.api.nvim_win_call(win, function()
    return math.max(0, vim.fn.winline() - 1)
  end)
  local win_h = vim.api.nvim_win_get_height(win)
  return math.min(math.max(0, win_h - 3), math.max(0, screen_row_0 - 1))
end
_G.win_inline_float_row = M.win_inline_float_row

-- Normalize any user/external path (quotes, file:// URIs, ~, relative, C:\, UNC)
M.resolve_input_path = function(raw)
  if not raw or raw == "" then
    return ""
  end
  local p = raw:gsub("^[\"']+", ""):gsub("[\"']+$", "")
  if p:match("^file://") then
    p = p:sub(8)
    p = p:gsub("%%(%x%x)", function(h)
      return string.char(tonumber(h, 16))
    end)
  end
  if p:match("^~") then
    p = vim.fn.expand(p)
  end
  if p:match("^[A-Za-z]:[/\\]") then
    p = p:gsub("\\", "/")
  end
  if p:match("^//") or p:match("^\\\\") then
    p = p:gsub("\\", "/")
  end
  p = p:gsub("[/\\]+", "/")
  return vim.fn.fnamemodify(p, ":p")
end
_G.resolve_input_path = M.resolve_input_path

-- Normalize directory path (remove trailing slash)
M.normalize_dir_path = function(dir)
  if not dir or dir == "" then
    return ""
  end
  local uv = vim.uv or vim.loop
  local full = uv.fs_realpath(dir) or dir
  return (full:gsub("/+$", ""))
end
_G.normalize_dir_path = M.normalize_dir_path

-- Get valid cwd (handles deleted directories)
M.get_valid_cwd = function()
  local uv = vim.uv or vim.loop
  local ok_uv, uv_cwd = pcall(uv.cwd)
  if ok_uv and type(uv_cwd) == "string" and uv_cwd ~= "" and vim.fn.isdirectory(uv_cwd) == 1 then
    return M.normalize_dir_path(uv_cwd)
  end
  local cwd = vim.fn.getcwd()
  if type(cwd) == "string" and cwd ~= "" and vim.fn.isdirectory(cwd) == 1 then
    return M.normalize_dir_path(cwd)
  end
  return nil
end

-- Find nearest existing parent directory
M.find_nearest_existing_dir = function(path)
  local home = vim.fn.expand("~")
  local cur = (type(path) == "string" and path ~= "") and M.normalize_dir_path(path) or ""
  local guard = 0
  while cur ~= "" and guard < 64 do
    guard = guard + 1
    if vim.fn.isdirectory(cur) == 1 then
      return cur
    end
    local parent = M.normalize_dir_path(vim.fn.fnamemodify(cur, ":h"))
    if parent == cur then
      break
    end
    cur = parent
  end
  return home
end

M.minimal_last_valid_cwd = M.get_valid_cwd() or vim.fn.expand("~")

-- Safe getcwd (returns last valid cwd if current is invalid)
M.safe_getcwd = function()
  local cur = M.get_valid_cwd()
  if cur then
    M.minimal_last_valid_cwd = cur
    return cur
  end
  return M.find_nearest_existing_dir(M.minimal_last_valid_cwd)
end

-- Ensure valid cwd (fixes deleted workspace directories)
M.ensure_valid_cwd = function()
  local cur = M.get_valid_cwd()
  if cur then
    M.minimal_last_valid_cwd = cur
    return true, cur, cur
  end
  local missing = M.minimal_last_valid_cwd or ""
  local fallback = M.find_nearest_existing_dir(missing)
  pcall(vim.cmd.cd, fallback)
  M.minimal_last_valid_cwd = fallback
  return false, missing, fallback
end

-- Track cwd changes
M.safe_autocmd("DirChanged", {
  callback = function()
    local cur = M.get_valid_cwd()
    if cur then
      M.minimal_last_valid_cwd = cur
      if M._handled_deleted_workspace and M._handled_deleted_workspace ~= cur then
        M._handled_deleted_workspace = nil
      end
    end
  end,
})

-- Shared TODO marker patterns (single source for panels/themes/core).
-- Only CAPITALIZED terms are highlighted (TODO, FIXME, HACK, ...).
M.TODO_PATTERNS = {
  { tag = "TODO", pat = "\\<TODO\\>", hl = "TodoTodo", fg = "#61afef", bg = "#1e3a5a" },
  { tag = "FIXME", pat = "\\<FIXME\\>", hl = "TodoFixme", fg = "#e06c75", bg = "#3a1e23" },
  { tag = "HACK", pat = "\\<HACK\\>", hl = "TodoHack", fg = "#d19a66", bg = "#3a2c1e" },
  { tag = "XXX", pat = "\\<XXX\\>", hl = "TodoXxx", fg = "#c678dd", bg = "#2e1e3a" },
  { tag = "BUG", pat = "\\<BUG\\>", hl = "TodoBug", fg = "#c678dd", bg = "#3a1e23" },
  { tag = "NOTE", pat = "\\<NOTE\\>", hl = "TodoNote", fg = "#56b6c2", bg = "#1e3a3a" },
  { tag = "IMPORTANT", pat = "\\<IMPORTANT\\>", hl = "TodoImportant", fg = "#e5c07b", bg = "#3a321e" },
  { tag = "README", pat = "\\<README\\>", hl = "TodoReadme", fg = "#98c379", bg = "#1e3a2e" },
  { tag = "OPTIMIZE", pat = "\\<OPTIMIZE\\>", hl = "TodoOptimize", fg = "#c678dd", bg = "#2e1e3a" },
  { tag = "REVIEW", pat = "\\<REVIEW\\>", hl = "TodoReview", fg = "#61afef", bg = "#1e2e3a" },
  { tag = "SECURITY", pat = "\\<SECURITY\\>", hl = "TodoSecurity", fg = "#e06c75", bg = "#3a1e23" },
  { tag = "WARN", pat = "\\<WARN\\>", hl = "TodoWarn", fg = "#d19a66", bg = "#3a2c1e" },
}

-- Incremental buffer-line patching: renders only rewrite the changed slice
local _sld_cache = {}
M.set_buf_lines_diff = function(buf, new_lines)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local ent = _sld_cache[buf]
  local old = ent and ent.lines or nil
  if old then
    local tick_ok = ent.tick ~= nil and ent.tick == vim.api.nvim_buf_get_changedtick(buf)
    local count_ok = ent.count == vim.api.nvim_buf_line_count(buf)
    local head_ok, tail_ok = true, true
    if tick_ok and count_ok and #old > 0 then
      local cur = vim.api.nvim_buf_get_lines(buf, 0, 1, false)
      head_ok = cur[1] == old[1]
      local tail = vim.api.nvim_buf_get_lines(buf, -2, -1, false)
      tail_ok = tail[1] == old[#old]
    end
    if not (tick_ok and count_ok and head_ok and tail_ok) then
      old = nil
    end
  end
  if old then
    local first = 1
    while first <= #new_lines and first <= #old and old[first] == new_lines[first] do
      first = first + 1
    end
    if first > #new_lines and #new_lines == #old then
      return
    end
    local last_old, last_new = #old, #new_lines
    while last_old >= first and last_new >= first and old[last_old] == new_lines[last_new] do
      last_old = last_old - 1
      last_new = last_new - 1
    end
    local slice = {}
    for i = first, last_new do
      slice[#slice + 1] = new_lines[i]
    end
    vim.api.nvim_buf_set_lines(buf, first - 1, last_old, false, slice)
  else
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, new_lines)
  end
  _sld_cache[buf] = {
    lines = new_lines,
    tick = vim.api.nvim_buf_get_changedtick(buf),
    count = vim.api.nvim_buf_line_count(buf),
  }
end

--- Parse "#RRGGBB" or "RRGGBB" into a 24-bit integer.
function M.hex_to_int(s)
  if type(s) ~= "string" then return nil end
  local h = s:match("^#?(%x%x%x%x%x%x)$")
  return h and tonumber(h, 16) or nil
end

--- Parse "#RRGGBB" into r, g, b (0-255). Returns nil on malformed input.
function M.hex_to_rgb(hex)
  if type(hex) ~= "string" then return nil end
  local clean = hex:gsub("^#", "")
  if #clean ~= 6 then return nil end
  local r = tonumber(clean:sub(1, 2), 16)
  local g = tonumber(clean:sub(3, 4), 16)
  local b = tonumber(clean:sub(5, 6), 16)
  if not r or not g or not b then return nil end
  return r, g, b
end

--- Linearly blend two 24-bit RGB colors (t in [0, 1]).
function M.blend_rgb(c1, c2, t)
  local r1, g1, b1 = math.floor(c1 / 65536) % 256, math.floor(c1 / 256) % 256, c1 % 256
  local r2, g2, b2 = math.floor(c2 / 65536) % 256, math.floor(c2 / 256) % 256, c2 % 256
  local r = math.floor(r1 + (r2 - r1) * t + 0.5)
  local g = math.floor(g1 + (g2 - g1) * t + 0.5)
  local b = math.floor(b1 + (b2 - b1) * t + 0.5)
  return r * 65536 + g * 256 + b
end

--- Collect 24-bit RGB palette ints from active colorscheme globals or ThemeEngine.
function M.get_theme_palette_ints()
  local out = {}
  local raw = vim.g.minimal_theme_palette
  if type(raw) ~= "table" or #raw < 3 then
    local ok_t, mt = pcall(require, "minimal_themes")
    if ok_t and mt and mt.ThemeEngine then
      local te = mt.ThemeEngine
      local tid = (vim.g.colors_name and vim.g.colors_name ~= "") and vim.g.colors_name or (te.get_active_theme and te.get_active_theme())
      for _, t in ipairs(te.themes or {}) do
        if t.id == tid and type(t.palette) == "table" then
          raw = t.palette
          break
        end
      end
    end
  end
  if type(raw) == "table" then
    for i = 1, #raw do
      local iv = M.hex_to_int(raw[i])
      if iv then table.insert(out, iv) end
    end
  end
  return out
end

--- Compute N theme-matched gradient stops and base surface colors from the active theme.
function M.get_theme_gradient(n)
  n = math.max(2, tonumber(n) or 6)
  local is_light = (vim.o.background == "light")
  local norm = vim.api.nvim_get_hl(0, { name = "Normal", link = false }) or {}
  local fn_hl = vim.api.nvim_get_hl(0, { name = "Function", link = false }) or {}
  local kw_hl = vim.api.nvim_get_hl(0, { name = "Keyword", link = false }) or {}
  local type_hl = vim.api.nvim_get_hl(0, { name = "Type", link = false }) or {}
  local comm_hl = vim.api.nvim_get_hl(0, { name = "Comment", link = false }) or {}
  local str_hl = vim.api.nvim_get_hl(0, { name = "String", link = false }) or {}

  local pal = M.get_theme_palette_ints()
  local bg = norm.bg or pal[1] or (is_light and 0xfafbfd or 0x0b0e17)
  local fg = norm.fg or pal[2] or (is_light and 0x1e2430 or 0xcdd6f4)
  local a1 = pal[3] or fn_hl.fg or (is_light and 0x0052cc or 0x82aaff)
  local a2 = pal[4] or ((kw_hl.fg and kw_hl.fg ~= a1) and kw_hl.fg
    or ((type_hl.fg and type_hl.fg ~= a1) and type_hl.fg or M.blend_rgb(a1, fg, 0.35)))
  local a3 = pal[5] or ((str_hl.fg and str_hl.fg ~= a2) and str_hl.fg
    or ((type_hl.fg and type_hl.fg ~= a2) and type_hl.fg or M.blend_rgb(a2, a1, 0.5)))
  local muted = comm_hl.fg or (is_light and 0x7c8494 or 0x565f89)

  local stops = {}
  for i = 1, n do
    local t = (i - 1) / (n - 1)
    stops[i] = (t <= 0.5)
      and M.blend_rgb(a1, a2, t * 2)
      or M.blend_rgb(a2, a3, (t - 0.5) * 2)
  end
  return {
    stops = stops,
    pal = pal,
    bg = bg,
    fg = fg,
    muted = muted,
    accents = { a1, a2, a3 },
    is_light = is_light,
  }
end

--- Apply horizontal multi-stop UTF-8-safe gradient highlight chunks to a buffer line.
function M.apply_gradient_text(buf, ns, row0, byte0, text, hl_prefix, stops_count)
  stops_count = math.max(1, tonumber(stops_count) or 6)
  local nchars = vim.fn.strchars(text or "")
  if nchars <= 0 then return end
  local seg_n = math.min(stops_count, nchars)
  for si = 1, seg_n do
    local c0 = math.floor((si - 1) * nchars / seg_n)
    local c1 = math.floor(si * nchars / seg_n)
    if c1 > c0 then
      local b0 = byte0 + vim.fn.byteidx(text, c0)
      local b1 = byte0 + vim.fn.byteidx(text, c1)
      local g_idx = math.max(1, math.min(stops_count, math.ceil(si * stops_count / seg_n)))
      pcall(vim.api.nvim_buf_add_highlight, buf, ns, hl_prefix .. g_idx, row0, b0, b1)
    end
  end
end

return M
