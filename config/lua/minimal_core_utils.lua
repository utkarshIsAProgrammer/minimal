-- =============================================================================
-- MINIMAL CORE UTILITIES - Safe Autocmd, Packadd, Editor Window Helpers
-- =============================================================================
local M = {}

-- Safe autocmd wrapper (handles invalid buffers gracefully)
M.safe_autocmd = function(events, opts)
  local cb = opts.callback
  opts.callback = function(args)
    if args.buf and not vim.api.nvim_buf_is_valid(args.buf) then return end
    if args.win and not vim.api.nvim_win_is_valid(args.win) then return end
    pcall(cb, args)
  end
  return vim.api.nvim_create_autocmd(events, opts)
end
_G.safe_autocmd = M.safe_autocmd

-- Packadd safe (idempotent plugin loading)
local loaded_opt_plugins = {}
M.packadd_safe = function(name)
  if loaded_opt_plugins[name] then return end
  local ok = pcall(vim.cmd.packadd, name)
  if ok then loaded_opt_plugins[name] = true end
  return ok
end
_G.packadd_safe = M.packadd_safe

-- Check if buffer is editable (not a UI buffer)
M.is_editable_buffer = function(buf)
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
        if bt == "" and ft ~= "NvimTree" and ft ~= "minimal_home" and not vim.b[b].is_homescreen then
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
        table.insert(out, b)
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
    if ok then _fresh_mod = mod end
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
  if a == b then return false end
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
      if #na ~= #nb then return #na < #nb end
      if na ~= nb then return na < nb end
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
      if sa ~= sb then return sa < sb end
      ia, ib = ia + len, ib + len
    end
  end
  if ia <= la or ib <= lb then return ia > la end
  return a < b
end
_G.minimal_natural_name_less = M.minimal_natural_name_less

-- Tree sort config (folders first, natural serial)
M.minimal_tree_sort = {
  folders_first = true,
  sorter = function(a, b)
    if a.type == "directory" and b.type ~= "directory" then return true end
    if a.type ~= "directory" and b.type == "directory" then return false end
    return M.minimal_natural_name_less(a.name, b.name)
  end,
}

-- Normalize any user/external path (quotes, file:// URIs, ~, relative, C:\, UNC)
M.resolve_input_path = function(raw)
  if not raw or raw == "" then return "" end
  local p = raw:gsub('^["\']+', ''):gsub('["\']+$', '')
  if p:match("^file://") then
    p = p:sub(8)
    p = p:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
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

-- Normalize directory path (remove trailing slash)
M.normalize_dir_path = function(dir)
  if not dir or dir == "" then return "" end
  local uv = vim.uv or vim.loop
  local full = uv.fs_realpath(dir) or dir
  return (full:gsub("/+$", ""))
end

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
    if parent == cur then break end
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

return M