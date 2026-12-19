-- =============================================================================
-- MINIMAL FEATURES - Fast Open, File Outline, Run File, Snippets,
-- Quick Notes Pad, Calm Timer
-- One small module. It uses the terminal drawer, the search bar, and the
-- timer settings that the editor already has.
-- =============================================================================
local M = {}
if _G._minimal_features_loaded then
  return M
end
_G._minimal_features_loaded = true
local function cu()
  return require("minimal_core_utils")
end
local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO)
end
local function editor_win()
  local ok, u = pcall(cu)
  if ok and u and u.find_editor_win then
    local w = u.find_editor_win()
    if w and vim.api.nvim_win_is_valid(w) then
      return w
    end
  end
  local cur = vim.api.nvim_get_current_win()
  if cur and vim.api.nvim_win_is_valid(cur) and vim.api.nvim_win_get_config(cur).relative == "" then
    local b = vim.api.nvim_win_get_buf(cur)
    if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
      return cur
    end
  end
  return cur
end

local function restore_focus(ed)
  local win = (ed and vim.api.nvim_win_is_valid(ed)) and ed or editor_win()
  if win and vim.api.nvim_win_is_valid(win) then
    pcall(vim.api.nvim_set_current_win, win)
    local b = vim.api.nvim_win_get_buf(win)
    if
      vim.bo[b].buftype == ""
      and vim.bo[b].modifiable
      and not vim.bo[b].readonly
      and vim.bo[b].filetype ~= "NvimTree"
      and vim.bo[b].filetype ~= "minimal_home"
      and not vim.b[b].is_homescreen
      and not vim.b[b].is_picker
    then
      pcall(vim.cmd, "startinsert")
    end
  end
end

