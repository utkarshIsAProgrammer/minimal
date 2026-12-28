-- =============================================================================
-- MINIMAL CODE EDITOR - VS CODE & FRESH PRODUCTIVITY PANELS
-- 1. Problems Panel (Ctrl+Shift+M)
-- 2. Quick Git Panel (Ctrl+Shift+G)
-- 3. Upgraded Project Search + Live Preview & Modal Replace (Ctrl+Shift+F)
-- =============================================================================
local M = {}

local core_utils = require("minimal_core_utils")
local minimal_themes = require("minimal_themes")
local minimal_ui_state = require("minimal_ui_state")
local function get_keys()
  return require("minimal_keys")
end
local minimal_prefs = require("minimal_prefs")

local find_editor_win = core_utils.find_editor_win
local safe_getcwd = core_utils.safe_getcwd
local safe_autocmd = core_utils.safe_autocmd

-- Lazy requires to avoid circular dependency (chrome <-> panels <-> pickers)
local function get_chrome()
  return require("minimal_chrome")
end
local function get_pickers()
  return require("minimal_pickers")
end
-- minimal_keys is lazy: eager require here deadlocks keys<->panels circular load (all shortcuts dead)

local set_buf_lines_diff = core_utils.set_buf_lines_diff

-- Module-level TODO patterns used by both the todo panel and editor highlights
-- Only CAPITALIZED terms are highlighted (e.g., TODO, FIXME, HACK — not "todo" or "fixme")
M.TODO_PATTERNS = core_utils.TODO_PATTERNS

local todo_ns = vim.api.nvim_create_namespace("MinimalTodoHighlights")
local todo_win_ids = {}

local function setup_todo_hls()
  for _, tp in ipairs(M.TODO_PATTERNS) do
    pcall(vim.api.nvim_set_hl, 0, tp.hl, { fg = tp.fg, bg = tp.bg, bold = true, blend = 0 })
  end
end

M.clear_todo_highlights = function()
  for win, ids in pairs(todo_win_ids) do
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_call(win, function()
        for _, id in ipairs(ids) do
          pcall(vim.matchdelete, id)
        end
      end)
    end
  end
  todo_win_ids = {}
end

M.apply_todo_highlights = function()
  setup_todo_hls()
  M.clear_todo_highlights()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(win) then
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "" then
        local ids = {}
        vim.api.nvim_win_call(win, function()
          for _, tp in ipairs(M.TODO_PATTERNS) do
            local mid = vim.fn.matchadd(tp.hl, tp.pat)
            table.insert(ids, mid)
          end
        end)
        todo_win_ids[win] = ids
      end
    end
  end
end

