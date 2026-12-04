-- =============================================================================
-- MINIMAL CODE EDITOR - VS CODE & FRESH PRODUCTIVITY PANELS
-- 1. Problems Panel (Ctrl+Shift+M)
-- 2. Quick Git Panel (Ctrl+Shift+G)
-- 3. Upgraded Project Search + Live Preview & Modal Replace (Ctrl+Shift+F)
-- =============================================================================
local M = {}

local function open_target_location(path, lnum, col0, ed)
  vim.schedule(function()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
    if path and path ~= "" and vim.fn.filereadable(path) == 1 then
      pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(path))
    end
    local total = math.max(1, vim.api.nvim_buf_line_count(0))
    local r = math.max(1, math.min(total, tonumber(lnum) or 1))
    local line = vim.api.nvim_buf_get_lines(0, r - 1, r, false)[1] or ""
    local c = math.max(0, math.min(#line, tonumber(col0) or 0))
    pcall(vim.api.nvim_win_set_cursor, 0, { r, c })
    pcall(vim.cmd, "normal! zz")
    pcall(vim.cmd, "startinsert")
  end)
end

-- =============================================================================
-- 1. PROBLEMS PANEL (Ctrl+Shift+M / :Problems)
-- =============================================================================
function M.open_problems(opts)
  opts = opts or {}
  local ui_mod = require("minimal_ui")
  local ed = _G.find_editor_win and _G.find_editor_win() or vim.api.nvim_get_current_win()
  local cur_buf = (ed and vim.api.nvim_win_is_valid(ed)) and vim.api.nvim_win_get_buf(ed) or vim.api.nvim_get_current_buf()
  local cwd = vim.fn.getcwd()

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local f = ui_mod.open_float({
    width = math.min(76, math.max(50, math.floor(ui.width * 0.62))),
    height = math.min(18, math.max(10, math.floor(ui.height * 0.56))),
    title = " Problems ",
    zindex = 55,
  })

  local scope_current = (opts.scope == "file")
  local sev_filter = 0 -- 0=All, 1=Errors, 2=Warnings+
  local sb = nil
  local entries = {}
  local filtered = {}
  local selected = 1
  local scroll_top = 1
  local list_slots = math.max(3, f.height - 2)
  local row_map = {}

  local sev_labels = {
    [vim.diagnostic.severity.ERROR] = { tag = "ERR ", hl = "DiagnosticError" },
    [vim.diagnostic.severity.WARN] = { tag = "WARN", hl = "DiagnosticWarn" },
    [vim.diagnostic.severity.INFO] = { tag = "INFO", hl = "DiagnosticInfo" },
    [vim.diagnostic.severity.HINT] = { tag = "HINT", hl = "DiagnosticHint" },
  }

  local function collect()
    entries = {}
    local target_buf = scope_current and cur_buf or nil
    local raw = vim.diagnostic.get(target_buf)
    for _, d in ipairs(raw or {}) do
      local sev = d.severity or vim.diagnostic.severity.INFO
      local pass_sev = (sev_filter == 0)
        or (sev_filter == 1 and sev == vim.diagnostic.severity.ERROR)
        or (sev_filter == 2 and sev <= vim.diagnostic.severity.WARN)
      if pass_sev and d.bufnr and vim.api.nvim_buf_is_valid(d.bufnr) then
        local path = vim.api.nvim_buf_get_name(d.bufnr)
        if path ~= "" then
          local rel = path
          if cwd ~= "" and path:sub(1, #cwd) == cwd then
            rel = path:sub(#cwd + 2)
          end
          local msg = (d.message or ""):gsub("%s+", " ")
          table.insert(entries, {
            bufnr = d.bufnr,
            path = path,
            rel = rel,
            lnum = (d.lnum or 0) + 1,
            col0 = d.col or 0,
            sev = sev,
            source = d.source or "",
            msg = msg,
          })
        end
      end
    end
    table.sort(entries, function(a, b)
      if a.sev ~= b.sev then return a.sev < b.sev end
      if a.rel ~= b.rel then return a.rel < b.rel end
      return a.lnum < b.lnum
    end)
  end

  local function refilter()
    local q = sb and sb.text:lower() or ""
    filtered = {}
    for _, it in ipairs(entries) do
      if q == ""
        or it.rel:lower():find(q, 1, true)
        or it.msg:lower():find(q, 1, true)
        or it.source:lower():find(q, 1, true)
      then
        table.insert(filtered, it)
      end
    end
    selected = math.max(1, math.min(#filtered, selected))
    scroll_top = 1
  end

  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then return end
    if #filtered > 0 then
      selected = math.max(1, math.min(#filtered, selected))
      if selected < scroll_top then scroll_top = selected end
      if selected > scroll_top + list_slots - 1 then scroll_top = selected - list_slots + 1 end
    end

    local sev_txt = (sev_filter == 1) and "Errors" or ((sev_filter == 2) and "Warn+Err" or "All")
    local scope_txt = scope_current and "File" or "Workspace"
    local right_meta = string.format("%s · %s · %d", scope_txt, sev_txt, #filtered)
    local s_line = sb and sb.get_display_line(" ❯ ", "Filter problems...") or " ❯ ▏"
    local max_s = math.max(16, f.width - vim.fn.strdisplaywidth(right_meta) - 4)
    if vim.fn.strdisplaywidth(s_line) > max_s then
      s_line = vim.fn.strcharpart(s_line, 0, max_s - 2) .. ".."
    end
    local gap = math.max(2, f.width - vim.fn.strdisplaywidth(s_line) - vim.fn.strdisplaywidth(right_meta) - 2)
    local l1 = s_line .. string.rep(" ", gap) .. right_meta

    local lines = { l1, "" }
    local spans = {
      { 1, 0, 5, "FolderPickerSearch" },
      { 1, #s_line + gap, #l1, "Comment" },
    }
    if sb and sb.text == "" then
      table.insert(spans, { 1, 5, #s_line, "Comment" })
    end

    row_map = {}
    if #filtered == 0 then
      local msg = "   No problems"
      table.insert(lines, msg)
      table.insert(spans, { #lines, 0, #msg, "DiagnosticOk" })
    else
      local last_i = math.min(#filtered, scroll_top + list_slots - 1)
      for i = scroll_top, last_i do
        local it = filtered[i]
        local is_sel = (i == selected)
        local sm = sev_labels[it.sev] or sev_labels[vim.diagnostic.severity.INFO]
        local pfx = is_sel and " ▎ " or "   "
        local loc = string.format("%s:%d", it.rel, it.lnum)
        local head = string.format("%s%s %s  ", pfx, sm.tag, loc)
        local body = it.msg
        local line = head .. body
        if vim.fn.strdisplaywidth(line) > f.width - 2 then
          line = vim.fn.strcharpart(line, 0, f.width - 5) .. "..."
        end
        table.insert(lines, line)
        row_map[#lines] = i
        if is_sel then
          table.insert(spans, { #lines, 1, #line, "FolderPickerSelected" })
        else
          table.insert(spans, { #lines, #pfx, #pfx + #sm.tag, sm.hl })
          table.insert(spans, { #lines, #pfx + #sm.tag + 1, #pfx + #sm.tag + 1 + #loc, "Comment" })
        end
      end
    end

    vim.bo[f.buf].modifiable = true
    vim.api.nvim_buf_set_lines(f.buf, 0, -1, false, lines)
    vim.bo[f.buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalProblemsPanel")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end
  end

  sb = _G.make_searchbar("", function()
    refilter()
    render()
  end)
  _G.bind_searchbar_keys(f.buf, sb)

  local function accept()
    local target = filtered[selected]
    f.close()
    if target then
      open_target_location(target.path, target.lnum, target.col0, f.ed)
    end
  end

  local function move(delta)
    if #filtered == 0 then return end
    selected = ((selected - 1 + delta) % #filtered) + 1
    render()
  end

  local modes = { "n", "i", "s", "v" }
  vim.keymap.set(modes, "<Up>", function() move(-1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function() move(-1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function() move(1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function() move(1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<CR>", accept, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Tab>", function()
    scope_current = not scope_current
    collect()
    refilter()
    render()
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<M-s>", function()
    sev_filter = (sev_filter + 1) % 3
    collect()
    refilter()
    render()
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Esc>", f.close, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", f.close, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-S-m>", f.close, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == f.win and row_map[mp.line] then
      selected = row_map[mp.line]
      accept()
    else
      f.close()
    end
  end, { buffer = f.buf, nowait = true })

  collect()
  refilter()
  render()

  M._last_problems = {
    get_items = function() return filtered end,
    toggle_scope = function()
      scope_current = not scope_current
      collect()
      refilter()
      render()
    end,
    close = f.close,
    buf = f.buf,
    win = f.win,
  }
end

-- =============================================================================
-- 2. QUICK GIT PANEL (Ctrl+Shift+G / :GitPanel)
-- =============================================================================
function M.open_git_panel()
  local ui_mod = require("minimal_ui")
  local cwd = vim.fn.getcwd()
  local root_res = vim.fn.systemlist({ "git", "-C", cwd, "rev-parse", "--show-toplevel" })
  if vim.v.shell_error ~= 0 or not root_res or not root_res[1] or root_res[1] == "" then
    vim.notify("Not inside a Git repository", vim.log.levels.INFO)
    return
  end
  local repo_root = vim.trim(root_res[1])

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local total_w = math.min(90, math.max(60, math.floor(ui.width * 0.72)))
  local total_h = math.min(18, math.max(10, math.floor(ui.height * 0.56)))
  local list_w = math.max(26, math.floor(total_w * 0.38))
  local prev_w = total_w - list_w - 3
  local start_row = math.max(1, math.floor((ui.height - total_h) / 2.5))
  local start_col = math.max(1, math.floor((ui.width - total_w) / 2))

  local f = ui_mod.open_float({
    width = list_w,
    height = total_h,
    row = start_row,
    col = start_col,
    title = " Git ",
    zindex = 55,
  })

  -- Preview window beside the list window (clean separate float so selection never clashes)
  local pbuf = vim.api.nvim_create_buf(false, true)
  vim.b[pbuf].is_picker = true
  vim.bo[pbuf].buftype = "nofile"
  vim.bo[pbuf].bufhidden = "wipe"
  local pwin = vim.api.nvim_open_win(pbuf, false, {
    relative = "editor",
    row = start_row,
    col = start_col + list_w + 2,
    width = prev_w,
    height = total_h,
    style = "minimal",
    border = "rounded",
    title = " Diff ",
    title_pos = "center",
    focusable = false,
    zindex = 54,
  })
  vim.wo[pwin].number = false
  vim.wo[pwin].relativenumber = false
  vim.wo[pwin].wrap = false
  vim.wo[pwin].cursorline = false
  vim.wo[pwin].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  pcall(function() vim.wo[pwin].winblend = 6 end)

  local function close_all()
    if pwin and vim.api.nvim_win_is_valid(pwin) then
      pcall(vim.api.nvim_win_close, pwin, true)
    end
    f.close()
  end

  local branch = ""
  local items = {}
  local selected = 1
  local scroll_top = 1
  local list_slots = math.max(3, total_h - 2)
  local row_map = {}

  local function load_status()
    items = {}
    local b_res = vim.fn.systemlist({ "git", "-C", repo_root, "rev-parse", "--abbrev-ref", "HEAD" })
    branch = (b_res and b_res[1]) and vim.trim(b_res[1]) or "HEAD"
    local raw = vim.fn.systemlist({ "git", "-C", repo_root, "status", "--porcelain=v1", "-uall" })
    for _, line in ipairs(raw or {}) do
      if #line >= 4 then
        local xy = line:sub(1, 2)
        local rel = line:sub(4)
        local arrow = rel:find(" -> ", 1, true)
        if arrow then rel = rel:sub(arrow + 4) end
        local staged = (xy:sub(1, 1) ~= " " and xy:sub(1, 1) ~= "?")
        local unstaged = (xy:sub(2, 2) ~= " ")
        table.insert(items, {
          xy = xy,
          rel = rel,
          path = repo_root .. "/" .. rel,
          staged = staged,
          unstaged = unstaged,
          untracked = (xy == "??"),
        })
      end
    end
    selected = math.max(1, math.min(#items, selected))
  end

  local function update_preview()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(pbuf) then return end
    local it = items[selected]
    local plines = {}
    if not it then
      plines = { "", "  Working tree is clean." }
      vim.bo[pbuf].filetype = ""
    elseif it.untracked then
      local ok_r, content = pcall(vim.fn.readfile, it.path, "", total_h)
      plines = (ok_r and type(content) == "table" and #content > 0) and content or { "  (Empty or binary untracked file)" }
      local ft = vim.filetype.match({ filename = it.path, buf = pbuf }) or ""
      vim.bo[pbuf].filetype = ft
    else
      local diff_lines = vim.fn.systemlist({ "git", "-C", repo_root, "diff", "HEAD", "--", it.rel })
      if not diff_lines or #diff_lines == 0 then
        diff_lines = vim.fn.systemlist({ "git", "-C", repo_root, "diff", "--cached", "--", it.rel })
      end
      plines = (diff_lines and #diff_lines > 0) and diff_lines or { "  (No textual diff)" }
      vim.bo[pbuf].filetype = "diff"
    end
    vim.bo[pbuf].modifiable = true
    vim.api.nvim_buf_set_lines(pbuf, 0, -1, false, plines)
    vim.bo[pbuf].modifiable = false
  end

  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then return end
    if #items > 0 then
      selected = math.max(1, math.min(#items, selected))
      if selected < scroll_top then scroll_top = selected end
      if selected > scroll_top + list_slots - 1 then scroll_top = selected - list_slots + 1 end
    end

    local head = string.format("  %s · %d changed", branch, #items)
    local lines = { head, "" }
    local spans = {
      { 1, 0, #head, "Comment" },
    }
    row_map = {}

    if #items == 0 then
      table.insert(lines, "   Clean")
      table.insert(spans, { #lines, 0, -1, "DiagnosticOk" })
    else
      local last_i = math.min(#items, scroll_top + list_slots - 1)
      for i = scroll_top, last_i do
        local it = items[i]
        local is_sel = (i == selected)
        local pfx = is_sel and " ▎ " or "   "
        local st_hl = it.untracked and "DiagnosticInfo" or (it.staged and "DiagnosticOk" or "DiagnosticWarn")
        local txt = string.format("%s%s %s", pfx, it.xy, it.rel)
        if vim.fn.strdisplaywidth(txt) > list_w - 2 then
          txt = vim.fn.strcharpart(txt, 0, list_w - 5) .. "..."
        end
        table.insert(lines, txt)
        row_map[#lines] = i
        if is_sel then
          table.insert(spans, { #lines, 1, #txt, "FolderPickerSelected" })
        else
          table.insert(spans, { #lines, #pfx, #pfx + 2, st_hl })
        end
      end
    end

    vim.bo[f.buf].modifiable = true
    vim.api.nvim_buf_set_lines(f.buf, 0, -1, false, lines)
    vim.bo[f.buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalGitPanel")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end

    update_preview()
  end

  local function move(delta)
    if #items == 0 then return end
    selected = ((selected - 1 + delta) % #items) + 1
    render()
  end

  local modes = { "n", "i", "s", "v" }
  vim.keymap.set(modes, "<Up>", function() move(-1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "k", function() move(-1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function() move(1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "j", function() move(1) end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "s", function()
    local it = items[selected]
    if not it then return end
    if it.staged and not it.unstaged then
      vim.fn.system({ "git", "-C", repo_root, "reset", "HEAD", "--", it.rel })
    else
      vim.fn.system({ "git", "-C", repo_root, "add", "--", it.rel })
    end
    load_status()
    render()
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "r", function()
    local it = items[selected]
    if not it then return end
    close_all()
    ui_mod.confirm({
      title = "Discard Changes",
      message = "Discard changes in '" .. it.rel .. "'?",
      choices = {
        { label = "Discard", key = "y", hl = "DiagnosticError" },
        { label = "Cancel", key = "n", hl = "Comment" },
      },
    }, function(idx)
      if idx == 1 then
        if it.untracked then
          pcall(vim.fn.delete, it.path)
        else
          vim.fn.system({ "git", "-C", repo_root, "checkout", "--", it.rel })
        end
        vim.cmd("checktime")
        vim.notify("Discarded changes: " .. it.rel, vim.log.levels.INFO)
      end
    end)
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "c", function()
    close_all()
    vim.ui.input({ prompt = "Git Commit Message" }, function(msg)
      if not msg or vim.trim(msg) == "" then return end
      local out = vim.fn.system({ "git", "-C", repo_root, "commit", "-m", vim.trim(msg) })
      if vim.v.shell_error == 0 then
        vim.notify("Committed: " .. vim.trim(msg), vim.log.levels.INFO)
      else
        vim.notify("Commit failed: " .. vim.trim(out or ""), vim.log.levels.WARN)
      end
    end)
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "R", function()
    load_status()
    render()
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "<CR>", function()
    local it = items[selected]
    close_all()
    if it then open_target_location(it.path, 1, 0, f.ed) end
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "<Esc>", close_all, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", close_all, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-S-g>", close_all, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == f.win and row_map[mp.line] then
      selected = row_map[mp.line]
      render()
    elseif ok_m and mp and mp.winid ~= pwin and mp.winid ~= f.win then
      close_all()
    end
  end, { buffer = f.buf, nowait = true })

  load_status()
  render()

  M._last_git = {
    get_items = function() return items end,
    get_branch = function() return branch end,
    close = close_all,
    buf = f.buf,
    win = f.win,
    pwin = pwin,
  }
end

-- =============================================================================
-- 3. PROJECT SEARCH + LIVE FILE PREVIEW & MODAL REPLACE (Ctrl+Shift+F)
-- =============================================================================
function M.open_project_search(initial_query)
  local ui_mod = require("minimal_ui")
  local cwd = vim.fn.getcwd()
  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local total_w = math.min(94, math.max(60, math.floor(ui.width * 0.74)))
  local total_h = math.min(18, math.max(10, math.floor(ui.height * 0.56)))
  local list_w = math.max(30, math.floor(total_w * 0.48))
  local prev_w = total_w - list_w - 3
  local start_row = math.max(1, math.floor((ui.height - total_h) / 2.5))
  local start_col = math.max(1, math.floor((ui.width - total_w) / 2))

  local active_proc = nil
  local search_timer = nil

  local pbuf = vim.api.nvim_create_buf(false, true)
  vim.b[pbuf].is_picker = true
  vim.bo[pbuf].buftype = "nofile"
  vim.bo[pbuf].bufhidden = "wipe"

  local pwin = vim.api.nvim_open_win(pbuf, false, {
    relative = "editor",
    row = start_row,
    col = start_col + list_w + 2,
    width = prev_w,
    height = total_h,
    style = "minimal",
    border = "rounded",
    title = " Preview ",
    title_pos = "center",
    focusable = false,
    zindex = 54,
  })
  vim.wo[pwin].number = true
  vim.wo[pwin].relativenumber = false
  vim.wo[pwin].signcolumn = "no"
  vim.wo[pwin].wrap = false
  vim.wo[pwin].cursorline = false
  vim.wo[pwin].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  pcall(function() vim.wo[pwin].winblend = 6 end)

  local f = ui_mod.open_float({
    width = list_w,
    height = total_h,
    row = start_row,
    col = start_col,
    title = " Search ",
    zindex = 55,
    on_close = function()
      if search_timer then
        pcall(function() search_timer:stop(); if not search_timer:is_closing() then search_timer:close() end end)
        search_timer = nil
      end
      if active_proc then
        pcall(function() active_proc:kill(15) end)
        active_proc = nil
      end
      if pwin and vim.api.nvim_win_is_valid(pwin) then
        pcall(vim.api.nvim_win_close, pwin, true)
      end
    end,
  })

  local sb = nil
  local results = {}
  local selected = 1
  local scroll_top = 1
  local list_slots = math.max(3, total_h - 2)
  local is_searching = false
  local seq = 0
  local row_map = {}

  local function update_preview()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(pbuf) then return end
    local it = results[selected]
    local ns = vim.api.nvim_create_namespace("MinimalSearchPreview")
    if not it or vim.fn.filereadable(it.path) ~= 1 then
      vim.bo[pbuf].filetype = ""
      vim.bo[pbuf].modifiable = true
      vim.api.nvim_buf_set_lines(pbuf, 0, -1, false, { "", "  Select a match to preview." })
      vim.bo[pbuf].modifiable = false
      vim.api.nvim_buf_clear_namespace(pbuf, ns, 0, -1)
      return
    end
    local ok_r, lines = pcall(vim.fn.readfile, it.path, "", math.min(500, it.lnum + 40))
    if not ok_r or type(lines) ~= "table" then lines = {} end
    local start_l = math.max(1, it.lnum - math.floor(total_h / 2) + 2)
    local end_l = math.min(#lines, start_l + total_h - 1)
    local slice = {}
    for ln = start_l, end_l do
      table.insert(slice, lines[ln] or "")
    end
    local ft = vim.filetype.match({ filename = it.path, buf = pbuf }) or ""
    vim.bo[pbuf].filetype = ft
    vim.bo[pbuf].modifiable = true
    vim.api.nvim_buf_set_lines(pbuf, 0, -1, false, slice)
    vim.bo[pbuf].modifiable = false
    vim.api.nvim_buf_clear_namespace(pbuf, ns, 0, -1)
    local hl_row = it.lnum - start_l
    if hl_row >= 0 and hl_row < #slice then
      pcall(vim.api.nvim_buf_add_highlight, pbuf, ns, "FolderPickerSelected", hl_row, 0, -1)
    end
  end

  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then return end
    if #results > 0 then
      selected = math.max(1, math.min(#results, selected))
      if selected < scroll_top then scroll_top = selected end
      if selected > scroll_top + list_slots - 1 then scroll_top = selected - list_slots + 1 end
    end

    local status_tag = is_searching and "..." or tostring(#results)
    local s_line = sb and sb.get_display_line(" ❯ ", "Search workspace...") or " ❯ ▏"
    local max_s = math.max(14, list_w - #status_tag - 4)
    if vim.fn.strdisplaywidth(s_line) > max_s then
      s_line = vim.fn.strcharpart(s_line, 0, max_s - 2) .. ".."
    end
    local gap = math.max(2, list_w - vim.fn.strdisplaywidth(s_line) - #status_tag - 2)
    local l1 = s_line .. string.rep(" ", gap) .. status_tag
    local lines = { l1, "" }
    local spans = {
      { 1, 0, 5, "FolderPickerSearch" },
      { 1, #s_line + gap, #l1, "Comment" },
    }
    if sb and sb.text == "" then
      table.insert(spans, { 1, 5, #s_line, "Comment" })
    end

    row_map = {}
    if #results == 0 then
      local msg = (sb and #sb.text >= 2 and not is_searching) and "   No matches" or "   Type 2+ chars..."
      table.insert(lines, msg)
      table.insert(spans, { #lines, 0, #msg, "Comment" })
    else
      local last_i = math.min(#results, scroll_top + list_slots - 1)
      for i = scroll_top, last_i do
        local it = results[i]
        local is_sel = (i == selected)
        local pfx = is_sel and " ▎ " or "   "
        local loc = string.format("%s:%d", it.rel, it.lnum)
        local row_txt = string.format("%s%s  %s", pfx, loc, it.text)
        if vim.fn.strdisplaywidth(row_txt) > list_w - 2 then
          row_txt = vim.fn.strcharpart(row_txt, 0, list_w - 5) .. "..."
        end
        table.insert(lines, row_txt)
        row_map[#lines] = i
        if is_sel then
          table.insert(spans, { #lines, 1, #row_txt, "FolderPickerSelected" })
        else
          table.insert(spans, { #lines, #pfx, #pfx + #loc, "FolderPickerSearch" })
        end
      end
    end

    vim.bo[f.buf].modifiable = true
    vim.api.nvim_buf_set_lines(f.buf, 0, -1, false, lines)
    vim.bo[f.buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalProjectSearch")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end

    update_preview()
  end

  local function cancel_pending()
    if search_timer then
      pcall(function() search_timer:stop(); if not search_timer:is_closing() then search_timer:close() end end)
      search_timer = nil
    end
    if active_proc then
      pcall(function() active_proc:kill(15) end)
      active_proc = nil
    end
  end

  local function run_query()
    cancel_pending()
    results = {}
    selected = 1
    scroll_top = 1
    seq = seq + 1
    local my_seq = seq
    local q = sb and sb.text or ""
    if #q < 2 then
      is_searching = false
      render()
      return
    end
    is_searching = true
    render()

    search_timer = vim.defer_fn(function()
      search_timer = nil
      if my_seq ~= seq or f.is_closed() then return end
      local cmd
      if vim.fn.executable("rg") == 1 then
        cmd = {
          "rg", "--vimgrep", "--smart-case", "--max-columns", "160", "-m", "150",
          "-g", "!.git", "-g", "!node_modules", "-g", "!.cache", "-g", "!target", "-g", "!dist", "-g", "!build", "-g", "!.venv",
          q, cwd,
        }
      else
        cmd = { "grep", "-rnI", "--exclude-dir=.git", "--exclude-dir=node_modules", "--max-count=150", q, cwd }
      end

      active_proc = vim.system(cmd, { text = true }, function(obj)
        vim.schedule(function()
          active_proc = nil
          if my_seq ~= seq or f.is_closed() then return end
          is_searching = false
          local parsed = {}
          if obj and obj.stdout then
            for line in obj.stdout:gmatch("[^\r\n]+") do
              local p, lnum, col, txt = line:match("^(.+):(%d+):(%d+):(.*)$")
              if not p then
                p, lnum, txt = line:match("^(.+):(%d+):(.*)$")
                col = "1"
              end
              if p and lnum then
                local rel = p
                if p:sub(1, #cwd) == cwd then rel = p:sub(#cwd + 2) end
                table.insert(parsed, {
                  path = p,
                  rel = rel,
                  lnum = tonumber(lnum) or 1,
                  col0 = math.max(0, (tonumber(col) or 1) - 1),
                  text = vim.trim(txt or ""),
                })
                if #parsed >= 200 then break end
              end
            end
          end
          results = parsed
          render()
        end)
      end)
    end, 75)
  end

  sb = _G.make_searchbar(initial_query or "", run_query)
  _G.bind_searchbar_keys(f.buf, sb)

  local function move(delta)
    if #results == 0 then return end
    selected = ((selected - 1 + delta) % #results) + 1
    render()
  end

  local function open_sel()
    local it = results[selected]
    f.close()
    if it then open_target_location(it.path, it.lnum, it.col0, f.ed) end
  end

  local modes = { "n", "i", "s", "v" }
  vim.keymap.set(modes, "<Up>", function() move(-1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function() move(-1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function() move(1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function() move(1) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<CR>", open_sel, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Esc>", f.close, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", f.close, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == f.win and row_map[mp.line] then
      selected = row_map[mp.line]
      open_sel()
    elseif ok_m and mp and mp.winid ~= pwin and mp.winid ~= f.win then
      f.close()
    end
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "<C-r>", function()
    local q = sb and sb.text or ""
    if #q < 1 or #results == 0 then
      vim.notify("Enter query with matches before replacing", vim.log.levels.INFO)
      return
    end
    local snapshot = vim.deepcopy(results)
    f.close()
    vim.ui.input({ prompt = string.format("Replace '%s' across %d matches with", q, #snapshot) }, function(rep)
      if not rep then return end
      local file_map = {}
      local file_count = 0
      for _, r in ipairs(snapshot) do
        if not file_map[r.path] then
          file_map[r.path] = true
          file_count = file_count + 1
        end
      end
      ui_mod.confirm({
        title = "Confirm Replace in Project",
        message = string.format("Replace '%s' -> '%s' across %d files?", q, rep, file_count),
        choices = {
          { label = "Replace All", key = "y", hl = "DiagnosticWarn" },
          { label = "Cancel", key = "n", hl = "Comment" },
        },
      }, function(idx)
        if idx ~= 1 then return end
        local esc_q = q:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        local esc_r = rep:gsub("%%", "%%%%")
        local total_reps = 0
        for fpath in pairs(file_map) do
          local rf = io.open(fpath, "r")
          if rf then
            local content = rf:read("*a")
            rf:close()
            if content then
              local updated, n = content:gsub(esc_q, esc_r)
              if n and n > 0 then
                local wf = io.open(fpath, "w")
                if wf then
                  wf:write(updated)
                  wf:close()
                  total_reps = total_reps + n
                end
              end
            end
          end
        end
        vim.cmd("checktime")
        vim.notify(string.format("Replaced %d occurrences across %d files", total_reps, file_count), vim.log.levels.INFO)
      end)
    end)
  end, { buffer = f.buf, nowait = true })

  if initial_query and #initial_query >= 2 then
    run_query()
  else
    render()
  end

  M._last_search = {
    set_query = function(q) if sb then sb.set_text(q or "") end end,
    get_results = function() return results end,
    close = f.close,
    buf = f.buf,
    win = f.win,
    pwin = pwin,
  }
end

-- =============================================================================
-- 4. SLIM FONT FAMILY PICKER (appearance details live in minimal_settings.lua)
-- =============================================================================
function M.open_font_family_picker()
  local all_fonts = _G.FontEngine and _G.FontEngine.get_installed_fonts() or { "CaskaydiaCove Nerd Font" }
  local cfg = _G.FontEngine and _G.FontEngine.get_config() or { editor = { family = "CaskaydiaCove Nerd Font" } }
  local cur_fam = cfg.editor and cfg.editor.family or "CaskaydiaCove Nerd Font"

  vim.ui.select(all_fonts, {
    prompt = "Select Font Family (Current: " .. cur_fam .. ")",
  }, function(choice)
    if choice and _G.FontEngine then
      local c = _G.FontEngine.get_config()
      c.editor.family = choice
      c.family = choice
      _G.FontEngine.save_config(c)
      _G.FontEngine.apply_config(c)
      vim.notify("Font set to " .. choice, vim.log.levels.INFO)
    end
  end)
end

return M