local function open_in_split(path, lnum, col0, ed)
  if not path or path == "" then
    return
  end
  local win = (ed and vim.api.nvim_win_is_valid(ed)) and ed or editor_win()
  if win and vim.api.nvim_win_is_valid(win) then
    pcall(vim.api.nvim_set_current_win, win)
  end
  local ok = pcall(vim.cmd, "silent! rightbelow vsplit " .. vim.fn.fnameescape(path))
  if not ok then
    pcall(vim.cmd, "edit " .. vim.fn.fnameescape(path))
  end
  if lnum then
    local total = vim.api.nvim_buf_line_count(0)
    local r = math.max(1, math.min(total, tonumber(lnum) or 1))
    local line = vim.api.nvim_buf_get_lines(0, r - 1, r, false)[1] or ""
    local c = math.max(0, math.min(#line, tonumber(col0) or 0))
    pcall(vim.api.nvim_win_set_cursor, 0, { r, c })
    pcall(vim.cmd, "normal! zz")
  end
end

local function open_in_editor(path, lnum, col0, ed)
  if not path or path == "" then
    return
  end
  local win = (ed and vim.api.nvim_win_is_valid(ed)) and ed or editor_win()
  if not win or not vim.api.nvim_win_is_valid(win) then
    pcall(vim.cmd, "edit " .. vim.fn.fnameescape(path))
  else
    pcall(vim.api.nvim_set_current_win, win)
    local ok = pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(path))
    if not ok then
      pcall(vim.cmd, "edit " .. vim.fn.fnameescape(path))
    end
  end
  if lnum then
    local total = vim.api.nvim_buf_line_count(0)
    local r = math.max(1, math.min(total, tonumber(lnum) or 1))
    local line = vim.api.nvim_buf_get_lines(0, r - 1, r, false)[1] or ""
    local c = math.max(0, math.min(#line, tonumber(col0) or 0))
    pcall(vim.api.nvim_win_set_cursor, 0, { r, c })
    pcall(vim.cmd, "normal! zz")
  end
  restore_focus(win)
end

-- Fuzzy score: plain text match wins, then letters in order.
local function fuzzy_score(text, q)
  if q == "" then
    return 0
  end
  local t = text:lower()
  local needle = q:lower()
  local plain = t:find(needle, 1, true)
  if plain then
    return 1000 - plain
  end
  local ti, score = 1, 0
  for i = 1, #needle do
    local found = t:find(needle:sub(i, i), ti, true)
    if not found then
      return nil
    end
    score = score + (found - ti)
    ti = found + 1
  end
  return 100 - score
end
M.fuzzy_score = fuzzy_score

-- One list window: search line on top, items below.
-- Enter opens the item. Esc closes. Click opens the item.
local function open_list(opts)
  local ed = editor_win()
  local pickers = require("minimal_pickers")
  local ui_state = require("minimal_ui_state")
  local buf = vim.api.nvim_create_buf(false, true)
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = opts.width or math.min(68, math.max(44, ui.width - 6))
  local height = opts.height or 16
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
    title = " " .. (opts.title or "List") .. " ",
    title_pos = "center",
    zindex = 60,
  })
  vim.cmd("stopinsert")
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  local ok_ch, chrome = pcall(require, "minimal_chrome")
  if ok_ch and chrome and chrome.style_minimal_float_win then
    pcall(chrome.style_minimal_float_win, win)
  else
    pcall(function()
      vim.wo[win].winblend = 6
    end)
  end

  local items = {}
  local sel = 1
  local sb
  local close_fn
  local render
  local accept

  local function refresh()
    items = opts.get_items(sb and sb.get_text() or "")
    if sel > #items then
      sel = math.max(1, #items)
    end
    if sel < 1 then
      sel = 1
    end
  end

  render = function()
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local lines = { sb.get_display_line(" ", opts.placeholder or "Type to filter") }
    table.insert(lines, "")
    if #items == 0 then
      table.insert(lines, "   No matches")
    else
      local max_h = math.max(1, height - 2)
      local start_i = math.max(1, sel - max_h + 1)
      local end_i = math.min(#items, start_i + max_h - 1)
      for i = start_i, end_i do
        local pfx = (i == sel) and ">" or " "
        local text = pfx .. " " .. items[i].display
        if #text > width - 1 then
          text = text:sub(1, width - 4) .. "..."
        end
        table.insert(lines, text)
      end
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    local ns = vim.api.nvim_create_namespace("MinimalFeatures")
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    local search_line = lines[1]
    pcall(vim.api.nvim_buf_add_highlight, buf, ns, "FolderPickerSearch", 0, 0, 1)
    if #items > 0 then
      local start_i = math.max(1, sel - math.max(1, height - 2) + 1)
      local r = sel - start_i + 2
      if r >= 0 and r < #lines then
        pcall(vim.api.nvim_buf_add_highlight, buf, ns, "FolderPickerSelected", r, 0, -1)
      end
    end
  end

  close_fn = function()
    if ui_state and ui_state.clear_active_menu then
      pcall(ui_state.clear_active_menu, close_fn)
    end
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    restore_focus(ed)
  end
  if ui_state and ui_state.register_active_menu then
    pcall(ui_state.register_active_menu, close_fn, win)
  end

  accept = function(idx)
    local item = items[idx or sel]
    if not item then
      return
    end
    close_fn()
    if opts.on_accept then
      opts.on_accept(item, ed)
    end
  end

  local accept_split = function(idx)
    local item = items[idx or sel]
    if not item then
      return
    end
    close_fn()
    if opts.on_accept_split then
      opts.on_accept_split(item, ed)
    elseif opts.on_accept then
      opts.on_accept(item, ed)
    end
  end

  sb = pickers.make_searchbar(opts.initial or "", function(_, cursor_only)
    if not cursor_only then
      sel = 1
      refresh()
    end
    render()
  end)
  pickers.bind_searchbar_keys(buf, sb)
  refresh()
  render()

  local function move(delta)
    if #items == 0 then
      return
    end
    sel = ((sel - 1 + delta) % #items) + 1
    render()
  end
  vim.keymap.set({ "n", "i", "s", "v" }, "<Down>", function()
    move(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-n>", function()
    move(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Tab>", function()
    move(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Up>", function()
    move(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-p>", function()
    move(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<S-Tab>", function()
    move(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<CR>", function()
    accept()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<M-CR>", function()
    accept_split()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-S-CR>", function()
    accept_split()
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelDown>", function()
    move(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelUp>", function()
    move(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-c>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<LeftMouse>", function()
    local m = vim.fn.getmousepos()
    if m and m.winid == win and m.line and m.line >= 3 then
      local idx2 = m.line - 2
      local start_i = math.max(1, sel - math.max(1, (opts.height or 16) - 2) + 1)
      local real_idx = start_i + idx2 - 1
      if real_idx >= 1 and real_idx <= #items then
        accept(real_idx)
      end
    elseif m and m.winid and m.winid ~= win then
      close_fn()
    end
  end, { buffer = buf, nowait = true })
  if ui_state then
    pcall(vim.api.nvim_create_autocmd, "WinLeave", { buffer = buf, once = true, callback = close_fn })
  end
  return close_fn
end

-- =============================================================================
-- 1. Fast Open - type part of a name, open the file. Recent files first.
-- =============================================================================
local ignore_dirs = {
  [".git"] = true,
  ["node_modules"] = true,
  [".venv"] = true,
  ["venv"] = true,
  ["__pycache__"] = true,
  [".cache"] = true,
  ["target"] = true,
  ["dist"] = true,
  ["build"] = true,
  [".next"] = true,
  [".cargo"] = true,
  [".rustup"] = true,
  [".pytest_cache"] = true,
}

local function project_files(cwd)
  local files, seen = {}, {}
  local cwd_norm = vim.fs.normalize(cwd or ""):gsub("/+$", "")
  local function rel_of(p)
    local pn = vim.fs.normalize(p)
    if cwd_norm ~= "" and pn:sub(1, #cwd_norm + 1) == cwd_norm .. "/" then
      return pn:sub(#cwd_norm + 2)
    end
    return pn
  end
  local function add(p, tag)
    if p and p ~= "" and not seen[p] and vim.fn.filereadable(p) == 1 then
      seen[p] = true
      table.insert(files, { path = p, rel = rel_of(p), tag = tag })
    end
  end
  -- Open files first, then recent files, then all project files.
  local ok_cu, u = pcall(cu)
  if ok_cu and u and u.get_listed_editor_bufs then
    for _, b in ipairs(u.get_listed_editor_bufs()) do
      add(vim.api.nvim_buf_get_name(b), "open")
    end
  end
  local ok_s, sess = pcall(require, "minimal_session")
  if ok_s and type(sess) == "table" and type(sess.recent_files_mru) == "table" then
    for _, p in ipairs(sess.recent_files_mru) do
      add(p, "recent")
    end
  end
  if vim.fn.executable("rg") == 1 and vim.system then
    vim.system({
      "rg",
      "--files",
      "--hidden",
      "-g",
      "!.git",
      "-g",
      "!node_modules",
      "-g",
      "!.venv",
      "-g",
      "!__pycache__",
      "-g",
      "!target",
      "-g",
      "!dist",
      "-g",
      "!build",
      "-g",
      "!.cache",
      cwd,
    }, { text = true }, function(res)
      if res.code == 0 and res.stdout then
        local cached_paths = {}
        for p in res.stdout:gmatch("[^\r\n]+") do
          if #cached_paths >= 2000 then break end
          if p ~= "" then cached_paths[#cached_paths + 1] = p end
        end
        _G._minimal_rg_files_cache = { cwd = cwd, at = os.time(), paths = cached_paths }
      end
    end)
    local rcache = _G._minimal_rg_files_cache
    if rcache and rcache.cwd == cwd and (os.time() - (rcache.at or 0)) < 15 then
      for _, p in ipairs(rcache.paths or {}) do
        if #files >= 2000 then break end
        add(p)
      end
      return files
    end
  end
  local uv = vim.uv or vim.loop
  local queue = { { path = cwd, rel = "", depth = 0 } }
  local qi = 1
  while qi <= #queue and #files < 1500 do
    local cur = queue[qi]
    qi = qi + 1
    local ok_sc, handle = pcall(uv.fs_scandir, cur.path)
    if ok_sc and handle then
      while #files < 1500 do
        local name, t = uv.fs_scandir_next(handle)
        if not name then
          break
        end
        if not ignore_dirs[name] and name:sub(1, 1) ~= "." then
          local full = cur.path .. "/" .. name
          if t == "directory" or (t == "link" and vim.fn.isdirectory(full) == 1) then
            if cur.depth < 6 then
              table.insert(queue, { path = full, depth = cur.depth + 1 })
            end
          elseif t == "file" or (t == "link" and vim.fn.filereadable(full) == 1) then
            add(full)
          end
        end
      end
    end
  end
  return files
end

local function filter_files(all, q)
  q = vim.trim(q or "")
  if q == "" then
    local out = {}
    for _, f in ipairs(all) do
      table.insert(out, { path = f.path, rel = f.rel, tag = f.tag })
    end
    return out
  end
  local scored = {}
  for i, f in ipairs(all) do
    local s = fuzzy_score(f.rel, q)
    if not s then
      s = fuzzy_score(vim.fn.fnamemodify(f.path, ":t"), q)
    end
    if s then
      if f.tag == "open" then
        s = s + 50
      elseif f.tag == "recent" then
        s = s + 25
      end
      table.insert(scored, { path = f.path, rel = f.rel, tag = f.tag, score = s, order = i })
    end
  end
  table.sort(scored, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    end
    return a.order < b.order
  end)
  return scored
end

M.open_fast_open = function()
  local cwd = vim.fn.getcwd()
  local all = project_files(cwd)
  if #all == 0 then
    notify("No files found", vim.log.levels.WARN)
    return
  end
  open_list({
    title = "Fast Open",
    placeholder = "Type a file name",
    height = 16,
    get_items = function(q)
      local out = {}
      for _, f in ipairs(filter_files(all, q)) do
        if #out >= 200 then
          break
        end
        local tag = f.tag == "open" and "  open" or (f.tag == "recent" and "  recent" or "")
        table.insert(out, {
          display = f.rel .. tag,
          path = f.path,
        })
      end
      return out
    end,
    on_accept = function(item, ed)
      open_in_editor(item.path, nil, nil, ed)
    end,
    on_accept_split = function(item, ed)
      open_in_split(item.path, nil, nil, ed)
    end,
  })
end

-- =============================================================================
-- 2. File Outline - functions and headings in one list. Click jumps there.
-- =============================================================================
local lsp_kinds = {
  [5] = "Class",
  [6] = "Method",
  [9] = "Constructor",
  [10] = "Enum",
  [11] = "Interface",
  [12] = "Function",
  [13] = "Variable",
  [14] = "Constant",
  [23] = "Struct",
}

local function flatten_syms(syms, prefix, out)
  for _, s in ipairs(syms) do
    local r = (s.selectionRange or s.range or (s.location and s.location.range))
    local lnum = (r and r.start and (r.start.line + 1)) or 1
    local col0 = (r and r.start and r.start.character) or 0
    local label = prefix ~= "" and (prefix .. "." .. (s.name or "")) or (s.name or "")
    table.insert(out, { name = label, kind = lsp_kinds[s.kind] or "Symbol", lnum = lnum, col0 = col0 })
    if type(s.children) == "table" and #s.children > 0 then
      flatten_syms(s.children, label, out)
    end
  end
end

local function collect_fallback(buf)
  local results = {}
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return results
  end
  local total = vim.api.nvim_buf_line_count(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, math.min(5000, total), false)
  for idx, l in ipairs(lines) do
    local hashes, htxt = l:match("^%s*(#+)%s+(.+)$")
    if hashes and htxt then
      table.insert(results, { name = htxt, kind = "Heading", lnum = idx, col0 = 0 })
    else
      local name = l:match("^%s*export%s+async%s+function%s+([%w_]+)")
        or l:match("^%s*export%s+function%s+([%w_]+)")
        or l:match("^%s*async%s+function%s+([%w_]+)")
        or l:match("^%s*local%s+function%s+([%w_]+)")
        or l:match("^%s*function%s+([%w_%.]+)")
        or l:match("^%s*async%s+def%s+([%w_]+)")
        or l:match("^%s*def%s+([%w_]+)")
        or l:match("^%s*func%s+([%w_]+)%s*%(")
        or l:match("^%s*func%s+%([^%)]*%)%s*([%w_]+)")
        or l:match("^%s*pub%s+fn%s+([%w_]+)")
        or l:match("^%s*fn%s+([%w_]+)")
        or l:match("^%s*export%s+class%s+([%w_]+)")
        or l:match("^%s*class%s+([%w_]+)")
        or l:match("^%s*interface%s+([%w_]+)")
        or l:match("^%s*type%s+([%w_]+)%s+struct")
        or l:match("^%s*struct%s+([%w_]+)")
      if name then
        table.insert(results, { name = name, kind = "Symbol", lnum = idx, col0 = 0 })
      end
    end
  end
  return results
end

M.collect_symbols = collect_fallback

M.open_outline = function()
  local ed = editor_win()
  local buf = (ed and vim.api.nvim_win_is_valid(ed)) and vim.api.nvim_win_get_buf(ed) or vim.api.nvim_get_current_buf()
  if not buf or not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    notify("Open a file first", vim.log.levels.WARN)
    return
  end
  local path = vim.api.nvim_buf_get_name(buf)
  local syms = collect_fallback(buf)
  -- LSP symbols replace the fast list when they arrive.
  local list_win_close = nil
  local function show(list)
    if list_win_close then
      pcall(list_win_close)
    end
    list_win_close = open_list({
      title = "File Outline",
      placeholder = "Type to filter",
      height = 18,
      get_items = function(q)
        local out = {}
        local ql = vim.trim(q or ""):lower()
        for _, s in ipairs(list) do
          if ql == "" or s.name:lower():find(ql, 1, true) or s.kind:lower():find(ql, 1, true) then
            table.insert(out, {
              display = string.format("%s (%s, Ln %d)", s.name, s.kind, s.lnum),
              lnum = s.lnum,
              col0 = s.col0 or 0,
            })
          end
        end
        return out
      end,
      on_accept = function(item, ed2)
        if ed2 and vim.api.nvim_win_is_valid(ed2) then
          pcall(vim.api.nvim_set_current_win, ed2)
        end
        if path ~= "" then
          local cur = vim.api.nvim_get_current_buf()
          if vim.api.nvim_buf_get_name(cur) ~= path then
            open_in_editor(path, item.lnum, item.col0, ed2)
            return
          end
        end
        local total = vim.api.nvim_buf_line_count(buf)
        local r = math.max(1, math.min(total, tonumber(item.lnum) or 1))
        pcall(vim.api.nvim_win_set_cursor, 0, { r, item.col0 or 0 })
        pcall(vim.cmd, "normal! zz")
        restore_focus(ed2)
      end,
    })
    return list_win_close
  end
  show(syms)
  local client = nil
  for _, c in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    if c:supports_method("textDocument/documentSymbol") then
      client = c
      break
    end
  end
  if client then
    local params = { textDocument = vim.lsp.util.make_text_document_params(buf) }
    local done = false
    local function finish(res)
      if done then
        return
      end
      done = true
      if type(res) == "table" and #res > 0 then
        local flat = {}
        flatten_syms(res, "", flat)
        if #flat > 0 then
          vim.schedule(function()
            show(flat)
          end)
        end
      end
    end
    pcall(function()
      client:request("textDocument/documentSymbol", params, function(err, res)
        vim.schedule(function()
          if not err then
            finish(res and res.result)
          end
        end)
      end, buf)
    end)
    vim.defer_fn(function()
      finish(nil)
    end, 900)
  end
end

-- =============================================================================
-- 3. Run Current File / Run Tests - output in the bottom terminal.
-- =============================================================================
local function run_command_for(ft, path, is_test)
  local dir = vim.fn.fnamemodify(path, ":h")
  local q = vim.fn.shellescape(path)
  local qdir = vim.fn.shellescape(dir)
  if ft == "go" then
    local has_mod = vim.fn.filereadable(dir .. "/go.mod") == 1
    if not has_mod then
      -- Walk up to find go.mod (simple module root check).
      local up = vim.fn.findfile("go.mod", dir .. ";")
      if up ~= "" then
        has_mod = true
      end
    end
    if is_test then
      if has_mod then
        return "cd " .. qdir .. " && go test ./..."
      end
      return "echo 'No go.mod found. Run this from a Go module folder, or run the file with F9.'"
    end
    if has_mod then
      return "cd " .. qdir .. " && go run ."
    end
    return "go run " .. q
  elseif ft == "python" then
    if is_test then
      return "cd " .. qdir .. " && python3 -m pytest -q"
    end
    return "python3 " .. q
  elseif ft == "javascript" or ft == "typescript" or ft == "javascriptreact" or ft == "typescriptreact" then
    local runner = (ft:sub(1, 4) == "type") and "npx ts-node" or "node"
    if is_test then
      if vim.fn.filereadable(dir .. "/package.json") == 1 then
        return "cd " .. qdir .. " && npm test --"
      end
      return "cd " .. qdir .. " && node --test " .. q
    end
    return runner .. " " .. q
  elseif ft == "sh" or ft == "bash" or ft == "zsh" then
    return "bash " .. q
  elseif ft == "lua" then
    return "lua " .. q
  end
  return nil
end

local function send_to_terminal(cmd)
  local ok_t, term = pcall(require, "minimal_terminal")
  if not ok_t or not term or not term.toggle_terminal then
    notify("Terminal not ready", vim.log.levels.WARN)
    return false
  end
  pcall(term.autosave_all_modified)
  -- Toggle only opens when closed. If the drawer is already open, toggle
  -- would close it and the command would go nowhere visible.
  local already_open = false
  if term.get_term_win then
    local tw = nil
    local ok_tw, twv = pcall(term.get_term_win)
    if ok_tw then
      tw = twv
    end
    if tw and vim.api.nvim_win_is_valid(tw) then
      already_open = true
    end
  end
  if not already_open then
    pcall(term.toggle_terminal)
  end
  -- Retry send: a fresh terminal shell needs time to start. Old code tried
  -- once at 450ms; if the channel was not ready, the command was lost.
  local tries = 0
  local function try_send()
    tries = tries + 1
    local inst = term.term_instances and term.term_instances[term.active_term_idx or 1]
    if not inst and term.term_instances then
      inst = term.term_instances[1]
    end
    if inst and vim.api.nvim_buf_is_valid(inst.buf) then
      local chan = vim.bo[inst.buf].channel
      if chan and chan > 0 then
        local ok_s = pcall(vim.api.nvim_chan_send, chan, cmd .. "\r")
        if ok_s then
          return
        end
      end
    end
    if tries < 6 then
      vim.defer_fn(try_send, 400)
    else
      notify("Terminal not ready. Open the terminal first, then run again.", vim.log.levels.WARN)
    end
  end
  vim.defer_fn(try_send, 450)
  return true
end

local function run_current(is_test)
  local buf = vim.api.nvim_get_current_buf()
  local path = vim.api.nvim_buf_get_name(buf)
  local ft = vim.bo[buf].filetype
  if path == "" or vim.bo[buf].buftype ~= "" then
    notify(is_test and "Save the file first" or "Save the file first", vim.log.levels.WARN)
    return
  end
  if vim.bo[buf].modified then
    pcall(vim.cmd, "silent! write")
  end
  local cmd = run_command_for(ft, path, is_test)
  if not cmd then
    notify(is_test and "No test command for this file" or "No run command for this file", vim.log.levels.WARN)
    return
  end
  notify((is_test and "Running tests: " or "Running file: ") .. cmd, vim.log.levels.INFO)
  if M.note_run then
    pcall(M.note_run)
  end
  send_to_terminal(cmd)
end

M.run_current_file = function()
  run_current(false)
end
M.run_tests = function()
  run_current(true)
end

-- =============================================================================
-- 4. Snippets - type a short word, press Tab, full code appears.
--    User files win over the built-in snippets.
-- =============================================================================
local builtins = {
  global = {
    for_ = "for (${1:i} = 0; $1 < ${2:n}; $1++) {\n\t$0\n}",
  },
  go = {
    for_ = "for ${1:i} := 0; $1 < ${2:n}; $1++ {\n\t$0\n}",
    if_ = "if ${1:cond} {\n\t$0\n}",
    func = "func ${1:name}(${2}) ${3} {\n\t$0\n}",
    main = 'package main\n\nimport "fmt"\n\nfunc main() {\n\t$0\n}',
    pf = "fmt.Println($1)$0",
    pr = "fmt.Printf($1)$0",
  },
  python = {
    for_ = "for ${1:item} in ${2:items}:\n\t$0",
    if_ = "if ${1:cond}:\n\t$0",
    def = "def ${1:name}(${2}):\n\t$0",
    class = "class ${1:Name}:\n\tdef __init__(self${2}):\n\t\t$0",
    pr = "print($1)$0",
    with = "with ${1:expr} as ${2:name}:\n\t$0",
  },
  javascript = {
    for_ = "for (let ${1:i} = 0; $1 < ${2:n}; $1++) {\n\t$0\n}",
    if_ = "if (${1:cond}) {\n\t$0\n}",
    func = "function ${1:name}(${2}) {\n\t$0\n}",
    fn = "const ${1:name} = (${2}) => {\n\t$0\n}",
    cl = "console.log(${1})$0",
  },
  typescript = {
    for_ = "for (let ${1:i} = 0; $1 < ${2:n}; $1++) {\n\t$0\n}",
    if_ = "if (${1:cond}) {\n\t$0\n}",
    func = "function ${1:name}(${2}) {\n\t$0\n}",
    fn = "const ${1:name} = (${2}) => {\n\t$0\n}",
    cl = "console.log(${1})$0",
  },
  lua = {
    for_ = "for ${1:i} = 1, ${2:n} do\n\t$0\nend",
    if_ = "if ${1:cond} then\n\t$0\nend",
    func = "local function ${1:name}(${2})\n\t$0\nend",
    pr = "print(${1})$0",
  },
  sh = {
    for_ = 'for ${1:item} in ${2:"$@"}; do\n\t$0\ndone',
    if_ = "if [ ${1:cond} ]; then\n\t$0\nfi",
    func = "${1:name}() {\n\t$0\n}",
  },
  bash = {
    for_ = 'for ${1:item} in ${2:"$@"}; do\n\t$0\ndone',
    if_ = "if [ ${1:cond} ]; then\n\t$0\nfi",
    func = "${1:name}() {\n\t$0\n}",
  },
  rust = {
    for_ = "for ${1:item} in ${2:items} {\n\t$0\n}",
    if_ = "if ${1:cond} {\n\t$0\n}",
    fn = "fn ${1:name}(${2}) {\n\t$0\n}",
    main = "fn main() {\n\t$0\n}",
    pf = 'println!("$1");$0',
  },
  c = {
    for_ = "for (int ${1:i} = 0; $1 < ${2:n}; $1++) {\n\t$0\n}",
    if_ = "if (${1:cond}) {\n\t$0\n}",
    main = "int main(void) {\n\t$0\n\treturn 0;\n}",
  },
  cpp = {
    for_ = "for (int ${1:i} = 0; $1 < ${2:n}; $1++) {\n\t$0\n}",
    if_ = "if (${1:cond}) {\n\t$0\n}",
    main = "int main() {\n\t$0\n\treturn 0;\n}",
  },
  java = {
    for_ = "for (int ${1:i} = 0; $1 < ${2:n}; $1++) {\n\t$0\n}",
    if_ = "if (${1:cond}) {\n\t$0\n}",
    main = "public static void main(String[] args) {\n\t$0\n}",
  },
}
builtins.bash = builtins.sh

local trigger_alias = { for_ = "for", if_ = "if" }

local function user_snippets(ft)
  local dir = vim.fn.stdpath("config") .. "/snippets"
  local files = { dir .. "/" .. ft .. ".json", dir .. "/global.json" }
  local out = {}
  for _, f in ipairs(files) do
    if vim.fn.filereadable(f) == 1 then
      local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(f), "\n"))
      if ok and type(data) == "table" then
        for name, info in pairs(data) do
          if type(info) == "table" then
            local body = info.body
            if type(body) == "table" then
              body = table.concat(body, "\n")
            end
            local prefix = info.prefix or name
            if type(prefix) == "string" and type(body) == "string" and body ~= "" then
              out[prefix] = body
            end
          end
        end
      end
    end
  end
  return out
end

local function snippet_body_for(ft, trigger)
  local users = user_snippets(ft)
  if users[trigger] then
    return users[trigger]
  end
  local by_ft = builtins[ft]
  if by_ft then
    for key, body in pairs(by_ft) do
      if (trigger_alias[key] or key) == trigger then
        return body
      end
    end
  end
  local g = user_snippets(ft) -- already checked above; global built-in last
  if g[trigger] then
    return g[trigger]
  end
  for key, body in pairs(builtins.global) do
    if (trigger_alias[key] or key) == trigger then
      return body
    end
  end
  return nil
end

local function word_before_cursor()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local s = col
  while s > 0 and line:sub(s, s):match("[%w_]") do
    s = s - 1
  end
  return line:sub(s + 1, col), row, s, col
end

M.try_expand_snippet = function()
  local buf = vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return false
  end
  if vim.b[buf].minimal_notes_buf then
    return false
  end
  if vim.fn.pumvisible() == 1 then
    return false
  end
  local trigger, row, scol, ecol = word_before_cursor()
  if not trigger or trigger == "" then
    return false
  end
  local body = snippet_body_for(vim.bo[buf].filetype, trigger)
  if not body then
    return false
  end
  pcall(vim.api.nvim_buf_set_text, buf, row - 1, scol, row - 1, ecol, { "" })
  pcall(vim.api.nvim_win_set_cursor, 0, { row, scol })
  local ok_snip = pcall(vim.snippet.expand, body)
  if not ok_snip then
    pcall(vim.api.nvim_put, vim.split(body, "\n"), "c", true, true)
  end
  return true
end

-- =============================================================================
-- 5. Quick Notes Pad - one key, notes for this project, saved by itself.
-- =============================================================================
local notes_buf, notes_win, notes_path_buf = nil, nil, nil
local notes_save_timer = nil

local function notes_file_for(cwd)
  cwd = cwd or vim.fn.getcwd()
  local key = vim.fn.sha256(cwd):sub(1, 16)
  local dir = vim.fn.stdpath("state") .. "/notes"
  return dir .. "/notes-" .. key .. ".md"
end

local function save_notes()
  if not notes_buf or not vim.api.nvim_buf_is_valid(notes_buf) or not notes_path_buf then
    return
  end
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(notes_path_buf, ":p:h"), "p")
  local lines = vim.api.nvim_buf_get_lines(notes_buf, 0, -1, false)
  pcall(vim.fn.writefile, lines, notes_path_buf)
  pcall(function()
    vim.bo[notes_buf].modified = false
  end)
end

local function close_notes()
  save_notes()
  if notes_win and vim.api.nvim_win_is_valid(notes_win) then
    pcall(vim.api.nvim_win_close, notes_win, true)
  end
  notes_win = nil
  if notes_buf and vim.api.nvim_buf_is_valid(notes_buf) then
    pcall(vim.api.nvim_buf_delete, notes_buf, { force = true })
  end
  notes_buf, notes_path_buf = nil, nil
end

M.toggle_notes = function()
  if notes_win and vim.api.nvim_win_is_valid(notes_win) then
    close_notes()
    return
  end
  local ed = editor_win()
  local path = notes_file_for()
  M._notes_path = path
  notes_buf = vim.api.nvim_create_buf(false, true)
  notes_path_buf = path
  vim.bo[notes_buf].buftype = "nofile"
  vim.bo[notes_buf].bufhidden = "wipe"
  vim.bo[notes_buf].swapfile = false
  vim.bo[notes_buf].filetype = "text"
  vim.b[notes_buf].minimal_notes_buf = true
  if vim.fn.filereadable(path) == 1 then
    local lines = vim.fn.readfile(path)
    if #lines > 0 then
      vim.api.nvim_buf_set_lines(notes_buf, 0, -1, false, lines)
    end
  end
  local ui = vim.api.nvim_list_uis()[1] or { width = 120, height = 40 }
  local width = math.min(52, math.max(30, math.floor(ui.width * 0.35)))
  local height = math.max(8, ui.height - 4)
  notes_win = vim.api.nvim_open_win(notes_buf, true, {
    relative = "editor",
    row = 2,
    col = math.max(0, ui.width - width - 1),
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = " Notes ",
    title_pos = "center",
    zindex = 55,
  })
  vim.wo[notes_win].wrap = true
  vim.wo[notes_win].conceallevel = 0
  vim.wo[notes_win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  local ok_ch, chrome = pcall(require, "minimal_chrome")
  if ok_ch and chrome and chrome.style_minimal_float_win then
    pcall(chrome.style_minimal_float_win, notes_win)
  end
  if not notes_save_timer then
    notes_save_timer = (vim.uv or vim.loop).new_timer()
  end
  local cb = vim.schedule_wrap(save_notes)
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    buffer = notes_buf,
    callback = function()
      if notes_save_timer then
        pcall(notes_save_timer.stop, notes_save_timer)
        pcall(notes_save_timer.start, notes_save_timer, 800, 0, cb)
      else
        save_notes()
      end
    end,
  })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Bslash>nn", function()
    M.toggle_notes()
  end, { buffer = notes_buf, nowait = true })
  vim.keymap.set({ "n", "i", "s", "v" }, "<Esc>", function()
    close_notes()
    restore_focus(ed)
  end, { buffer = notes_buf, nowait = true })
  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = notes_buf,
    once = true,
    callback = function()
      close_notes()
    end,
  })
  pcall(vim.cmd, "startinsert")
end

-- =============================================================================
-- 6. Calm Timer - timer for the task, one break note, work time for the day.
-- =============================================================================
local calm_file = vim.fn.stdpath("state") .. "/calm_timer.json"
local calm = {
  running = false,
  phase = "work",
  elapsed = 0,
  ticks = 0,
  date = os.date("%Y-%m-%d"),
  total_sec = 0,
  timer = nil,
  edits_today = 0,
  runs_today = 0,
  longest_focus_sec = 0,
  focus_streak_sec = 0,
  history = {},
}

local function prune_history()
  if type(calm.history) ~= "table" then
    calm.history = {}
    return
  end
  local cutoff = os.date("%Y-%m-%d", os.time() - 14 * 86400)
  for k, _ in pairs(calm.history) do
    if type(k) ~= "string" or k < cutoff then
      calm.history[k] = nil
    end
  end
end

local function calm_save()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(calm_file, ":p:h"), "p")
  calm.history = type(calm.history) == "table" and calm.history or {}
  calm.history[calm.date] = calm.total_sec or 0
  prune_history()
  local f = io.open(calm_file, "w")
  if f then
    f:write(vim.fn.json_encode({
      date = calm.date,
      total_sec = calm.total_sec,
      phase = calm.phase,
      elapsed = calm.elapsed,
      running = calm.running,
      edits_today = calm.edits_today or 0,
      runs_today = calm.runs_today or 0,
      longest_focus_sec = calm.longest_focus_sec or 0,
      history = calm.history,
    }))
    f:close()
  end
end

local function calm_load()
  local f = io.open(calm_file, "r")
  if not f then
    return
  end
  local raw = f:read("*a")
  f:close()
  local ok, data = pcall(vim.fn.json_decode, raw)
  if ok and type(data) == "table" then
    calm.history = {}
    if type(data.history) == "table" then
      for k, v in pairs(data.history) do
        if type(k) == "string" and tonumber(v) then
          calm.history[k] = math.max(0, math.floor(tonumber(v)))
        end
      end
    end
    if type(data.date) == "string" and tonumber(data.total_sec) then
      calm.history[data.date] = math.max(calm.history[data.date] or 0, math.floor(tonumber(data.total_sec)))
    end
    if data.date == calm.date then
      calm.total_sec = math.max(0, math.floor(tonumber(data.total_sec) or 0))
      calm.edits_today = math.max(0, math.floor(tonumber(data.edits_today) or 0))
      calm.runs_today = math.max(0, math.floor(tonumber(data.runs_today) or 0))
      calm.longest_focus_sec = math.max(0, math.floor(tonumber(data.longest_focus_sec) or 0))
    end
    if data.phase == "break" or data.phase == "work" then
      calm.phase = data.phase
    end
    calm.elapsed = math.max(0, math.floor(tonumber(data.elapsed) or 0))
    calm.running = false
    prune_history()
  end
end

local function calm_phase_seconds()
  local p = {}
  local ok, prefs = pcall(require, "minimal_prefs")
  if ok and prefs then
    p = prefs.prefs or prefs.defaults or {}
  end
  if calm.phase == "break" then
    return math.max(60, math.floor((tonumber(p.focusBreakMinutes) or 5) * 60))
  end
  return math.max(60, math.floor((tonumber(p.focusPomodoroMinutes) or 25) * 60))
end

local function calm_roll_day()
  local today = os.date("%Y-%m-%d")
  calm.history = type(calm.history) == "table" and calm.history or {}
  if calm.date ~= today then
    if type(calm.date) == "string" and (calm.total_sec or 0) > 0 then
      calm.history[calm.date] = calm.total_sec
    end
    calm.date = today
    calm.total_sec = 0
    calm.edits_today = 0
    calm.runs_today = 0
    calm.longest_focus_sec = 0
    calm.focus_streak_sec = 0
    prune_history()
  end
end

-- Work today counts real editor time: any second with a real project
-- file open (or with a timer running) counts one second. Break time
-- is the only time that does not count.
local _work_timer = nil
local function _in_break()
  if calm.running and calm.phase == "break" then
    return true
  end
  local ok, ch = pcall(require, "minimal_chrome")
  if ok and ch and ch._focus_state and ch._focus_state.active then
    local st = ch._focus_state.pomo
    if st and st.running and st.phase == "break" then
      return true
    end
  end
  return false
end
local function _has_open_file()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.api.nvim_buf_is_valid(b)
      and vim.bo[b].buftype == ""
      and vim.bo[b].filetype ~= "NvimTree"
      and vim.bo[b].filetype ~= "minimal_home"
      and not vim.b[b].is_homescreen
      and not vim.b[b].is_picker
      and vim.api.nvim_buf_get_name(b) ~= ""
    then
      return true
    end
  end
  return false
end
local function work_tick()
  calm_roll_day()
  if _in_break() then
    calm.focus_streak_sec = 0
    return
  end
  if not (_has_open_file() or calm.running) then
    calm.focus_streak_sec = 0
    return
  end
  calm.total_sec = calm.total_sec + 1
  calm.focus_streak_sec = (calm.focus_streak_sec or 0) + 1
  if calm.focus_streak_sec > (calm.longest_focus_sec or 0) then
    calm.longest_focus_sec = calm.focus_streak_sec
  end
  calm.ticks = calm.ticks + 1
  if (calm.ticks % 30) == 0 then
    calm_save()
  end
end
local function _ensure_work_timer()
  if _work_timer then
    return
  end
  _work_timer = (vim.uv or vim.loop).new_timer()
  local cb = vim.schedule_wrap(work_tick)
  pcall(_work_timer.start, _work_timer, 1000, 1000, cb)
end

local function calm_tick()
  if not calm.running then
    return
  end
  calm_roll_day()
  calm.elapsed = calm.elapsed + 1
  if (calm.ticks % 30) == 0 then
    calm_save()
  end
  if calm.elapsed >= calm_phase_seconds() then
    if calm.phase == "work" then
      calm.phase = "break"
      calm.elapsed = 0
      notify("Break time", vim.log.levels.INFO)
    else
      calm.phase = "work"
      calm.elapsed = 0
      notify("Back to work", vim.log.levels.INFO)
    end
    calm_save()
  end
end

local function calm_ensure_timer()
  if calm.timer then
    return
  end
  calm.timer = (vim.uv or vim.loop).new_timer()
  local cb = vim.schedule_wrap(calm_tick)
  pcall(calm.timer.start, calm.timer, 1000, 1000, cb)
end

M.toggle_calm_timer = function()
  calm_roll_day()
  if calm.running then
    calm.running = false
    calm_save()
    notify("Timer off", vim.log.levels.INFO)
  else
    calm.running = true
    calm_ensure_timer()
    calm_save()
    notify(calm.phase == "break" and "Break timer on" or "Timer on", vim.log.levels.INFO)
  end
end

M.reset_calm_timer = function()
  calm.running = false
  calm.elapsed = 0
  calm.phase = "work"
  calm_save()
  notify("Timer reset", vim.log.levels.INFO)
end

M.pause_calm_timer = function()
  if calm.running then
    calm.running = false
    calm_save()
  end
end

local function fmt_duration(sec)
  sec = math.max(0, math.floor(tonumber(sec) or 0))
  local h = math.floor(sec / 3600)
  local m = math.floor((sec % 3600) / 60)
  if h > 0 then
    return string.format("%dh %dm", h, m)
  end
  return string.format("%dm", m)
end

-- Called by the Pomodoro timer (minimal_chrome) so Focus Mode work
-- time counts toward Work today on the home screen.
M.add_daily_seconds = function(n)
  -- Work Tick in this file counts every editor second. This hook only
  -- saves now, so Pomodoro time is kept even if the app closes soon.
  calm_roll_day()
  calm_save()
end

M.daily_total_str = function()
  calm_roll_day()
  if calm.total_sec <= 0 then
    return ""
  end
  return fmt_duration(calm.total_sec)
end

M.daily_stats = function()
  calm_roll_day()
  calm.history = type(calm.history) == "table" and calm.history or {}
  calm.history[calm.date] = calm.total_sec or 0
  local hist_7d = {}
  local now = os.time()
  for d = 6, 0, -1 do
    local key = os.date("%Y-%m-%d", now - d * 86400)
    hist_7d[#hist_7d + 1] = tonumber(calm.history[key]) or 0
  end
  return {
    work = fmt_duration(calm.total_sec or 0),
    work_sec = calm.total_sec or 0,
    edits = calm.edits_today or 0,
    runs = calm.runs_today or 0,
    longest_focus = fmt_duration(calm.longest_focus_sec or 0),
    longest_focus_sec = calm.longest_focus_sec or 0,
    history_7d = hist_7d,
  }
end

M.note_edit = function()
  calm_roll_day()
  calm.edits_today = (calm.edits_today or 0) + 1
end

M.note_run = function()
  calm_roll_day()
  calm.runs_today = (calm.runs_today or 0) + 1
  calm_save()
end

M.calm_state = calm

-- =============================================================================
-- Setup: keys and commands (one place, run once).
-- =============================================================================
M.setup = function()
  if _G._minimal_features_setup then
    return M
  end
  _G._minimal_features_setup = true
  calm_load()
  _ensure_work_timer()
  vim.keymap.set({ "n", "i", "s", "v" }, "<C-S-n>", function()
    M.open_fast_open()
  end, { desc = "Fast Open" })
  for _, lhs in ipairs({ "<Bslash>ff" }) do
    vim.keymap.set("n", lhs, function()
      M.open_fast_open()
    end, { desc = "Fast Open" })
  end
  for _, lhs in ipairs({ "<Bslash>oo" }) do
    vim.keymap.set("n", lhs, function()
      M.open_outline()
    end, { desc = "File Outline" })
  end
  vim.keymap.set({ "n", "i" }, "<F9>", function()
    M.run_current_file()
  end, { desc = "Run Current File" })
  for _, lhs in ipairs({ "<Bslash>rf" }) do
    vim.keymap.set("n", lhs, function()
      M.run_current_file()
    end, { desc = "Run Current File" })
  end
  for _, lhs in ipairs({ "<Bslash>rt" }) do
    vim.keymap.set("n", lhs, function()
      M.run_tests()
    end, { desc = "Run Tests" })
  end
  for _, lhs in ipairs({ "<Bslash>nn" }) do
    vim.keymap.set("n", lhs, function()
      M.toggle_notes()
    end, { desc = "Quick Notes Pad" })
  end
  for _, lhs in ipairs({ "<Bslash>ct" }) do
    vim.keymap.set("n", lhs, function()
      M.toggle_calm_timer()
    end, { desc = "Calm Timer Toggle" })
  end
  vim.api.nvim_create_user_command("FastOpen", function()
    M.open_fast_open()
  end, {})
  vim.api.nvim_create_user_command("Outline", function()
    M.open_outline()
  end, {})
  vim.api.nvim_create_user_command("RunFile", function()
    M.run_current_file()
  end, {})
  vim.api.nvim_create_user_command("RunTests", function()
    M.run_tests()
  end, {})
  vim.api.nvim_create_user_command("QuickNotes", function()
    M.toggle_notes()
  end, {})
  vim.api.nvim_create_user_command("CalmTimer", function()
    M.toggle_calm_timer()
  end, {})
  vim.api.nvim_create_user_command("CalmTimerReset", function()
    M.reset_calm_timer()
  end, {})
  vim.api.nvim_create_autocmd("VimLeavePre", {
    callback = function()
      calm_save()
    end,
  })
  vim.api.nvim_create_autocmd("BufWritePost", {
    callback = function()
      calm_save()
    end,
  })
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    callback = function(args)
      local b = args.buf
      if not b or not vim.api.nvim_buf_is_valid(b) then
        return
      end
      local bt = vim.bo[b].buftype
      local ft = vim.bo[b].filetype
      if bt ~= "" or ft == "NvimTree" or ft == "minimal_home" or vim.b[b].is_homescreen or vim.b[b].is_picker then
        return
      end
      if vim.api.nvim_buf_get_name(b) == "" then
        return
      end
      calm_roll_day()
      calm.edits_today = (calm.edits_today or 0) + 1
    end,
  })
  return M
end

-- Test helpers (used by the headless probe; safe in normal use).
M._test = {
  project_files = project_files,
  filter_files = filter_files,
  fuzzy_score = fuzzy_score,
  collect_symbols = collect_fallback,
  run_command_for = run_command_for,
  snippet_body_for = snippet_body_for,
  notes_file_for = notes_file_for,
  save_notes = save_notes,
  close_notes = close_notes,
  calm_save = calm_save,
  fmt_duration = fmt_duration,
  work_tick = work_tick,
}

return M