local function open_target_split(path, lnum, col0, ed)
  vim.schedule(function()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
    if path and path ~= "" and vim.fn.filereadable(path) == 1 then
      pcall(vim.cmd, "silent! rightbelow vsplit " .. vim.fn.fnameescape(path))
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
  local ed = find_editor_win and find_editor_win() or vim.api.nvim_get_current_win()
  local cur_buf = (ed and vim.api.nvim_win_is_valid(ed)) and vim.api.nvim_win_get_buf(ed)
    or vim.api.nvim_get_current_buf()
  local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()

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
  local list_slots = math.max(3, f.height - 6)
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
      if a.sev ~= b.sev then
        return a.sev < b.sev
      end
      if a.rel ~= b.rel then
        return a.rel < b.rel
      end
      return a.lnum < b.lnum
    end)
  end

  local function refilter()
    local q = sb and sb.text:lower() or ""
    filtered = {}
    for _, it in ipairs(entries) do
      if
        q == ""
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

  local _wrap_cache = {}
  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then
      return
    end
    if #filtered > 0 then
      selected = math.max(1, math.min(#filtered, selected))
      if selected < scroll_top then
        scroll_top = selected
      end
      if selected > scroll_top + list_slots - 1 then
        scroll_top = selected - list_slots + 1
      end
    end

    local sev_txt = (sev_filter == 1) and "Errors" or ((sev_filter == 2) and "Warn+Err" or "All")
    local scope_txt = scope_current and "File" or "Project"
    local right_meta = string.format("%s · %s · %d", scope_txt, sev_txt, #filtered)
    local prompt = "  / "
    local s_line = sb and sb.get_display_line(prompt, "Filter problems...") or (prompt .. "▏")
    local max_s = math.max(16, f.width - vim.fn.strdisplaywidth(right_meta) - 6)
    if vim.fn.strdisplaywidth(s_line) > max_s then
      s_line = vim.fn.strcharpart(s_line, 0, max_s - 1) .. "…"
    end
    local gap = math.max(2, f.width - 2 - vim.fn.strdisplaywidth(s_line) - vim.fn.strdisplaywidth(right_meta))
    local l1 = s_line .. string.rep(" ", gap) .. right_meta .. "  "
    local rule = "  " .. string.rep("─", math.max(10, f.width - 4))

    local lines = { "", l1, rule, "" }
    local spans = {
      { 2, 0, #prompt, "FolderPickerSearch" },
      { 2, #l1 - #right_meta - 2, #l1, "MinimalMenuSection" },
      { 3, 0, #rule, "MinimalMenuRule" },
    }
    if sb and sb.text == "" then
      table.insert(spans, { 2, #prompt, #s_line, "Comment" })
    end

    row_map = {}
    if #filtered == 0 then
      local msg = "   No problems"
      table.insert(lines, msg)
      table.insert(spans, { #lines, 0, #msg, "DiagnosticOk" })
    else
      local max_w = math.max(24, f.width - 2)
      local function wrap_problem(head, body)
        local cache_key = max_w .. "\0" .. head .. "\0" .. tostring(body)
        local cached_wrap = _wrap_cache[cache_key]
        if cached_wrap then
          return cached_wrap
        end
        local full = head .. body
        if vim.fn.strdisplaywidth(full) <= max_w then
          local single = { full }
          _wrap_cache[cache_key] = single
          return single
        end
        local cont_pad = string.rep(" ", math.min(10, vim.fn.strdisplaywidth(head)))
        local res = {}
        local cur = head
        for word in tostring(body or ""):gmatch("%S+") do
          local sep = (cur == head or cur == cont_pad) and "" or " "
          local cand = cur .. sep .. word
          if vim.fn.strdisplaywidth(cand) <= max_w then
            cur = cand
          else
            if cur ~= head and cur ~= cont_pad then
              table.insert(res, cur)
              cur = cont_pad .. word
            else
              cur = cur .. sep .. word
            end
            while vim.fn.strdisplaywidth(cur) > max_w do
              local chunk = vim.fn.strcharpart(cur, 0, max_w)
              if chunk == "" then
                break
              end
              table.insert(res, chunk)
              cur = cont_pad .. cur:sub(#chunk + 1)
            end
          end
        end
        if cur ~= cont_pad and cur ~= "" then
          table.insert(res, cur)
        end
        local wrapped_res = #res > 0 and res or { full }
        _wrap_cache[cache_key] = wrapped_res
        return wrapped_res
      end

      -- Build wrapped line blocks starting from scroll_top, ensuring selected is visible
      local function render_item(i)
        local it = filtered[i]
        local is_sel = (i == selected)
        local sm = sev_labels[it.sev] or sev_labels[vim.diagnostic.severity.INFO]
        local pfx = "   "
        local loc = string.format("%s:%d", it.rel, it.lnum)
        local head = string.format("%s%s %s  ", pfx, sm.tag, loc)
        local wrapped = wrap_problem(head, it.msg)
        return wrapped, is_sel, pfx, sm, loc
      end

      while selected > scroll_top do
        local rows_needed = 0
        for j = scroll_top, selected do
          rows_needed = rows_needed + #render_item(j)
          if rows_needed > list_slots then
            break
          end
        end
        if rows_needed <= list_slots then
          break
        end
        scroll_top = scroll_top + 1
      end

      local used_rows = 0
      local last_i = math.min(#filtered, scroll_top + list_slots - 1)
      for i = scroll_top, last_i do
        local wrapped, is_sel, pfx, sm, loc = render_item(i)
        if used_rows > 0 and used_rows + #wrapped > list_slots then
          break
        end
        for wi, wline in ipairs(wrapped) do
          table.insert(lines, wline)
          row_map[#lines] = i
          used_rows = used_rows + 1
          if is_sel then
            local pad_r = math.max(0, f.width - 2 - vim.fn.strdisplaywidth(wline))
            lines[#lines] = wline .. string.rep(" ", pad_r)
            table.insert(spans, { #lines, 2, #lines[#lines], "MinimalMenuSelBg" })
            if wi == 1 then
              table.insert(spans, { #lines, #pfx, math.min(#lines[#lines], #pfx + #sm.tag), sm.hl })
            end
          elseif wi == 1 then
            table.insert(spans, { #lines, #pfx, #pfx + #sm.tag, sm.hl })
            table.insert(spans, { #lines, #pfx + #sm.tag + 1, #pfx + #sm.tag + 1 + #loc, "Comment" })
          end
          if used_rows >= list_slots then
            break
          end
        end
        if used_rows >= list_slots then
          break
        end
      end
    end

    table.insert(lines, "")
    local hint = "  Enter jump  ·  Tab scope  ·  Alt+S filter  ·  Esc close"
    if vim.fn.strdisplaywidth(hint) > f.width - 2 then
      hint = "  Enter jump  ·  Tab scope  ·  Esc close"
    end
    table.insert(lines, hint)
    table.insert(spans, { #lines, 0, #hint, "Comment" })

    vim.bo[f.buf].modifiable = true
    set_buf_lines_diff(f.buf, lines)
    vim.bo[f.buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalProblemsPanel")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end
  end
  M._ship_check_refresh = render

  sb = get_pickers().make_searchbar("", function(_, cursor_only)
    if not cursor_only then
      refilter()
    end
    render()
  end)
  get_pickers().bind_searchbar_keys(f.buf, sb)

  local function accept()
    local target = filtered[selected]
    f.close()
    if target then
      open_target_location(target.path, target.lnum, target.col0, f.ed)
    end
  end

  local function accept_split()
    local target = filtered[selected]
    f.close()
    if target then
      open_target_split(target.path, target.lnum, target.col0, f.ed)
    end
  end

  local function refresh()
    collect()
    refilter()
    render()
  end

  local function move(delta)
    if #filtered == 0 then
      return
    end
    selected = ((selected - 1 + delta) % #filtered) + 1
    render()
  end

  local modes = { "n", "i", "s", "v", "x" }
  vim.keymap.set(modes, "<Up>", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<CR>", accept, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-S-CR>", accept_split, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<M-CR>", accept_split, { buffer = f.buf, nowait = true })
  vim.keymap.set({ "n", "v" }, "[[", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set({ "n", "v" }, "]]", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<M-r>", refresh, { buffer = f.buf, nowait = true })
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
  vim.keymap.set(modes, "<ScrollWheelUp>", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelLeft>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelRight>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<PageUp>", function()
    move(-math.max(1, list_slots))
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<PageDown>", function()
    move(math.max(1, list_slots))
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == f.win and row_map[mp.line] then
      selected = row_map[mp.line]
      accept()
    else
      f.close()
    end
  end, { buffer = f.buf, nowait = true })

  local diag_au_id = vim.api.nvim_create_autocmd("DiagnosticChanged", {
    pattern = "*",
    callback = function()
      if f.is_closed() then
        return true
      end
      vim.schedule(refresh)
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = f.buf,
    once = true,
    callback = function()
      pcall(vim.api.nvim_del_autocmd, diag_au_id)
    end,
  })

  collect()
  refilter()
  render()

  M._last_problems = {
    refresh = refresh,
    get_items = function()
      return filtered
    end,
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
  local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local git_marker = vim.fs.find(".git", { path = cwd, upward = true })[1]
  if not git_marker or git_marker == "" then
    vim.notify("Not a Git folder", vim.log.levels.INFO)
    return
  end
  local repo_root = vim.fs.dirname(git_marker)

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local avail_w = math.max(48, (ui.width or 120) - 4)
  local total_w = math.min(avail_w, math.max(math.min(76, avail_w), math.floor((ui.width or 120) * 0.90)))
  local total_h = math.max(14, math.min((ui.height or 40) - 4, math.floor((ui.height or 40) * 0.84)))
  local list_w = math.max(24, math.min(46, math.floor(total_w * 0.34)))
  local prev_w = math.max(20, total_w - list_w - 3)
  local start_row = math.max(1, math.floor(((ui.height or 40) - total_h - 2) / 2))
  local start_col = math.max(1, math.floor(((ui.width or 120) - total_w) / 2))

  local pwin = nil
  local _diff_timer = nil
  local function stop_diff_timer()
    if _diff_timer then
      pcall(function()
        _diff_timer:stop()
        if not _diff_timer:is_closing() then
          _diff_timer:close()
        end
      end)
      _diff_timer = nil
    end
  end

  local f = ui_mod.open_float({
    width = list_w,
    height = total_h,
    row = start_row,
    col = start_col,
    title = " Git ",
    zindex = 55,
    on_close = function()
      stop_diff_timer()
      if pwin and vim.api.nvim_win_is_valid(pwin) then
        pcall(vim.api.nvim_win_close, pwin, true)
      end
    end,
  })

  -- Preview window beside the list window (focusable & scrollable for reading diffs)
  local pbuf = vim.api.nvim_create_buf(false, true)
  vim.b[pbuf].is_picker = true
  vim.bo[pbuf].buftype = "nofile"
  vim.bo[pbuf].bufhidden = "wipe"
  local pwin_col = start_col + list_w + 2
  pwin = vim.api.nvim_open_win(pbuf, false, {
    relative = "editor",
    row = start_row,
    col = pwin_col,
    width = prev_w,
    height = total_h,
    style = "minimal",
    border = "rounded",
    title = " Diff ",
    title_pos = "center",
    focusable = true,
    zindex = 54,
  })
  if f.set_partner_win then f.set_partner_win(pwin) end
  vim.wo[pwin].number = false
  vim.wo[pwin].relativenumber = false
  vim.wo[pwin].wrap = false
  vim.wo[pwin].linebreak = false
  vim.wo[pwin].foldenable = false
  vim.wo[pwin].spell = false
  vim.wo[pwin].cursorline = false
  vim.wo[pwin].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  if get_chrome().style_minimal_float_win then
    get_chrome().style_minimal_float_win(pwin, { animate = false })
  else
    pcall(function()
      vim.wo[pwin].winblend = 6
    end)
  end

  local function close_all()
    if pwin and vim.api.nvim_win_is_valid(pwin) then
      pcall(vim.api.nvim_win_close, pwin, true)
    end
    f.close()
  end

  local function update_focus_borders()
    if f.win and vim.api.nvim_win_is_valid(f.win) then
      vim.wo[f.win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
    end
    if pwin and vim.api.nvim_win_is_valid(pwin) then
      vim.wo[pwin].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
    end
  end

  vim.api.nvim_create_autocmd("WinEnter", {
    buffer = f.buf,
    callback = update_focus_borders,
  })
  vim.api.nvim_create_autocmd("WinEnter", {
    buffer = pbuf,
    callback = update_focus_borders,
  })
  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = pbuf,
    callback = function()
      vim.schedule(function()
        if f.is_closed() then return end
        local cur = vim.api.nvim_get_current_win()
        if cur ~= f.win and cur ~= pwin then
          close_all()
        end
      end)
    end,
  })

  local branch = ""
  local items = {}
  local selected = 1
  local scroll_top = 1
  local list_slots = math.max(3, total_h - 6)
  local row_map = {}
  local force_commits = false
  local showing_commits = false

  local _last_diff_title = nil
  local function update_diff_title(top_l, total_l)
    if not pwin or not vim.api.nvim_win_is_valid(pwin) then return end
    local wh = math.max(1, vim.api.nvim_win_get_height(pwin))
    local title_s
    if total_l > wh then
      local bot_l = math.min(total_l, top_l + wh - 1)
      title_s = string.format(" Diff · %d-%d/%d ", top_l, bot_l, total_l)
    else
      title_s = " Diff "
    end
    if title_s == _last_diff_title then return end
    _last_diff_title = title_s
    pcall(vim.api.nvim_win_set_config, pwin, { title = title_s, title_pos = "center" })
  end

  local _status_seq = 0
  local _loading_status = true
  local render

  local function load_status()
    _status_seq = _status_seq + 1
    local my_seq = _status_seq
    _loading_status = true

    local function apply_raw_status(b_out, raw_lines)
      if my_seq ~= _status_seq or f.is_closed() then return end
      _loading_status = false
      if b_out and b_out ~= "" then branch = vim.trim(b_out) end
      if branch == "" then branch = "HEAD" end
      local next_items = {}
      if not force_commits then
        for _, line in ipairs(raw_lines or {}) do
          if #line >= 4 then
            local xy = line:sub(1, 2)
            local rel = line:sub(4)
            local arrow = rel:find(" -> ", 1, true)
            if arrow then
              rel = rel:sub(arrow + 4)
            end
            local staged = (xy:sub(1, 1) ~= " " and xy:sub(1, 1) ~= "?")
            local unstaged = (xy:sub(2, 2) ~= " ")
            table.insert(next_items, {
              xy = xy,
              rel = rel,
              path = repo_root .. "/" .. rel,
              staged = staged,
              unstaged = unstaged,
              untracked = (xy == "??"),
            })
          end
        end
      end
      showing_commits = (force_commits or #next_items == 0)
      if showing_commits then
        vim.system({ "git", "-C", repo_root, "log", "-n", "20", "--format=%h %s" }, { text = true }, function(lobj)
          vim.schedule(function()
            if my_seq ~= _status_seq or f.is_closed() then return end
            local commits = {}
            for ln in (lobj.stdout or ""):gmatch("[^\r\n]+") do
              local sha, subj = ln:match("^(%S+)%s+(.*)$")
              if sha then
                table.insert(commits, { xy = sha, rel = subj, commit_sha = sha })
              end
            end
            items = commits
            selected = math.max(1, math.min(#items, selected))
            render()
          end)
        end)
        return
      end
      items = next_items
      selected = math.max(1, math.min(#items, selected))
      render()
    end

    if vim.system then
      vim.system({ "git", "-C", repo_root, "rev-parse", "--abbrev-ref", "HEAD" }, { text = true }, function(bobj)
        local b_txt = (bobj.code == 0 and bobj.stdout) or "HEAD"
        if force_commits then
          vim.schedule(function() apply_raw_status(b_txt, {}) end)
          return
        end
        vim.system({ "git", "-C", repo_root, "status", "--porcelain=v1", "-unormal" }, { text = true }, function(sobj)
          local lines_out = {}
          if sobj.code == 0 and sobj.stdout then
            for ln in sobj.stdout:gmatch("[^\r\n]+") do
              lines_out[#lines_out + 1] = ln
            end
          end
          vim.schedule(function() apply_raw_status(b_txt, lines_out) end)
        end)
      end)
    else
      local b_res = vim.fn.systemlist({ "git", "-C", repo_root, "rev-parse", "--abbrev-ref", "HEAD" })
      local raw = force_commits and {} or vim.fn.systemlist({ "git", "-C", repo_root, "status", "--porcelain=v1", "-unormal" })
      apply_raw_status(b_res and b_res[1] or "HEAD", raw)
    end
  end

  local _git_diff_cache = {}
  local _git_diff_seq = 0
  local _diff_ns = vim.api.nvim_create_namespace("MinimalFastDiffHL")
  local MAX_DIFF_LINES = 1500
  local function update_preview()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(pbuf) then
      return
    end
    stop_diff_timer()
    local it = items[selected]
    local plines = {}
    if not it then
      plines = { "", _loading_status and "  Loading Git status..." or "  Working tree is clean (no commits yet)." }
      vim.bo[pbuf].filetype = ""
      vim.bo[pbuf].modifiable = true
      set_buf_lines_diff(pbuf, plines)
      vim.bo[pbuf].modifiable = false
      vim.api.nvim_buf_clear_namespace(pbuf, _diff_ns, 0, -1)
      update_diff_title(1, #plines)
      return
    elseif it.untracked then
      local ok_r, content = pcall(vim.fn.readfile, it.path, "", 400)
      plines = (ok_r and type(content) == "table" and #content > 0) and content
        or { "  (Empty or binary untracked file)" }
      local long_line = false
      for idx = 1, math.min(#plines, 60) do
        if #plines[idx] > 300 then long_line = true break end
      end
      vim.bo[pbuf].filetype = long_line and "" or (vim.filetype.match({ filename = it.path, buf = pbuf }) or "")
      vim.bo[pbuf].modifiable = true
      set_buf_lines_diff(pbuf, plines)
      vim.bo[pbuf].modifiable = false
      vim.api.nvim_buf_clear_namespace(pbuf, _diff_ns, 0, -1)
      update_diff_title(1, #plines)
      return
    end
    local cache_key = it.commit_sha and ("commit:" .. it.commit_sha) or it.rel
    local cached = _git_diff_cache[cache_key]
    local function set_plines(lines)
      if f.is_closed() or not vim.api.nvim_buf_is_valid(pbuf) then
        return
      end
      if items[selected] ~= it then
        return
      end
      local long_or_big = (#lines > 600)
      if not long_or_big then
        for idx = 1, math.min(#lines, 80) do
          if #lines[idx] > 300 then long_or_big = true break end
        end
      end
      vim.bo[pbuf].filetype = long_or_big and "" or "diff"
      vim.bo[pbuf].modifiable = true
      set_buf_lines_diff(pbuf, lines)
      vim.bo[pbuf].modifiable = false
      vim.api.nvim_buf_clear_namespace(pbuf, _diff_ns, 0, -1)
      if long_or_big then
        for li, ln in ipairs(lines) do
          local first = ln:sub(1, 1)
          if first == "+" and ln:sub(1, 3) ~= "+++" then
            pcall(vim.api.nvim_buf_add_highlight, pbuf, _diff_ns, "DiffAdd", li - 1, 0, -1)
          elseif first == "-" and ln:sub(1, 3) ~= "---" then
            pcall(vim.api.nvim_buf_add_highlight, pbuf, _diff_ns, "DiffDelete", li - 1, 0, -1)
          elseif ln:sub(1, 2) == "@@" then
            pcall(vim.api.nvim_buf_add_highlight, pbuf, _diff_ns, "DiagnosticInfo", li - 1, 0, -1)
          end
        end
      end
      if pwin and vim.api.nvim_win_is_valid(pwin) then
        vim.api.nvim_win_call(pwin, function()
          pcall(vim.fn.winrestview, { topline = 1, lnum = 1 })
        end)
      end
      update_diff_title(1, #lines)
    end
    if cached and ((vim.uv or vim.loop).now() - cached.at) < 3000 then
      set_plines(cached.lines)
      return
    end
    _git_diff_seq = _git_diff_seq + 1
    local my_seq = _git_diff_seq
    vim.bo[pbuf].filetype = ""
    vim.bo[pbuf].modifiable = true
    set_buf_lines_diff(pbuf, { "", "  Loading diff..." })
    vim.bo[pbuf].modifiable = false
    vim.api.nvim_buf_clear_namespace(pbuf, _diff_ns, 0, -1)
    local function on_done(out)
      vim.schedule(function()
        if my_seq ~= _git_diff_seq or f.is_closed() then
          return
        end
        if not out or #out == 0 then
          out = { "  (No textual diff)" }
        end
        _git_diff_cache[cache_key] = { lines = out, at = (vim.uv or vim.loop).now() }
        set_plines(out)
      end)
    end
    local function split_lines(txt)
      local out = {}
      if txt then
        for ln in txt:gmatch("[^\n]*") do
          if #out >= MAX_DIFF_LINES then
            table.insert(out, "")
            table.insert(out, "  ... diff truncated at " .. MAX_DIFF_LINES .. " lines (press d for side-by-side diff)")
            break
          end
          table.insert(out, ln)
        end
        if out[#out] == "" then
          out[#out] = nil
        end
      end
      return out
    end
    local function spawn_git_diff()
      if my_seq ~= _git_diff_seq or f.is_closed() then return end
      if it.commit_sha then
        vim.system({ "git", "-C", repo_root, "show", "--stat", "--patch", it.commit_sha }, { text = true }, function(obj)
          on_done(split_lines(obj.code == 0 and obj.stdout or nil))
        end)
      else
        vim.system({ "git", "-C", repo_root, "diff", "HEAD", "--", it.rel }, { text = true }, function(obj)
          if obj.code == 0 and obj.stdout and obj.stdout ~= "" then
            on_done(split_lines(obj.stdout))
          else
            vim.system({ "git", "-C", repo_root, "diff", "--cached", "--", it.rel }, { text = true }, function(obj2)
              on_done(split_lines(obj2.code == 0 and obj2.stdout or nil))
            end)
          end
        end)
      end
    end
    local uv = vim.uv or vim.loop
    if uv and uv.new_timer then
      _diff_timer = uv.new_timer()
      _diff_timer:start(45, 0, vim.schedule_wrap(function()
        stop_diff_timer()
        spawn_git_diff()
      end))
    else
      spawn_git_diff()
    end
  end

  local function trunc_disp(s, max_d)
    if vim.fn.strdisplaywidth(s) <= max_d then return s end
    if max_d <= 3 then return vim.fn.strcharpart(s, 0, math.max(1, max_d)) end
    return vim.fn.strcharpart(s, 0, max_d - 2) .. ".."
  end

  local function format_git_label(it, max_d)
    if it.commit_sha then
      return trunc_disp(it.rel, max_d)
    end
    if vim.fn.strdisplaywidth(it.rel) <= max_d then
      return it.rel
    end
    local fname = vim.fn.fnamemodify(it.rel, ":t")
    if vim.fn.strdisplaywidth(fname) + 2 <= max_d then
      local tail = "…/" .. fname
      local rem = max_d - vim.fn.strdisplaywidth(tail)
      local dir = vim.fn.fnamemodify(it.rel, ":h")
      if rem > 3 and dir ~= "." then
        local dpart = vim.fn.strcharpart(dir, math.max(0, vim.fn.strchars(dir) - rem))
        return "…" .. dpart .. "/" .. fname
      end
      return tail
    elseif vim.fn.strdisplaywidth(fname) <= max_d then
      return fname
    end
    return "…" .. vim.fn.strcharpart(fname, math.max(0, vim.fn.strchars(fname) - math.max(1, max_d - 1)))
  end

  local function build_footer_grid()
    local pairs_list = showing_commits
      and {
        { "↑/↓", "commit" }, { "J/K", "scroll" }, { "Tab", "pane" },
        { "H", "files" }, { "S", "ship" }, { "Esc", "close" },
      }
      or {
        { "s", "stage" }, { "A", "all" }, { "c", "commit" },
        { "r", "reset" }, { "o", "split" }, { "d", "diff" },
        { "J/K", "scroll" }, { "H", "log" }, { "Tab", "pane" },
      }
    local max_cell_w = 0
    local formatted = {}
    for _, kv in ipairs(pairs_list) do
      local k_s = "[" .. kv[1] .. "]"
      local v_s = " " .. kv[2]
      local w = vim.fn.strdisplaywidth(k_s .. v_s)
      if w > max_cell_w then max_cell_w = w end
      table.insert(formatted, { k = k_s, v = v_s, w = w })
    end
    local ncols = 2
    if list_w >= (max_cell_w * 3 + 8) then
      ncols = 3
    end
    local col_gap = 2
    local col_w = max_cell_w

    local grid_w = ncols * col_w + (ncols - 1) * col_gap
    local lpad = math.max(1, math.floor((list_w - grid_w) / 2))
    local sep_w = math.max(8, math.min(list_w - 2, grid_w))
    local sep_pad = math.max(1, math.floor((list_w - sep_w) / 2))
    local rows = {
      { text = string.rep(" ", sep_pad) .. string.rep("─", sep_w), spans = { { sep_pad, sep_pad + #string.rep("─", sep_w), "FloatBorder" } } },
    }

    for r0 = 1, #formatted, ncols do
      local line = string.rep(" ", lpad)
      local lsp = {}
      local col_x = lpad
      for ci = 0, ncols - 1 do
        local cell = formatted[r0 + ci]
        if cell then
          local txt = cell.k .. cell.v
          if vim.fn.strdisplaywidth(txt) > col_w then
            txt = vim.fn.strcharpart(txt, 0, col_w)
          end
          local b0 = #line
          local k_len = math.min(#cell.k, #txt)
          table.insert(lsp, { b0, b0 + k_len, "Function" })
          if #txt > k_len then
            table.insert(lsp, { b0 + k_len, b0 + #txt, "Comment" })
          end
          local pad_r = (ci < ncols - 1 and formatted[r0 + ci + 1] ~= nil) and (col_w - vim.fn.strdisplaywidth(txt) + col_gap) or 0
          line = line .. txt .. string.rep(" ", math.max(0, pad_r))
          col_x = col_x + vim.fn.strdisplaywidth(txt) + math.max(0, pad_r)
        end
      end
      table.insert(rows, { text = line, spans = lsp })
    end
    return rows
  end

  render = function()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then
      return
    end
    local footer_rows = build_footer_grid()
    list_slots = math.max(2, total_h - 3 - #footer_rows)

    if #items > 0 then
      selected = math.max(1, math.min(#items, selected))
      if selected < scroll_top then
        scroll_top = selected
      end
      if selected > scroll_top + list_slots - 1 then
        scroll_top = selected - list_slots + 1
      end
    end

    local raw_head = showing_commits
      and string.format("%s · clean (commits)", branch)
      or string.format("%s · %d changed", branch, #items)
    local head_trim = trunc_disp(raw_head, math.max(10, list_w - 2))
    local head_pad = math.max(1, math.floor((list_w - vim.fn.strdisplaywidth(head_trim)) / 2))
    local head = string.rep(" ", head_pad) .. head_trim
    local lines = { head, "" }
    local spans = {
      { 1, head_pad, #head, "Title" },
    }
    row_map = {}

    if #items == 0 then
      local st_msg = _loading_status and "Loading..." or "Clean"
      local cl_pad = math.max(1, math.floor((list_w - #st_msg) / 2))
      table.insert(lines, string.rep(" ", cl_pad) .. st_msg)
      table.insert(spans, { #lines, 0, -1, _loading_status and "Comment" or "DiagnosticOk" })
    else
      local last_i = math.min(#items, scroll_top + list_slots - 1)
      for i = scroll_top, last_i do
        local it = items[i]
        local is_sel = (i == selected)
        local pfx = "   "
        local st_hl = it.commit_sha and "DiagnosticInfo"
          or (it.untracked and "DiagnosticInfo" or (it.staged and "DiagnosticOk" or "DiagnosticWarn"))
        local prefix_str = string.format("%s%s ", pfx, it.xy)
        local avail_rel = math.max(8, list_w - 2 - vim.fn.strdisplaywidth(prefix_str))
        local txt = prefix_str .. format_git_label(it, avail_rel)
        table.insert(lines, txt)
        row_map[#lines] = i
        if is_sel then
          table.insert(spans, { #lines, 1, #txt, "FolderPickerSelected" })
        else
          table.insert(spans, { #lines, #pfx, #pfx + #it.xy, st_hl })
        end
      end
    end

    table.insert(lines, "")
    for _, fr in ipairs(footer_rows) do
      table.insert(lines, fr.text)
      for _, sp in ipairs(fr.spans or {}) do
        table.insert(spans, { #lines, sp[1], sp[2], sp[3] })
      end
    end

    vim.bo[f.buf].modifiable = true
    set_buf_lines_diff(f.buf, lines)
    vim.bo[f.buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalGitPanel")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end

    update_preview()
  end

  local function move(delta)
    if #items == 0 then
      return
    end
    selected = ((selected - 1 + delta) % #items) + 1
    render()
  end

  local modes = { "n", "i", "s", "v", "x" }
  vim.keymap.set(modes, "<Up>", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "k", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "j", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  local function is_mouse_over_pwin(mp)
    if not mp then return false end
    if mp.winid == pwin then return true end
    if mp.screencol and mp.screenrow then
      return mp.screencol >= pwin_col and mp.screencol <= (pwin_col + prev_w + 1)
        and mp.screenrow >= start_row and mp.screenrow <= (start_row + total_h + 2)
    end
    return false
  end

  local function scroll_diff(delta)
    if pwin and vim.api.nvim_win_is_valid(pwin) and vim.api.nvim_buf_is_valid(pbuf) then
      vim.api.nvim_win_call(pwin, function()
        local view = vim.fn.winsaveview()
        local total_l = math.max(1, vim.api.nvim_buf_line_count(pbuf))
        local wh = math.max(1, vim.api.nvim_win_get_height(pwin))
        local max_top = math.max(1, total_l - wh + 1)
        local next_top
        if delta == math.huge then
          next_top = max_top
        elseif delta == -math.huge then
          next_top = 1
        else
          next_top = math.max(1, math.min(max_top, (view.topline or 1) + delta))
        end
        view.topline = next_top
        view.lnum = math.max(1, math.min(total_l, next_top))
        pcall(vim.fn.winrestview, view)
        update_diff_title(next_top, total_l)
      end)
    end
  end

  local function focus_pwin()
    if pwin and vim.api.nvim_win_is_valid(pwin) then
      pcall(vim.api.nvim_set_current_win, pwin)
      update_focus_borders()
    end
  end
  local function focus_lwin()
    if f.win and vim.api.nvim_win_is_valid(f.win) then
      pcall(vim.api.nvim_set_current_win, f.win)
      update_focus_borders()
    end
  end

  vim.keymap.set(modes, "<Tab>", focus_pwin, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Right>", focus_pwin, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-d>", function() scroll_diff(math.max(4, math.floor(total_h / 2))) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-u>", function() scroll_diff(-math.max(4, math.floor(total_h / 2))) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "J", function() scroll_diff(3) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "K", function() scroll_diff(-3) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<PageDown>", function() scroll_diff(math.max(6, total_h - 3)) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<PageUp>", function() scroll_diff(-math.max(6, total_h - 3)) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and is_mouse_over_pwin(mp) then
      scroll_diff(3)
    else
      move(1)
    end
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelUp>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and is_mouse_over_pwin(mp) then
      scroll_diff(-3)
    else
      move(-1)
    end
  end, { buffer = f.buf, nowait = true })

  -- Full interactive keymaps inside the right Diff pane (when focused or clicked)
  vim.keymap.set(modes, "j", function() scroll_diff(1) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<Down>", function() scroll_diff(1) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "k", function() scroll_diff(-1) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<Up>", function() scroll_diff(-1) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "J", function() scroll_diff(3) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "K", function() scroll_diff(-3) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<C-d>", function() scroll_diff(math.max(4, math.floor(total_h / 2))) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<C-u>", function() scroll_diff(-math.max(4, math.floor(total_h / 2))) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<PageDown>", function() scroll_diff(math.max(6, total_h - 3)) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<PageUp>", function() scroll_diff(-math.max(6, total_h - 3)) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function() scroll_diff(3) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelUp>", function() scroll_diff(-3) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "gg", function() scroll_diff(-math.huge) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "G", function() scroll_diff(math.huge) end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<Tab>", focus_lwin, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<Left>", focus_lwin, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "q", close_all, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<Esc>", close_all, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<C-c>", close_all, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<C-S-g>", close_all, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == f.win then
      focus_lwin()
      if row_map[mp.line] then
        selected = row_map[mp.line]
        render()
      end
    elseif ok_m and mp and mp.winid ~= pwin and mp.winid ~= f.win then
      close_all()
    end
  end, { buffer = pbuf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelLeft>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelRight>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "H", function()
    force_commits = not force_commits
    selected = 1
    scroll_top = 1
    load_status()
    render()
  end, { buffer = f.buf, nowait = true })

  local function run_git_async(git_args, on_done)
    if vim.system then
      local argv = { "git", "-C", repo_root }
      for _, a in ipairs(git_args) do
        argv[#argv + 1] = a
      end
      vim.system(argv, { text = true }, function(res)
        vim.schedule(function()
          if on_done then
            on_done(res.code or 1, (res.stdout or "") .. (res.stderr or ""))
          end
        end)
      end)
    else
      local argv = { "git", "-C", repo_root }
      for _, a in ipairs(git_args) do
        argv[#argv + 1] = a
      end
      local out = vim.fn.system(argv)
      if on_done then
        on_done(vim.v.shell_error, out or "")
      end
    end
  end

  vim.keymap.set(modes, "s", function()
    local it = items[selected]
    if not it or it.commit_sha then
      return
    end
    local gargs = (it.staged and not it.unstaged) and { "reset", "HEAD", "--", it.rel } or { "add", "--", it.rel }
    run_git_async(gargs, function()
      if not f.is_closed() then
        load_status()
        render()
      end
    end)
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "r", function()
    local it = items[selected]
    if not it or it.commit_sha then
      return
    end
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
          vim.cmd("checktime")
          vim.notify("Discarded changes: " .. it.rel, vim.log.levels.INFO)
        else
          run_git_async({ "checkout", "--", it.rel }, function()
            vim.cmd("checktime")
            vim.notify("Discarded changes: " .. it.rel, vim.log.levels.INFO)
          end)
        end
      end
    end)
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "c", function()
    close_all()
    vim.ui.input({ prompt = "Git Commit Message" }, function(msg)
      if not msg or vim.trim(msg) == "" then
        return
      end
      local clean_msg = vim.trim(msg)
      run_git_async({ "commit", "-m", clean_msg }, function(code, out)
        if code == 0 then
          vim.notify("Committed: " .. clean_msg, vim.log.levels.INFO)
        else
          vim.notify("Commit failed: " .. vim.trim(out or ""), vim.log.levels.WARN)
        end
      end)
    end)
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "R", function()
    load_status()
    render()
  end, { buffer = f.buf, nowait = true })

  local function stage_all()
    if #items == 0 then
      vim.notify("Nothing to stage", vim.log.levels.INFO)
      return
    end
    run_git_async({ "add", "-A" }, function()
      vim.notify("Staged all changes", vim.log.levels.INFO)
      if not f.is_closed() then
        load_status()
        render()
      end
    end)
  end
  vim.keymap.set(modes, "A", stage_all, { buffer = f.buf, nowait = true })

  local function open_split()
    local it = items[selected]
    if it and it.commit_sha then return end
    close_all()
    if it then
      open_target_split(it.path, 1, 0, f.ed)
    end
  end
  vim.keymap.set(modes, "o", open_split, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "d", function()
    local it = items[selected]
    if it and it.commit_sha then return end
    close_all()
    if it then
      vim.schedule(function()
        -- Open the file, then show side-by-side diff against HEAD.
        pcall(vim.cmd, "silent! edit " .. vim.fn.fnameescape(it.path))
        local k = get_keys()
        if k and k.git_diff_split then
          pcall(k.git_diff_split)
        end
      end)
    end
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<M-CR>", open_split, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-S-CR>", open_split, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "S", function()
    close_all()
    if M.open_ship_check then
      M.open_ship_check()
    end
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<CR>", function()
    local it = items[selected]
    if it and it.commit_sha then
      scroll_diff(3)
      return
    end
    close_all()
    if it then
      open_target_location(it.path, 1, 0, f.ed)
    end
  end, { buffer = f.buf, nowait = true })

  vim.keymap.set(modes, "<Esc>", close_all, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", close_all, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-S-g>", close_all, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == f.win and row_map[mp.line] then
      selected = row_map[mp.line]
      render()
    elseif ok_m and is_mouse_over_pwin(mp) then
      focus_pwin()
    elseif ok_m and mp and mp.winid ~= pwin and mp.winid ~= f.win then
      close_all()
    end
  end, { buffer = f.buf, nowait = true })

  render()
  load_status()

  M._last_git = {
    stage_all = stage_all,
    open_split = open_split,
    scroll_diff = scroll_diff,
    focus_diff = focus_pwin,
    focus_list = focus_lwin,
    get_items = function()
      return items
    end,
    get_branch = function()
      return branch
    end,
    close = close_all,
    buf = f.buf,
    win = f.win,
    pbuf = pbuf,
    pwin = pwin,
  }
end

-- =============================================================================
-- 3. PROJECT SEARCH + LIVE FILE PREVIEW & MODAL REPLACE (Ctrl+Shift+F)
-- =============================================================================
function M.open_project_search(initial_query)
  local ui_mod = require("minimal_ui")
  local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local total_w = math.min(120, math.max(80, math.floor(ui.width * 0.82)))
  local total_h = math.min(18, math.max(10, math.floor(ui.height * 0.56)))
  local list_w = math.max(46, math.min(64, math.floor(total_w * 0.48)))
  local prev_w = math.max(30, total_w - list_w - 2)
  local start_row = math.max(1, math.floor((ui.height - total_h) / 2.5))
  local start_col = math.max(1, math.floor((ui.width - (list_w + 2 + prev_w)) / 2))
  local center_col = math.max(1, math.floor((ui.width - list_w) / 2))

  local active_proc = nil
  local search_timer = nil

  local pbuf = vim.api.nvim_create_buf(false, true)
  vim.b[pbuf].is_picker = true
  vim.bo[pbuf].buftype = "nofile"
  vim.bo[pbuf].bufhidden = "hide"

  local pwin = nil
  local function close_preview_win()
    if pwin and vim.api.nvim_win_is_valid(pwin) then
      pcall(vim.api.nvim_win_close, pwin, true)
    end
    pwin = nil
  end
  local function ensure_preview_win()
    if pwin and vim.api.nvim_win_is_valid(pwin) then
      return pwin
    end
    if not vim.api.nvim_buf_is_valid(pbuf) then
      return nil
    end
    local ok_p, nw = pcall(vim.api.nvim_open_win, pbuf, false, {
      relative = "editor",
      row = start_row,
      col = start_col + list_w + 2,
      width = prev_w,
      height = total_h,
      style = "minimal",
      border = "none",
      focusable = false,
      zindex = 54,
      _no_open_anim = true,
    })
    if not ok_p or not nw or not vim.api.nvim_win_is_valid(nw) then
      return nil
    end
    pwin = nw
    vim.wo[pwin].number = true
    vim.wo[pwin].relativenumber = false
    vim.wo[pwin].signcolumn = "no"
    vim.wo[pwin].wrap = false
    vim.wo[pwin].cursorline = false
    vim.wo[pwin].winhighlight = "Normal:MinimalFloatSurface,NormalFloat:MinimalFloatSurface"
    if get_chrome().style_minimal_float_win then
      get_chrome().style_minimal_float_win(pwin, { animate = false })
    else
      pcall(function()
        vim.wo[pwin].winblend = 18
      end)
    end
    return pwin
  end

  local f = ui_mod.open_float({
    width = list_w,
    height = total_h,
    row = start_row,
    col = center_col,
    title = " Search ",
    zindex = 55,
    on_close = function()
      if search_timer then
        pcall(function()
          search_timer:stop()
          if not search_timer:is_closing() then
            search_timer:close()
          end
        end)
        search_timer = nil
      end
      if active_proc then
        pcall(function()
          active_proc:kill(15)
        end)
        active_proc = nil
      end
      close_preview_win()
      if pbuf and vim.api.nvim_buf_is_valid(pbuf) then
        pcall(vim.api.nvim_buf_delete, pbuf, { force = true })
      end
    end,
  })

  local last_layout_split = false
  local function sync_layout(has_results)
    if has_results == last_layout_split then
      return
    end
    last_layout_split = has_results
    if f.win and vim.api.nvim_win_is_valid(f.win) then
      pcall(vim.api.nvim_win_set_config, f.win, {
        relative = "editor",
        row = start_row,
        col = has_results and start_col or center_col,
        width = list_w,
        height = total_h,
      })
    end
    if has_results then
      ensure_preview_win()
    else
      close_preview_win()
    end
  end

  local sb = nil
  local results = {}
  local selected = 1
  local scroll_top = 1
  local list_slots = math.max(3, total_h - 6)
  local is_searching = false
  local seq = 0
  local row_map = {}

  local _preview_cache = {}
  local function update_preview()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(pbuf) then
      return
    end
    local it = results[selected]
    local ns = vim.api.nvim_create_namespace("MinimalSearchPreview")
    if not it or not (vim.uv or vim.loop).fs_stat(it.path) then
      close_preview_win()
      return
    end
    if not ensure_preview_win() then
      return
    end
    local _st = (vim.uv or vim.loop).fs_stat(it.path)
    local _mkey = _st and _st.mtime and (_st.mtime.sec .. ":" .. _st.mtime.nsec) or "?"
    local lines
    local _centry = _preview_cache[it.path]
    if _centry and _centry.mkey == _mkey and #_centry.lines >= math.min(500, it.lnum + 40) then
      lines = _centry.lines
    else
      local ok_r, rlines = pcall(vim.fn.readfile, it.path, "", 500)
      lines = (ok_r and type(rlines) == "table") and rlines or {}
      _preview_cache[it.path] = { mkey = _mkey, lines = lines }
    end
    local start_l = math.max(1, it.lnum - math.floor(total_h / 2) + 2)
    local end_l = math.min(#lines, start_l + total_h - 1)
    local slice = {}
    for ln = start_l, end_l do
      table.insert(slice, lines[ln] or "")
    end
    local long_preview = false
    for _, sl in ipairs(slice) do
      if #sl > 350 then
        long_preview = true
        break
      end
    end
    local ft = long_preview and "" or (vim.filetype.match({ filename = it.path, buf = pbuf }) or "")
    vim.bo[pbuf].filetype = ft
    vim.bo[pbuf].modifiable = true
    set_buf_lines_diff(pbuf, slice)
    vim.bo[pbuf].modifiable = false
    vim.api.nvim_buf_clear_namespace(pbuf, ns, 0, -1)
    local hl_row = it.lnum - start_l
    if hl_row >= 0 and hl_row < #slice then
      pcall(vim.api.nvim_buf_add_highlight, pbuf, ns, "FolderPickerSelected", hl_row, 0, -1)
    end
  end

  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then
      return
    end
    if #results > 0 then
      selected = math.max(1, math.min(#results, selected))
      if selected < scroll_top then
        scroll_top = selected
      end
      if selected > scroll_top + list_slots - 1 then
        scroll_top = selected - list_slots + 1
      end
    end

    local has_results = (#results > 0)
    sync_layout(has_results)

    local status_tag = is_searching and "..." or tostring(#results)
    local prompt = "  / "
    local s_line = sb and sb.get_display_line(prompt, "Search project...") or (prompt .. "▏")
    local max_s = math.max(14, list_w - #status_tag - 4)
    if vim.fn.strdisplaywidth(s_line) > max_s then
      s_line = vim.fn.strcharpart(s_line, 0, max_s - 1) .. "…"
    end
    local gap = math.max(2, list_w - 2 - vim.fn.strdisplaywidth(s_line) - #status_tag)
    local l1 = s_line .. string.rep(" ", gap) .. status_tag .. "  "
    local rule = "  " .. string.rep("─", math.max(10, list_w - 4))
    local lines = { "", l1, rule, "" }
    local spans = {
      { 2, 0, #prompt, "FolderPickerSearch" },
      { 2, #l1 - #status_tag - 2, #l1, "MinimalMenuSection" },
      { 3, 0, #rule, "MinimalMenuRule" },
    }
    if sb and sb.text == "" then
      table.insert(spans, { 2, #prompt, #s_line, "Comment" })
    end

    row_map = {}
    if #results == 0 then
      local msg = (sb and #sb.text >= 2 and not is_searching) and "    No matches" or "    Type 2+ chars..."
      table.insert(lines, msg)
      table.insert(spans, { #lines, 0, #msg, "Comment" })
    else
      local last_i = math.min(#results, scroll_top + list_slots - 1)
      for i = scroll_top, last_i do
        local it = results[i]
        local is_sel = (i == selected)
        local pfx = "    "
        local loc = string.format("%s:%d", it.rel, it.lnum)
        local row_txt = string.format("%s%s  %s", pfx, loc, it.text)
        if vim.fn.strdisplaywidth(row_txt) > list_w - 4 then
          row_txt = vim.fn.strcharpart(row_txt, 0, math.max(8, list_w - 6)) .. "…"
        end
        local pad_r = math.max(0, list_w - 2 - vim.fn.strdisplaywidth(row_txt))
        local full_row = row_txt .. string.rep(" ", pad_r)
        table.insert(lines, full_row)
        row_map[#lines] = i
        if is_sel then
          table.insert(spans, { #lines, 2, #full_row, "MinimalMenuSelBg" })
          table.insert(spans, { #lines, #pfx, math.min(#full_row, #pfx + #loc), "MinimalMenuSelLabel" })
        else
          table.insert(spans, { #lines, #pfx, #pfx + #loc, "FolderPickerSearch" })
        end
      end
    end

    table.insert(lines, "")
    local hint = "  Enter open  ·  Alt+E edit  ·  Ctrl+R replace  ·  Esc close"
    if vim.fn.strdisplaywidth(hint) > list_w - 2 then
      hint = "  Enter open  ·  Alt+E edit  ·  Esc close"
    end
    table.insert(lines, hint)
    table.insert(spans, { #lines, 0, #hint, "Comment" })

    vim.bo[f.buf].modifiable = true
    set_buf_lines_diff(f.buf, lines)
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
      pcall(function()
        search_timer:stop()
        if not search_timer:is_closing() then
          search_timer:close()
        end
      end)
      search_timer = nil
    end
    if active_proc then
      pcall(function()
        active_proc:kill(15)
      end)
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
      if my_seq ~= seq or f.is_closed() then
        return
      end
      local cmd
      if vim.fn.executable("rg") == 1 then
        cmd = {
          "rg",
          "--vimgrep",
          "--smart-case",
          "--max-columns",
          "160",
          "-m",
          "150",
          "-g",
          "!.git",
          "-g",
          "!node_modules",
          "-g",
          "!.cache",
          "-g",
          "!target",
          "-g",
          "!dist",
          "-g",
          "!build",
          "-g",
          "!.venv",
          q,
          cwd,
        }
      else
        cmd = { "grep", "-rnI", "--exclude-dir=.git", "--exclude-dir=node_modules", "--max-count=150", q, cwd }
      end

      active_proc = vim.system(cmd, { text = true }, function(obj)
        vim.schedule(function()
          active_proc = nil
          if my_seq ~= seq or f.is_closed() then
            return
          end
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
                if p:sub(1, #cwd) == cwd then
                  rel = p:sub(#cwd + 2)
                end
                table.insert(parsed, {
                  path = p,
                  rel = rel,
                  lnum = tonumber(lnum) or 1,
                  col0 = math.max(0, (tonumber(col) or 1) - 1),
                  text = vim.trim(txt or ""),
                })
                if #parsed >= 200 then
                  break
                end
              end
            end
          end
          results = parsed
          render()
        end)
      end)
    end, 75)
  end

  sb = get_pickers().make_searchbar(initial_query or "", function(_, cursor_only)
    if cursor_only then
      render()
    else
      run_query()
    end
  end)
  get_pickers().bind_searchbar_keys(f.buf, sb)

  local function move(delta)
    if #results == 0 then
      return
    end
    selected = ((selected - 1 + delta) % #results) + 1
    render()
  end

  local function open_sel()
    local it = results[selected]
    f.close()
    if it then
      open_target_location(it.path, it.lnum, it.col0, f.ed)
    end
  end

  local function open_sel_split()
    local it = results[selected]
    f.close()
    if it then
      open_target_split(it.path, it.lnum, it.col0, f.ed)
    end
  end

  local function replace_one()
    local q = sb and sb.text or ""
    local it = results[selected]
    if #q < 1 or not it then
      vim.notify("Type a search first", vim.log.levels.INFO)
      return
    end
    f.close()
    vim.ui.input({ prompt = "Replace first '" .. q .. "' in " .. it.rel .. " with" }, function(rep)
      if not rep then
        return
      end
      local rf = io.open(it.path, "r")
      if not rf then
        vim.notify("Cannot read file", vim.log.levels.WARN)
        return
      end
      local content = rf:read("*a")
      rf:close()
      if not content then
        return
      end
      local esc_q = q:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
      local esc_r = rep:gsub("%%", "%%%%")
      local updated, n = content:gsub(esc_q, esc_r, 1)
      if n and n > 0 then
        local wf = io.open(it.path, "w")
        if wf then
          wf:write(updated)
          wf:close()
          vim.cmd("checktime")
          vim.notify("Replaced 1 match in " .. it.rel, vim.log.levels.INFO)
        end
      else
        vim.notify("Match not found", vim.log.levels.INFO)
      end
      M.open_project_search(q)
    end)
  end

  local modes = { "n", "i", "s", "v", "x" }
  vim.keymap.set(modes, "<Up>", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<CR>", open_sel, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-S-CR>", open_sel_split, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<M-CR>", open_sel_split, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<M-r>", replace_one, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<M-e>", function()
    local q_now = sb and sb.text or ""
    if #results == 0 then
      vim.notify("No search matches for multi-buffer edit", vim.log.levels.INFO)
      return
    end
    local snap = vim.deepcopy(results)
    f.close()
    vim.schedule(function()
      M.open_multi_buffer("Multi-Buffer: " .. (q_now ~= "" and q_now or "Search"), snap)
    end)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-e>", function()
    local q_now = sb and sb.text or ""
    if #results == 0 then
      vim.notify("No search matches for multi-buffer edit", vim.log.levels.INFO)
      return
    end
    local snap = vim.deepcopy(results)
    f.close()
    vim.schedule(function()
      M.open_multi_buffer("Multi-Buffer: " .. (q_now ~= "" and q_now or "Search"), snap)
    end)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Esc>", f.close, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", f.close, { buffer = f.buf, nowait = true })
  local function scroll_search_prev(delta)
    if pwin and vim.api.nvim_win_is_valid(pwin) then
      vim.api.nvim_win_call(pwin, function()
        local view = vim.fn.winsaveview()
        local max_l = math.max(1, vim.api.nvim_buf_line_count(pbuf))
        view.topline = math.max(1, math.min(max_l, (view.topline or 1) + delta))
        pcall(vim.fn.winrestview, view)
      end)
    end
  end
  vim.keymap.set(modes, "<C-d>", function() scroll_search_prev(math.max(4, math.floor(total_h / 2))) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-u>", function() scroll_search_prev(-math.max(4, math.floor(total_h / 2))) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<PageDown>", function() move(math.max(1, list_slots)) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<PageUp>", function() move(-math.max(1, list_slots)) end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == pwin then scroll_search_prev(3) else move(1) end
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelUp>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == pwin then scroll_search_prev(-3) else move(-1) end
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelLeft>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelRight>", "<nop>", { buffer = f.buf, nowait = true })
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
      vim.notify("Type a search first", vim.log.levels.INFO)
      return
    end
    local snapshot = vim.deepcopy(results)
    f.close()
    vim.ui.input({ prompt = string.format("Replace '%s' across %d matches with", q, #snapshot) }, function(rep)
      if not rep then
        return
      end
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
        if idx ~= 1 then
          return
        end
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
        vim.notify(
          string.format("Replaced %d occurrences across %d files", total_reps, file_count),
          vim.log.levels.INFO
        )
      end)
    end)
  end, { buffer = f.buf, nowait = true })

  if initial_query and #initial_query >= 2 then
    run_query()
  else
    render()
  end

  M._last_search = {
    open_selected_split = open_sel_split,
    replace_one = replace_one,
    set_query = function(q)
      if sb then
        sb.set_text(q or "")
      end
    end,
    get_results = function()
      return results
    end,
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
  local ui_mod = require("minimal_ui")
  -- Installed fonts come from FontEngine's in-memory/file cache (no forced
  -- fc-list spawn + cache-file deletion on every open).
  local all_fonts = minimal_themes.FontEngine and minimal_themes.FontEngine.get_installed_fonts()
    or { "CaskaydiaCove Nerd Font" }
  local cfg = minimal_themes.FontEngine and minimal_themes.FontEngine.get_config()
    or { editor = { family = "CaskaydiaCove Nerd Font" } }
  local cur_fam = cfg.editor and cfg.editor.family or "CaskaydiaCove Nerd Font"

  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(70, math.max(40, math.floor(ui.width * 0.45)))
  local height = math.min(18, math.max(8, math.floor(ui.height * 0.45)))
  local row = math.max(1, math.floor((ui.height - height) / 2.5))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local buf = vim.api.nvim_create_buf(false, true)
  if _G.active_menu_close_fn then
    local prev_fn = _G.active_menu_close_fn
    _G.active_menu_close_fn = nil
    pcall(prev_fn)
  end
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = " Font Family ",
    title_pos = "center",
    zindex = 56,
  })
  vim.cmd("stopinsert")
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].foldcolumn = "0"
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].list = false
  vim.wo[win].spell = false
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  if get_chrome().style_minimal_float_win then
    get_chrome().style_minimal_float_win(win)
  else
    pcall(function()
      vim.wo[win].winblend = 6
    end)
  end

  local pad_side = 3
  local margin = string.rep(" ", pad_side)
  local inner_w = math.max(36, width - (pad_side * 2))
  local list_slots = math.max(4, height - 5)

  local closed = false
  local confirmed = false
  local filtered = {}
  local selected = 1
  local scroll_top = 1
  local sb = nil
  local row_map = {}
  local _preview_timer = nil

  local prev_font = nil
  if minimal_themes.FontEngine then
    local pc = minimal_themes.FontEngine.get_config()
    prev_font = vim.deepcopy(pc)
  end

  local function close_fn()
    if closed then
      return
    end
    closed = true
    if _preview_timer then
      pcall(_preview_timer.stop, _preview_timer)
      pcall(_preview_timer.close, _preview_timer)
      _preview_timer = nil
    end
    if not confirmed and prev_font and minimal_themes.FontEngine then
      minimal_themes.FontEngine._last_font_str = nil
      pcall(minimal_themes.FontEngine.save_config, prev_font)
      pcall(minimal_themes.FontEngine.apply_config, prev_font)
    end
    if _G.clear_active_menu then
      _G.clear_active_menu(close_fn)
    elseif minimal_ui_state.clear_active_menu then
      minimal_ui_state.clear_active_menu(close_fn)
    end
    if minimal_ui_state.restore_picker_cursor then
      pcall(minimal_ui_state.restore_picker_cursor)
    end
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    local ed = find_editor_win and find_editor_win() or vim.api.nvim_get_current_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
    local _cb = vim.api.nvim_get_current_buf()
    if
      _cb
      and vim.api.nvim_buf_is_valid(_cb)
      and vim.bo[_cb].buftype == ""
      and vim.bo[_cb].modifiable
      and not vim.bo[_cb].readonly
      and vim.bo[_cb].filetype ~= "minimal_home"
      and not vim.b[_cb].is_homescreen
    then
      pcall(vim.cmd, "startinsert")
    end
  end

  local _reg = _G.register_active_menu or minimal_ui_state.register_active_menu
  if _reg then
    _reg(close_fn, win)
  end
  _G.active_menu_close_fn = close_fn
  if minimal_ui_state.set_picker_cursor then
    pcall(minimal_ui_state.set_picker_cursor, "MenuCursorHidden")
  end
  local _font_picker_opened_at = (vim.uv or vim.loop).now()
  safe_autocmd("WinLeave", { buffer = buf, once = true, callback = function()
    if (vim.uv or vim.loop).now() - _font_picker_opened_at < 800 then
      return
    end
    close_fn()
  end })

  local function refilter()
    local q = (sb and sb.text:lower() or "")
    filtered = {}
    for _, fam in ipairs(all_fonts) do
      if q == "" or fam:lower():find(q, 1, true) then
        table.insert(filtered, fam)
      end
    end
    selected = 1
    scroll_top = 1
  end

  local function render()
    if closed or not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    if #filtered > 0 then
      selected = math.max(1, math.min(#filtered, selected))
      if selected < scroll_top then
        scroll_top = selected
      end
      if selected > scroll_top + list_slots - 1 then
        scroll_top = selected - list_slots + 1
      end
    end

    local lines = {}
    local spans = {}

    -- Search line
    local search_prompt = "/ "
    local count_right = string.format("%d/%d", selected, #filtered)
    if #filtered == 0 then
      count_right = "0"
    end
    local search_text = sb and sb.get_display_line(search_prompt, "Filter fonts...") or (search_prompt .. "▏")
    local max_s_w = math.max(20, inner_w - #count_right - 2)
    if vim.fn.strdisplaywidth(search_text) > max_s_w then
      search_text = vim.fn.strcharpart(search_text, 0, max_s_w - 2) .. ".."
    end
    local h_gap = math.max(2, inner_w - vim.fn.strdisplaywidth(search_text) - #count_right)
    local h_line = margin .. search_text .. string.rep(" ", h_gap) .. count_right
    table.insert(lines, h_line)
    table.insert(spans, { #lines, pad_side, pad_side + #search_prompt, "FolderPickerSearch" })
    if sb and sb.text == "" then
      table.insert(spans, { #lines, pad_side + #search_prompt, pad_side + #search_text, "Comment" })
    end
    table.insert(spans, { #lines, #h_line - #count_right, #h_line, "Comment" })

    -- Spacing below search bar
    table.insert(lines, "")

    -- Font list
    row_map = {}
    local last_i = math.min(#filtered, scroll_top + list_slots - 1)
    if #filtered == 0 then
      local msg = margin .. "No matching fonts"
      table.insert(lines, msg)
      table.insert(spans, { #lines, pad_side, #msg, "Comment" })
    else
      for i = scroll_top, last_i do
        local fam = filtered[i]
        local is_sel = (i == selected)
        local pfx = "   "
        local cur_mark = (fam == cur_fam) and "  ●" or ""
        local row_txt = string.format("%s%s%s", pfx, fam, cur_mark)
        local max_row_w = inner_w - vim.fn.strdisplaywidth(cur_mark) - 2
        if vim.fn.strdisplaywidth(row_txt) > max_row_w then
          row_txt = vim.fn.strcharpart(row_txt, 0, max_row_w - 2) .. "..."
        end
        table.insert(lines, margin .. row_txt)
        row_map[#lines] = i
        if is_sel then
          table.insert(spans, { #lines, pad_side + 1, pad_side + 1 + #row_txt, "FolderPickerSelected" })
        end
      end
    end

    local hint = " ↑/↓ preview live  •  Enter confirm  •  Esc close"
    table.insert(lines, "")
    table.insert(lines, margin .. hint)
    table.insert(spans, { #lines, pad_side, pad_side + #hint, "Comment" })

    vim.bo[buf].modifiable = true
    set_buf_lines_diff(buf, lines)
    vim.bo[buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalFontPicker")
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end
  end

  _preview_timer = (vim.uv or vim.loop).new_timer()
  local _preview_pending_fam = nil
  local function apply_preview()
    local fam = filtered[selected]
    if not fam or fam == "" then
      return
    end
    _preview_pending_fam = fam
    if _preview_timer then
      pcall(_preview_timer.stop, _preview_timer)
      pcall(
        _preview_timer.start,
        _preview_timer,
        60,
        0,
        vim.schedule_wrap(function()
          local f2 = _preview_pending_fam
          if not f2 or closed then
            return
          end
          local ed_cfg = (prev_font and prev_font.editor) or {}
          local size = tostring(ed_cfg.size or "11.5")
          -- Only preview a font family that is verified as installed, else
          -- Neovide shows a font error dialog for the missing family.
          local fe = minimal_themes.FontEngine
          if fe and fe._fonts_verified and fe.resolve_family then
            local resolved = fe.resolve_family(f2, fe.cached_fonts or {})
            if not resolved then
              return
            end
            f2 = resolved
          elseif not (fe and fe._fonts_verified) then
            return
          end
          local font_str = f2 .. ":h" .. size
          if minimal_themes.FontEngine and minimal_themes.FontEngine.weight_suffix then
            font_str = font_str .. minimal_themes.FontEngine.weight_suffix(ed_cfg.weight, ed_cfg.bold)
          elseif ed_cfg.bold or ed_cfg.weight == "bold" then
            font_str = font_str .. ":b"
          end
          if vim.o.guifont ~= font_str then
            pcall(function()
              vim.o.guifont = font_str
            end)
          end
        end)
      )
    end
  end

  local function apply_current()
    local fam = filtered[selected]
    if not fam or fam == "" then
      return
    end
    if minimal_themes.FontEngine then
      local c = minimal_themes.FontEngine.get_config()
      c.editor.family = fam
      c.family = fam
      minimal_themes.FontEngine.save_config(c)
      minimal_themes.FontEngine.apply_config(c)
      pcall(vim.cmd, "redraw")
    end
    render()
  end

  local function step_sel(delta)
    if #filtered == 0 then
      return
    end
    selected = ((selected - 1 + delta) % #filtered) + 1
    apply_preview()
    render()
  end

  sb = get_pickers().make_searchbar("", function(_, cursor_only)
    if not cursor_only then
      refilter()
      apply_preview()
    end
    render()
  end)
  get_pickers().bind_searchbar_keys(buf, sb)

  local modes = { "n", "i", "s", "v", "x" }
  vim.keymap.set(modes, "<Up>", function()
    step_sel(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function()
    step_sel(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function()
    step_sel(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function()
    step_sel(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<PageUp>", function()
    if #filtered == 0 then
      return
    end
    selected = math.max(1, selected - list_slots)
    apply_preview()
    render()
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<PageDown>", function()
    if #filtered == 0 then
      return
    end
    selected = math.min(#filtered, selected + list_slots)
    apply_preview()
    render()
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelUp>", function() step_sel(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function() step_sel(1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win then
      if row_map[mp.line] then
        selected = row_map[mp.line]
        confirmed = true
        apply_current()
        close_fn()
        local fam = filtered[selected]
        if fam and minimal_themes.FontEngine then
          vim.notify("Font set to " .. fam, vim.log.levels.INFO)
        end
      end
    else
      if prev_font and minimal_themes.FontEngine then
        pcall(minimal_themes.FontEngine.save_config, prev_font)
        pcall(minimal_themes.FontEngine.apply_config, prev_font)
      end
      close_fn()
    end
  end, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<CR>", function()
    confirmed = true
    apply_current()
    close_fn()
    local fam = filtered[selected]
    if fam and minimal_themes.FontEngine then
      vim.notify("Font set to " .. fam, vim.log.levels.INFO)
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-Space>", function()
    confirmed = true
    apply_current()
    close_fn()
    local fam = filtered[selected]
    if fam and minimal_themes.FontEngine then
      vim.notify("Font set to " .. fam, vim.log.levels.INFO)
    end
  end, { buffer = buf, nowait = true })

  local function cancel_picker()
    if prev_font and minimal_themes.FontEngine then
      pcall(minimal_themes.FontEngine.save_config, prev_font)
      pcall(minimal_themes.FontEngine.apply_config, prev_font)
    end
    close_fn()
  end

  vim.keymap.set(modes, "<Esc>", cancel_picker, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", cancel_picker, { buffer = buf, nowait = true })

  refilter()
  render()
  if vim.api.nvim__redraw then
    pcall(vim.api.nvim__redraw, { win = win, flush = true })
  end
  pcall(vim.cmd, "redraw!")
  pcall(vim.cmd, "redrawstatus!")
  pcall(vim.cmd, "redrawtabline")
end

-- =============================================================================
-- 4. TODO / FIXME / HACK PANEL
-- =============================================================================
M.open_todo_panel = function()
  local ui_mod = require("minimal_ui")
  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local width = math.min(110, math.max(70, math.floor(ui.width * 0.72)))
  local height = math.min(20, math.max(8, math.floor(ui.height * 0.55)))
  local row = math.max(1, math.floor((ui.height - height) / 2.5))
  local col = math.max(1, math.floor((ui.width - width) / 2))

  local buf = vim.api.nvim_create_buf(false, true)
  if _G.active_menu_close_fn then
    local prev_fn = _G.active_menu_close_fn
    _G.active_menu_close_fn = nil
    pcall(prev_fn)
  end
  vim.b[buf].is_picker = true
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].undolevels = -1

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = " TODO ",
    title_pos = "center",
    zindex = 56,
  })
  vim.cmd("stopinsert")
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].foldcolumn = "0"
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  vim.wo[win].list = false
  vim.wo[win].spell = false
  vim.wo[win].winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder"
  if get_chrome().style_minimal_float_win then
    get_chrome().style_minimal_float_win(win)
  else
    pcall(function()
      vim.wo[win].winblend = 6
    end)
  end

  local closed = false
  local items = {}
  local selected = 1
  local scroll_top = 1
  local list_slots = math.max(4, height - 4)

  local function close_fn()
    if closed then
      return
    end
    closed = true
    if minimal_ui_state.clear_active_menu then
      minimal_ui_state.clear_active_menu(close_fn)
    end
    if minimal_ui_state.restore_picker_cursor then
      pcall(minimal_ui_state.restore_picker_cursor)
    end
    if win and vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
    local ed = find_editor_win and find_editor_win() or vim.api.nvim_get_current_win()
    if ed and vim.api.nvim_win_is_valid(ed) then
      pcall(vim.api.nvim_set_current_win, ed)
    end
  end

  if minimal_ui_state.register_active_menu then
    minimal_ui_state.register_active_menu(close_fn, win)
  end
  if minimal_ui_state.set_picker_cursor then
    pcall(minimal_ui_state.set_picker_cursor, "MenuCursorHidden")
  end
  local _picker_opened_at = (vim.uv or vim.loop).now()
  safe_autocmd("WinLeave", { buffer = buf, once = true, callback = function()
    if (vim.uv or vim.loop).now() - _picker_opened_at < 800 then
      return
    end
    close_fn()
  end })

  local TODO_PATTERNS = M.TODO_PATTERNS

  local _todo_dirty = true
  local function scan()
    items = {}
    local uv_t = vim.uv or vim.loop
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
        local path = vim.api.nvim_buf_get_name(b)
        if path ~= "" and uv_t.fs_stat(path) then
          local lines = vim.api.nvim_buf_get_lines(b, 0, -1, false)
          for ln, line in ipairs(lines) do
            for _, tp in ipairs(TODO_PATTERNS) do
              local init = 1
              local found_s, found_e = nil, nil
              while true do
                local fs_, fe_ = line:find(tp.tag, init, true)
                if not fs_ then
                  break
                end
                local before = fs_ > 1 and line:sub(fs_ - 1, fs_ - 1) or " "
                local after = fe_ < #line and line:sub(fe_ + 1, fe_ + 1) or " "
                if not before:match("[%w_]") and not after:match("[%w_]") then
                  found_s, found_e = fs_, fe_
                  break
                end
                init = fe_ + 1
              end
              if found_s then
                local rest = line:sub(found_e + 1, found_e + 60)
                table.insert(items, {
                  buf = b,
                  path = path,
                  lnum = ln,
                  col = found_s - 1,
                  tag = tp.tag,
                  hl = tp.hl,
                  text = rest:sub(1, width - 40),
                })
                break
              end
            end
          end
        end
      end
    end
    table.sort(items, function(a, b)
      if a.path ~= b.path then
        return a.path < b.path
      end
      return a.lnum < b.lnum
    end)
    _todo_dirty = false
  end
  local todo_row_map = {}
  local function render()
    if closed or not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    if _todo_dirty then
      scan()
    end
    if #items > 0 then
      selected = math.max(1, math.min(#items, selected))
      if selected < scroll_top then
        scroll_top = selected
      end
      if selected > scroll_top + list_slots - 1 then
        scroll_top = selected - list_slots + 1
      end
    end

    local lines = {}
    local spans = {}
    todo_row_map = {}
    table.insert(lines, "  Tag   File:Line  Preview")
    table.insert(spans, { #lines, 0, #"  Tag   File:Line  Preview", "Comment" })

    local last_i = math.min(#items, scroll_top + list_slots - 1)
    if #items == 0 then
      table.insert(lines, "   No TODOs found in open files")
      table.insert(spans, { #lines, 0, #"   No TODOs found in open files", "Comment" })
    else
      for i = scroll_top, last_i do
        local it = items[i]
        local is_sel = (i == selected)
        local pfx = "   "
        local short = vim.fn.fnamemodify(it.path, ":t")
        local loc = string.format("%s:%d", short, it.lnum)
        local row_txt = string.format("%s[%s] %s  %s", pfx, it.tag, loc, it.text)
        if vim.fn.strdisplaywidth(row_txt) > width - 2 then
          row_txt = vim.fn.strcharpart(row_txt, 0, width - 5) .. "..."
        end
        table.insert(lines, row_txt)
        local l_idx = #lines
        todo_row_map[l_idx] = i
        if is_sel then
          table.insert(spans, { l_idx, 1, #row_txt, "FolderPickerSelected" })
        end
        -- tag highlight
        local tag_s = #pfx + 1
        local tag_e = tag_s + #it.tag
        table.insert(spans, { l_idx, tag_s, tag_e, it.hl })
      end
    end

    local hint = " ↑/↓ navigate  •  Enter jump  •  Esc close"
    table.insert(lines, "")
    table.insert(lines, hint)
    table.insert(spans, { #lines, 0, #hint, "Comment" })

    vim.bo[buf].modifiable = true
    set_buf_lines_diff(buf, lines)
    vim.bo[buf].modifiable = false

    local ns = vim.api.nvim_create_namespace("MinimalTodoPanel")
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end
  end

  local function step_sel(delta)
    if #items == 0 then
      return
    end
    selected = ((selected - 1 + delta) % #items) + 1
    render()
  end

  local modes = { "n", "i", "s", "v", "x" }
  vim.keymap.set(modes, "<Up>", function()
    step_sel(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-p>", function()
    step_sel(-1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function()
    step_sel(1)
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-n>", function()
    step_sel(1)
  end, { buffer = buf, nowait = true })

  local function jump_selected()
    local it = items[selected]
    if not it then
      return
    end
    close_fn()
    pcall(vim.api.nvim_set_current_buf, it.buf)
    pcall(vim.api.nvim_win_set_cursor, 0, { it.lnum, math.max(0, it.col - 1) })
    pcall(vim.cmd, "normal! zz")
    vim.notify("Jumped to " .. it.tag .. " in " .. vim.fn.fnamemodify(it.path, ":t"), vim.log.levels.INFO)
  end

  vim.keymap.set(modes, "<CR>", jump_selected, { buffer = buf, nowait = true })

  vim.keymap.set(modes, "<Esc>", close_fn, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelUp>", function() step_sel(-1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function() step_sel(1) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelLeft>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelRight>", "<nop>", { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == win then
      if todo_row_map[mp.line] then
        selected = todo_row_map[mp.line]
        jump_selected()
      end
    else
      close_fn()
    end
  end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<PageUp>", function() step_sel(-math.max(1, list_slots)) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<PageDown>", function() step_sel(math.max(1, list_slots)) end, { buffer = buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", close_fn, { buffer = buf, nowait = true })

  local _last_scan_sig = nil
  local function _todo_sig()
    local parts = {}
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) and vim.bo[b].buftype == "" then
        parts[#parts + 1] = b .. ":" .. vim.api.nvim_buf_get_changedtick(b)
      end
    end
    return table.concat(parts, ",")
  end
  local _orig_render = render
  render = function()
    local sig = _todo_sig()
    if sig ~= _last_scan_sig then
      _last_scan_sig = sig
      _todo_dirty = true
    end
    _orig_render()
  end
  scan()
  _last_scan_sig = _todo_sig()
  render()
end

-- =============================================================================
-- 5. SHIP CHECK (one key): quick pre-ship list
-- =============================================================================
function M.open_ship_check()
  local ui_mod = require("minimal_ui")
  local ed = find_editor_win and find_editor_win() or vim.api.nvim_get_current_win()
  local cur_buf = (ed and vim.api.nvim_win_is_valid(ed)) and vim.api.nvim_win_get_buf(ed)
    or vim.api.nvim_get_current_buf()
  local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  local fname = vim.api.nvim_buf_get_name(cur_buf)

  local function detect_test_cmd()
    local checks = {
      { "package.json", "npm test" },
      { "Cargo.toml", "cargo test" },
      { "go.mod", "go test ./..." },
      { "pytest.ini", "pytest -q" },
      { "pyproject.toml", "pytest -q" },
    }
    for _, c in ipairs(checks) do
      if vim.fn.filereadable(cwd .. "/" .. c[1]) == 1 then
        return c[2]
      end
    end
    return nil
  end

  local function collect()
    local items = {}
    -- Errors / warnings
    local diags = vim.diagnostic.get(nil) or {}
    local err, warn = 0, 0
    for _, d in ipairs(diags) do
      local sev = d.severity
      if sev == vim.diagnostic.severity.ERROR then
        err = err + 1
      elseif sev == vim.diagnostic.severity.WARN then
        warn = warn + 1
      end
    end
    local diag_ok = (err == 0)
    local diag_label = err == 0 and ("No errors (" .. warn .. " warnings)")
      or (err .. " errors, " .. warn .. " warnings")
    table.insert(items, {
      name = "Errors",
      ok = diag_ok,
      text = diag_label,
      action = function()
        if M.open_problems then
          M.open_problems()
        end
      end,
    })

    -- Git changes (non-blocking)
    local git_item = {
      name = "Git changes",
      ok = false,
      neutral = true,
      text = "Checking Git...",
      action = function()
        if M.open_git_panel then
          M.open_git_panel()
        end
      end,
    }
    table.insert(items, git_item)
    if vim.system then
      vim.system({ "git", "-C", cwd, "status", "--porcelain" }, { text = true }, function(res)
        local git_ok = (res.code == 0)
        local changed = 0
        if git_ok and res.stdout then
          for ln in res.stdout:gmatch("[^\r\n]+") do
            if ln ~= "" then changed = changed + 1 end
          end
        end
        git_item.neutral = nil
        git_item.ok = git_ok and changed == 0
        git_item.warn = git_ok and changed > 0
        git_item.text = not git_ok and "Not a Git folder"
          or ((changed == 0) and "Working tree clean" or (changed .. " changed files"))
        vim.schedule(function()
          if M._ship_check_refresh then pcall(M._ship_check_refresh) end
        end)
      end)
    else
      local git_out = vim.fn.systemlist({ "git", "-C", cwd, "status", "--porcelain" })
      local git_ok = (vim.v.shell_error == 0)
      local changed = (git_ok and type(git_out) == "table") and #git_out or 0
      git_item.neutral = nil
      git_item.ok = git_ok and changed == 0
      git_item.warn = git_ok and changed > 0
      git_item.text = not git_ok and "Not a Git folder"
        or ((changed == 0) and "Working tree clean" or (changed .. " changed files"))
    end

    -- Formatter available
    local fmt_name = nil
    local ok_conform, conform = pcall(require, "conform")
    if ok_conform and conform and conform.list_formatters then
      local ok_list, list = pcall(conform.list_formatters, cur_buf)
      if ok_list and type(list) == "table" and #list > 0 then
        local names = {}
        for _, f in ipairs(list) do
          names[#names + 1] = type(f) == "table" and (f.name or "?") or tostring(f)
        end
        fmt_name = table.concat(names, ", ")
      end
    end
    if not fmt_name then
      -- fallback: common formatters on PATH by filetype
      local ft = vim.bo[cur_buf].filetype
      local by_ft = {
        lua = "stylua",
        python = "black",
        javascript = "prettier",
        typescript = "prettier",
        json = "prettier",
        go = "gofmt",
        rust = "rustfmt",
        sh = "shfmt",
      }
      local cand = by_ft[ft]
      if cand and vim.fn.executable(cand) == 1 then
        fmt_name = cand
      end
    end
    table.insert(items, {
      name = "Format",
      ok = fmt_name ~= nil,
      text = fmt_name and ("Formatter: " .. fmt_name) or "No formatter found",
      action = function()
        local k = get_keys()
        if k and k.format_buffer then
          pcall(k.format_buffer)
        end
      end,
    })

    -- Tests
    local test_cmd = detect_test_cmd()
    table.insert(items, {
      name = "Tests",
      ok = test_cmd ~= nil,
      neutral = test_cmd == nil,
      text = test_cmd and ("Run: " .. test_cmd) or "No test command found",
      action = function()
        if not test_cmd then
          vim.notify("No test command found", vim.log.levels.INFO)
          return
        end
        -- run in terminal split
        local term = get_terminal()
        if term and term.open then
          pcall(term.open)
        end
        vim.schedule(function()
          local chan = vim.b.terminal_job_id
          if chan then
            pcall(vim.api.nvim_chan_send, chan, test_cmd .. "\n")
          else
            -- fallback: run via :terminal
            pcall(vim.cmd, "botright split | terminal " .. test_cmd)
          end
        end)
      end,
      test_cmd = test_cmd,
    })

    return items
  end

  local items = collect()
  local ui = vim.api.nvim_list_uis()[1] or { width = vim.o.columns or 120, height = vim.o.lines or 40 }
  local f = ui_mod.open_float({
    width = math.min(64, math.max(44, math.floor(ui.width * 0.52))),
    height = math.min(14, math.max(9, #items + 6)),
    title = " Ship Check ",
    zindex = 55,
  })

  local selected = 1
  local row_map = {}
  local function render()
    if f.is_closed() or not vim.api.nvim_buf_is_valid(f.buf) then
      return
    end
    local lines = { "  Check before you ship", "" }
    local spans = { { 1, 2, #lines[1], "Comment" } }
    row_map = {}
    for i, it in ipairs(items) do
      local mark = it.ok and "●" or (it.neutral and "○" or "●")
      local mark_hl = it.ok and "DiagnosticOk"
        or (it.neutral and "Comment" or (it.warn and "DiagnosticWarn" or "DiagnosticError"))
      local is_sel = (i == selected)
      local pfx = "   "
      local line = string.format("%s%s %s: %s", pfx, mark, it.name, it.text)
      table.insert(lines, line)
      row_map[#lines] = i
      if is_sel then
        table.insert(spans, { #lines, 1, #line, "FolderPickerSelected" })
      end
      local mstart = #pfx
      table.insert(spans, { #lines, mstart, mstart + #mark, mark_hl })
    end
    table.insert(lines, "")
    local hint = " Enter run/open  r refresh  Esc close"
    table.insert(lines, hint)
    table.insert(spans, { #lines, 0, #hint, "Comment" })
    vim.bo[f.buf].modifiable = true
    set_buf_lines_diff(f.buf, lines)
    vim.bo[f.buf].modifiable = false
    local ns = vim.api.nvim_create_namespace("MinimalShipCheck")
    vim.api.nvim_buf_clear_namespace(f.buf, ns, 0, -1)
    for _, sp in ipairs(spans) do
      pcall(vim.api.nvim_buf_add_highlight, f.buf, ns, sp[4], sp[1] - 1, sp[2], sp[3])
    end
  end
  M._ship_check_refresh = render

  local function move(d)
    selected = ((selected - 1 + d) % #items) + 1
    render()
  end
  local function run()
    local it = items[selected]
    if not it then
      return
    end
    local act = it.action
    f.close()
    if act then
      pcall(act)
    end
  end
  local modes = { "n", "i", "s", "v", "x" }
  vim.keymap.set(modes, "<Up>", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Down>", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "k", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "j", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<CR>", run, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelUp>", function()
    move(-1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelDown>", function()
    move(1)
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelLeft>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<ScrollWheelRight>", "<nop>", { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<LeftMouse>", function()
    local ok_m, mp = pcall(vim.fn.getmousepos)
    if ok_m and mp and mp.winid == f.win then
      if row_map[mp.line] then
        selected = row_map[mp.line]
        run()
      end
    else
      f.close()
    end
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "r", function()
    items = collect()
    selected = math.max(1, math.min(selected, #items))
    render()
  end, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<Esc>", f.close, { buffer = f.buf, nowait = true })
  vim.keymap.set(modes, "<C-c>", f.close, { buffer = f.buf, nowait = true })
  render()
  M._last_ship = {
    close = f.close,
    buf = f.buf,
    win = f.win,
    get_items = function()
      return items
    end,
  }
end

-- =============================================================================
-- 6. ZED-STYLE MULTI-BUFFER LIVE EDIT (from Project Search Alt+E / Refs Ctrl+E)
-- =============================================================================
function M.open_multi_buffer(title, entries)
  if type(entries) ~= "table" or #entries == 0 then
    vim.notify("No matches for Multi-Buffer", vim.log.levels.INFO)
    return
  end
  local cwd = (safe_getcwd and safe_getcwd()) or vim.fn.getcwd()
  -- Group unique (path, lnum) items sorted by file
  local grouped = {}
  local file_order = {}
  local seen_line = {}
  local buf_cache = {}
  for _, e in ipairs(entries) do
    local path = e.path
    local lnum = tonumber(e.lnum)
    if path and path ~= "" and lnum and lnum >= 1 then
      local key = path .. ":" .. lnum
      if not seen_line[key] then
        seen_line[key] = true
        if not grouped[path] then
          grouped[path] = {}
          table.insert(file_order, path)
        end
        table.insert(grouped[path], lnum)
      end
    end
  end
  if #file_order == 0 then
    vim.notify("No file matches to edit", vim.log.levels.INFO)
    return
  end

  local function read_lines_for(path)
    if buf_cache[path] then return buf_cache[path] end
    local existing = vim.fn.bufnr(path)
    if existing ~= -1 and vim.api.nvim_buf_is_loaded(existing) then
      buf_cache[path] = vim.api.nvim_buf_get_lines(existing, 0, -1, false)
    elseif vim.fn.filereadable(path) == 1 then
      buf_cache[path] = vim.fn.readfile(path)
    else
      buf_cache[path] = {}
    end
    return buf_cache[path]
  end

  local mb_lines = {}
  local line_meta = {} -- mb_row (1-indexed) -> { kind="sep"|"code", path=..., lnum=..., orig=... }
  local virt_badges = {}

  for _, path in ipairs(file_order) do
    table.sort(grouped[path])
    local rel = (path:sub(1, #cwd + 1) == cwd .. "/") and path:sub(#cwd + 2) or vim.fn.fnamemodify(path, ":~")
    table.insert(mb_lines, "── " .. rel .. " ──────────────────────────────────────────")
    line_meta[#mb_lines] = { kind = "hdr", path = path }

    local file_lines = read_lines_for(path)
    for _, ln in ipairs(grouped[path]) do
      local txt = file_lines[ln]
      if txt ~= nil then
        table.insert(mb_lines, txt)
        local r = #mb_lines
        line_meta[r] = { kind = "code", path = path, lnum = ln, orig = txt }
        virt_badges[r] = string.format("%4d │ ", ln)
      end
    end
  end

  local ed = find_editor_win and find_editor_win() or vim.api.nvim_get_current_win()
  if ed and vim.api.nvim_win_is_valid(ed) then
    vim.api.nvim_set_current_win(ed)
  end
  vim.cmd("rightbelow split")
  local mb_win = vim.api.nvim_get_current_win()
  local mb_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[mb_buf].buftype = "acwrite"
  vim.bo[mb_buf].bufhidden = "wipe"
  vim.bo[mb_buf].swapfile = false
  vim.bo[mb_buf].filetype = "minimal_multibuffer"
  pcall(vim.api.nvim_buf_set_name, mb_buf, title or "Multi-Buffer")
  vim.api.nvim_win_set_buf(mb_win, mb_buf)
  vim.api.nvim_buf_set_lines(mb_buf, 0, -1, false, mb_lines)
  vim.bo[mb_buf].modified = false

  vim.wo[mb_win].number = false
  vim.wo[mb_win].relativenumber = false
  vim.wo[mb_win].signcolumn = "no"
  vim.wo[mb_win].wrap = false

  local ns = vim.api.nvim_create_namespace("MinimalMultiBuffer")
  for r, meta in pairs(line_meta) do
    if meta.kind == "hdr" then
      pcall(vim.api.nvim_buf_add_highlight, mb_buf, ns, "Directory", r - 1, 0, -1)
    elseif virt_badges[r] then
      pcall(vim.api.nvim_buf_set_extmark, mb_buf, ns, r - 1, 0, {
        virt_text = { { virt_badges[r], "LineNr" } },
        virt_text_pos = "inline",
      })
    end
  end

  local function save_multi_buffer()
    if not vim.api.nvim_buf_is_valid(mb_buf) then return 0, 0 end
    local cur_lines = vim.api.nvim_buf_get_lines(mb_buf, 0, -1, false)
    local changes_by_file = {}
    local line_updates = 0
    for r, meta in pairs(line_meta) do
      if meta.kind == "code" then
        local new_txt = cur_lines[r]
        if new_txt ~= nil and new_txt ~= meta.orig then
          changes_by_file[meta.path] = changes_by_file[meta.path] or {}
          table.insert(changes_by_file[meta.path], { lnum = meta.lnum, text = new_txt, mb_row = r })
          line_updates = line_updates + 1
        end
      end
    end
    local files_touched = 0
    for path, patches in pairs(changes_by_file) do
      files_touched = files_touched + 1
      local target_buf = vim.fn.bufnr(path)
      if target_buf ~= -1 and vim.api.nvim_buf_is_loaded(target_buf) then
        for _, pch in ipairs(patches) do
          pcall(vim.api.nvim_buf_set_lines, target_buf, pch.lnum - 1, pch.lnum, false, { pch.text })
          line_meta[pch.mb_row].orig = pch.text
        end
        vim.api.nvim_buf_call(target_buf, function()
          pcall(vim.cmd, "silent! write")
        end)
      elseif vim.fn.filereadable(path) == 1 then
        local flines = vim.fn.readfile(path)
        for _, pch in ipairs(patches) do
          if pch.lnum >= 1 and pch.lnum <= #flines then
            flines[pch.lnum] = pch.text
            line_meta[pch.mb_row].orig = pch.text
          end
        end
        pcall(vim.fn.writefile, flines, path)
      end
    end
    vim.bo[mb_buf].modified = false
    vim.notify(string.format("Multi-Buffer: updated %d line(s) across %d file(s)", line_updates, files_touched), vim.log.levels.INFO)
    return line_updates, files_touched
  end

  M._last_multibuffer = { buf = mb_buf, win = mb_win, save = save_multi_buffer }
  vim.keymap.set({ "n", "i", "v", "s" }, "<C-s>", save_multi_buffer, { buffer = mb_buf, nowait = true, desc = "Save Multi-Buffer Changes" })
  vim.keymap.set("n", "q", function()
    if mb_win and vim.api.nvim_win_is_valid(mb_win) then pcall(vim.api.nvim_win_close, mb_win, true) end
  end, { buffer = mb_buf, nowait = true })
  safe_autocmd("BufWriteCmd", { buffer = mb_buf, callback = save_multi_buffer })
  vim.notify("Multi-Buffer open: edit lines directly, Ctrl+S saves to all files", vim.log.levels.INFO)
end

return M
